import AppKit

/// The numbers shown on the Touch Bar.
struct WhoopSummary {
    var recovery: Int?        // 0–100 %
    var strain: Double?       // 0–21
    var sleepMillis: Int?     // time actually asleep last night (light + deep + REM)
    var steps: Int?           // steps so far today (the current WHOOP cycle)

    /// WHOOP's recovery colors: green 67–100, yellow 34–66, red 0–33.
    enum Zone { case green, yellow, red }
    var zone: Zone? {
        guard let recovery else { return nil }
        return recovery >= 67 ? .green : recovery >= 34 ? .yellow : .red
    }
}

enum WhoopError: LocalizedError {
    case notConnected, loginTimedOut, stateMismatch, missingCode
    case denied(String)
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .notConnected: return "WHOOP isn't connected."
        case .loginTimedOut: return "The WHOOP login took too long (5 minutes). Try again."
        case .stateMismatch: return "The WHOOP login reply didn't match this login attempt, so it was ignored. Try again."
        case .missingCode: return "WHOOP didn't send a login code back."
        case .denied(let reason): return "WHOOP login was cancelled or refused: \(reason)"
        case .http(429, _): return "WHOOP says too many requests. The app will try again later."
        case .http(let status, let body):
            return "WHOOP answered with error \(status)." + (body.isEmpty ? "" : " \(body.prefix(200))")
        }
    }
}

/// Talks to the WHOOP Developer API (v2): login (OAuth 2.0), token refresh and data.
/// Read-only: it asks for recovery, cycle (strain) and sleep data, nothing else.
@MainActor
final class Whoop {
    static let callbackPort: UInt16 = 8787
    static let redirectURI = "http://localhost:8787/callback"
    static let scopes = "offline read:recovery read:cycles read:sleep"

    private static let authURL = "https://api.prod.whoop.com/oauth/oauth2/auth"
    private static let tokenURL = URL(string: "https://api.prod.whoop.com/oauth/oauth2/token")!
    private static let apiBase = "https://api.prod.whoop.com/developer/v2"

    // Read from the Keychain once at launch, so macOS doesn't ask about it every time.
    private var clientID = Keychain.get("clientID")
    private var clientSecret = Keychain.get("clientSecret")
    private var refreshToken = Keychain.get("refreshToken")

    private var accessToken: String?
    private var accessTokenExpiry = Date.distantPast
    private var refreshInFlight: Task<String, Error>?

    var isConnected: Bool { refreshToken != nil }

    // MARK: - Login

