import Foundation
import Network

/// A tiny web server, alive only during WHOOP login, listening on
/// http://localhost:8787 for this Mac only (`acceptLocalOnly`).
///
/// After you approve access on WHOOP's login page, WHOOP sends your browser to
/// http://localhost:8787/callback?code=...&state=...; this catches that one request,
/// shows a "connected" page and hands the query values back to the app.
final class LoginCallbackReceiver {
    private let listener: NWListener
    private var continuation: CheckedContinuation<[String: String], Error>?

    init(port: UInt16) throws {
        let parameters = NWParameters.tcp
        parameters.acceptLocalOnly = true
        parameters.allowLocalEndpointReuse = true
        listener = try NWListener(using: parameters, on: NWEndpoint.Port(rawValue: port)!)
    }

    /// Starts listening, calls `whenListening` (to open the login page), then waits for the
    /// browser to come back with `/callback?...`. Returns its query values.
    /// Everything here runs on the main thread.
    func waitForCallback(timeout: TimeInterval, whenListening: @escaping () -> Void) async throws -> [String: String] {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            listener.newConnectionHandler = { [weak self] connection in self?.handle(connection) }
            listener.stateUpdateHandler = { [weak self] state in
                switch state {
                case .ready: whenListening()
                case .failed(let error), .waiting(let error):
                    // .waiting usually means port 8787 is already in use by another app.
                    self?.finish(.failure(error))
                default: break
                }
            }
            listener.start(queue: .main)
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
                self?.finish(.failure(WhoopError.loginTimedOut))
            }
        }
    }

    func stop() {
        finish(.failure(CancellationError()))
    }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: .main)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, _, _ in
            guard let self else { connection.cancel(); return }
            // First line of the request looks like: GET /callback?code=...&state=... HTTP/1.1
            guard let data, let request = String(data: data, encoding: .utf8),
                  let firstLine = request.components(separatedBy: "\r\n").first else {
                connection.cancel()
                return
            }
            let parts = firstLine.split(separator: " ")
            guard parts.count >= 2,
                  let url = URLComponents(string: "http://localhost" + parts[1]),
                  url.path == "/callback" else {
                self.respond(connection, status: "404 Not Found", message: "Not found.")   // e.g. favicon.ico
                return
            }
            var query: [String: String] = [:]
            for item in url.queryItems ?? [] { query[item.name] = item.value ?? "" }

            let message = query["code"] != nil
                ? "WHOOP is connected. You can close this tab and go back to your cat. 🐈"
                : "WHOOP login didn't finish. You can close this tab and try again from the 🐈 menu."
            self.respond(connection, status: "200 OK", message: message)
            self.finish(.success(query))
        }
    }

    /// Sends a small fixed web page. (Nothing from the request is echoed back into it.)
    private func respond(_ connection: NWConnection, status: String, message: String) {
        let html = """
        <!DOCTYPE html><html><head><meta charset="utf-8"><title>Touch Bar Cat</title></head>
        <body style="font: 18px -apple-system, sans-serif; text-align: center; margin-top: 5em">\(message)</body></html>
        """
        let response = "HTTP/1.1 \(status)\r\nContent-Type: text/html; charset=utf-8\r\n"
            + "Content-Length: \(html.utf8.count)\r\nConnection: close\r\n\r\n" + html
        connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in connection.cancel() })
    }

    private func finish(_ result: Result<[String: String], Error>) {
        listener.cancel()
        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(with: result)
    }
}