    /// Opens WHOOP's login page in the browser and waits for you to approve.
    func connect(clientID: String, clientSecret: String) async throws {
        self.clientID = clientID
        self.clientSecret = clientSecret
        Keychain.set(clientID, for: "clientID")
        Keychain.set(clientSecret, for: "clientSecret")

        // A random value WHOOP sends back, proving the reply belongs to this login.
        let state = String((0..<8).map { _ in "abcdefghijkmnpqrstuvwxyz23456789".randomElement()! })

        var url = URLComponents(string: Self.authURL)!
        url.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: Self.scopes),
            URLQueryItem(name: "state", value: state),
        ]

        // Start listening first, then open the login page in the browser.
        let receiver = try LoginCallbackReceiver(port: Self.callbackPort)
        defer { receiver.stop() }
        let loginPage = url.url!
        let query = try await receiver.waitForCallback(timeout: 300) {
            NSWorkspace.shared.open(loginPage)
        }

        if let error = query["error"] { throw WhoopError.denied(query["error_description"] ?? error) }
        guard query["state"] == state else { throw WhoopError.stateMismatch }
        guard let code = query["code"], !code.isEmpty else { throw WhoopError.missingCode }

        try await requestTokens([
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Self.redirectURI,
        ])
    }

    /// Removes the app's access at WHOOP and forgets everything stored on this Mac.
    func disconnect() async {
        if isConnected, let token = try? await validAccessToken() {
            var request = URLRequest(url: URL(string: Self.apiBase + "/user/access")!)
            request.httpMethod = "DELETE"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            _ = try? await URLSession.shared.data(for: request)
        }
        accessToken = nil
        refreshToken = nil
        clientID = nil
        clientSecret = nil
        for key in ["refreshToken", "clientID", "clientSecret"] { Keychain.delete(key) }
    }

    // MARK: - Tokens

    /// Posts to WHOOP's token address and keeps the tokens it returns.
    private func requestTokens(_ fields: [String: String]) async throws {
        guard let clientID, let clientSecret else { throw WhoopError.notConnected }
        var body = fields
        body["client_id"] = clientID
        body["client_secret"] = clientSecret

        var request = URLRequest(url: Self.tokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formEncoded(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw WhoopError.http(status, String(data: data, encoding: .utf8) ?? "") }

        struct Tokens: Decodable { let accessToken: String; let expiresIn: Double?; let refreshToken: String? }
        let tokens = try Self.decoder.decode(Tokens.self, from: data)
        accessToken = tokens.accessToken
        accessTokenExpiry = Date().addingTimeInterval((tokens.expiresIn ?? 3600) - 60)
        if let newRefresh = tokens.refreshToken {
            // WHOOP rotates refresh tokens: the old one stops working, so save the new one now.
            refreshToken = newRefresh
            Keychain.set(newRefresh, for: "refreshToken")
        }
    }

    /// A working access token, refreshing it first if needed. Only one refresh runs at a time.
    private func validAccessToken() async throws -> String {
        if let accessToken, Date() < accessTokenExpiry { return accessToken }
        if let refreshInFlight { return try await refreshInFlight.value }

        let task = Task { () throws -> String in
            defer { self.refreshInFlight = nil }
            guard let refreshToken = self.refreshToken else { throw WhoopError.notConnected }
            try await self.requestTokens([
                "grant_type": "refresh_token",
                "refresh_token": refreshToken,
                "scope": "offline",
            ])
            guard let token = self.accessToken else { throw WhoopError.notConnected }
            return token
        }
        refreshInFlight = task
        return try await task.value
    }

    // MARK: - Data

    /// Today's recovery and strain, and last night's sleep.
    func fetchSummary() async throws -> WhoopSummary {
        var summary = WhoopSummary()

        // 1. The latest cycle (WHOOP's "day"): it holds today's strain.
        let cycles: Page<Cycle> = try await getJSON("/cycle?limit=1")
        if let cycle = cycles.records.first {
            if cycle.scoreState == "SCORED" { summary.strain = cycle.score?.strain }
            // Steps count up through the day, so use them even before the day is scored.
            summary.steps = cycle.stepCount

            // 2. That cycle's recovery. 404 just means WHOOP hasn't scored one yet.
            let (data, status) = try await get("/cycle/\(cycle.id)/recovery")
            if status == 200 {
                let recovery = try Self.decoder.decode(Recovery.self, from: data)
                if recovery.scoreState == "SCORED", let score = recovery.score?.recoveryScore {
                    summary.recovery = Int(score.rounded())
                }
            } else if status != 404 {
                throw WhoopError.http(status, "")
            }
        }

        // 3. Last night's sleep: the newest scored sleep that isn't a nap.
        let sleeps: Page<Sleep> = try await getJSON("/activity/sleep?limit=5")
        if let night = sleeps.records.first(where: { $0.nap != true && $0.scoreState == "SCORED" }),
           let stages = night.score?.stageSummary {
            summary.sleepMillis = stages.totalLightSleepTimeMilli
                + stages.totalSlowWaveSleepTimeMilli
                + stages.totalRemSleepTimeMilli
        }
        return summary
    }

    private func get(_ path: String, retrying: Bool = true) async throws -> (Data, Int) {
        let token = try await validAccessToken()
        var request = URLRequest(url: URL(string: Self.apiBase + path)!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 && retrying {
            // Token expired early or was revoked: refresh once and try again.
            accessToken = nil
            return try await get(path, retrying: false)
        }
        return (data, status)
    }

    private func getJSON<T: Decodable>(_ path: String) async throws -> T {
        let (data, status) = try await get(path)
        guard status == 200 else { throw WhoopError.http(status, "") }
        return try Self.decoder.decode(T.self, from: data)
    }

    // MARK: - Helpers

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase   // "score_state" → scoreState
        return decoder
    }()

    private static func formEncoded(_ fields: [String: String]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let pairs = fields.map { key, value in
            "\(key)=\(value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")"
        }
        return Data(pairs.joined(separator: "&").utf8)
    }
}

// MARK: - WHOOP response shapes (only the fields the app uses)

struct Page<T: Decodable>: Decodable { let records: [T] }

struct Cycle: Decodable {
    let id: Int64
    let scoreState: String
    let score: Score?
    let stepCount: Int?   // "step_count"; optional in case WHOOP leaves it out
    struct Score: Decodable { let strain: Double? }
}

struct Recovery: Decodable {
    let scoreState: String
    let score: Score?
    struct Score: Decodable { let recoveryScore: Double? }
}

struct Sleep: Decodable {
    let nap: Bool?
    let scoreState: String
    let score: Score?
    struct Score: Decodable { let stageSummary: Stages? }
    struct Stages: Decodable {
        let totalLightSleepTimeMilli: Int
        let totalSlowWaveSleepTimeMilli: Int
        let totalRemSleepTimeMilli: Int
    }
}
