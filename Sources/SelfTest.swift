import AppKit

/// Checks that work without a WHOOP account or a Touch Bar.
@MainActor
enum SelfTest {
    /// `--whoop-selftest out.png`: reads WHOOP's documented sample replies, prints the
    /// summary they produce, and draws the Touch Bar with those numbers into `out.png`.
    static func whoop(outputPath: String) {
        let cycleJSON = """
        {"records":[{"id":93845,"user_id":10129,"created_at":"2022-04-24T11:25:44.774Z",
        "updated_at":"2022-04-24T14:25:44.774Z","start":"2022-04-24T02:25:44.774Z","end":"2022-04-24T10:25:44.774Z",
        "timezone_offset":"-05:00","score_state":"SCORED","score":{"strain":5.2951527,"kilojoule":8288.297,
        "average_heart_rate":68,"max_heart_rate":141},"step_count":5214}],"next_token":"MTIzOjEyMzEyMw"}
        """
        let recoveryJSON = """
        {"cycle_id":93845,"sleep_id":"123e4567-e89b-12d3-a456-426614174000","user_id":10129,
        "created_at":"2022-04-24T11:25:44.774Z","updated_at":"2022-04-24T14:25:44.774Z","score_state":"SCORED",
        "score":{"user_calibrating":false,"recovery_score":44,"resting_heart_rate":64,"hrv_rmssd_milli":31.813562,
        "spo2_percentage":95.6875,"skin_temp_celsius":33.7}}
        """
        let sleepJSON = """
        {"records":[
        {"id":"aaaaaaaa-e89b-12d3-a456-426614174000","cycle_id":93845,"user_id":10129,"nap":true,"score_state":"SCORED",
         "score":{"stage_summary":{"total_in_bed_time_milli":1800000,"total_awake_time_milli":0,"total_no_data_time_milli":0,
         "total_light_sleep_time_milli":1200000,"total_slow_wave_sleep_time_milli":300000,"total_rem_sleep_time_milli":300000,
         "sleep_cycle_count":1,"disturbance_count":0},"sleep_performance_percentage":20}},
        {"id":"ecfc6a15-4661-442f-a9a4-f160dd7afae8","cycle_id":93845,"user_id":10129,"nap":false,"score_state":"SCORED",
         "score":{"stage_summary":{"total_in_bed_time_milli":30272735,"total_awake_time_milli":1403507,
         "total_no_data_time_milli":0,"total_light_sleep_time_milli":14905851,"total_slow_wave_sleep_time_milli":6630370,
         "total_rem_sleep_time_milli":5879573,"sleep_cycle_count":3,"disturbance_count":12},
         "sleep_performance_percentage":98,"respiratory_rate":16.11328125}}],"next_token":"MTIzOjEyMzEyMw"}
        """
        do {
            let decoder = Whoop.decoder
            let cycle = try decoder.decode(Page<Cycle>.self, from: Data(cycleJSON.utf8)).records[0]
            let recovery = try decoder.decode(Recovery.self, from: Data(recoveryJSON.utf8))
            let sleeps = try decoder.decode(Page<Sleep>.self, from: Data(sleepJSON.utf8)).records
            let night = sleeps.first { $0.nap != true && $0.scoreState == "SCORED" }!
            let stages = night.score!.stageSummary!

            var summary = WhoopSummary(
                recovery: Int(recovery.score!.recoveryScore!.rounded()),
                strain: cycle.score?.strain,
                sleepMillis: stages.totalLightSleepTimeMilli + stages.totalSlowWaveSleepTimeMilli + stages.totalRemSleepTimeMilli,
                steps: cycle.stepCount)
            print("cycle id \(cycle.id), strain \(summary.strain!), recovery \(summary.recovery!)% (\(summary.zone!)),"
                  + " asleep \(summary.sleepMillis! / 60_000) min (nap skipped), steps \(summary.steps!)")

            // Draw the bar twice: partway to a 7,500 goal, then with the goal reached.
            try drawBar(summary, to: outputPath)
            summary.steps = 8_234
            try drawBar(summary, to: outputPath.replacingOccurrences(of: ".png", with: "-goal.png"))
        } catch {
            print("FAILED: \(error)")
            exit(1)
        }
    }

    /// Draws the Touch Bar (the cat, plus the summary at the right end) into a PNG.
    private static func drawBar(_ summary: WhoopSummary, to path: String) throws {
        let cat = Cat()
        let view = CatView(cat: cat, frame: NSRect(x: 0, y: 0, width: 1004, height: 30))
        view.stepGoal = 7_500
        view.summary = summary
        for _ in 0..<30 { cat.update(barWidth: 1004 - view.summaryWidth, catWidth: view.catWidth) }
        let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
        print("bar drawn to \(path); summary takes \(Int(view.summaryWidth)) of 1004 points")
    }

    /// `--callback-selftest`: runs the login catcher on port 8787 and prints what it receives.
    @MainActor
    static func callback() async {
        do {
            let receiver = try LoginCallbackReceiver(port: Whoop.callbackPort)
            let query = try await receiver.waitForCallback(timeout: 20) { print("listening on \(Whoop.redirectURI)") }
            print("received: \(query.keys.sorted().map { "\($0)=\(query[$0]!)" }.joined(separator: " "))")
        } catch {
            print("FAILED: \(error)")
        }
    }
}

extension SelfTest {
    /// `--desktop-selftest <png>`: the menu bar text (light and dark) and the see-through
    /// desktop cat over a light and a dark wallpaper, stacked in one picture.
    static func desktop(outputPath: String) {
        let summary = WhoopSummary(recovery: 44, strain: 5.3, sleepMillis: 456 * 60_000, steps: 5_214)
        let cat = Cat()
        for _ in 0..<30 { cat.update(barWidth: 400, catWidth: 42) }
        let catView = CatView(cat: cat, frame: NSRect(x: 0, y: 0, width: 600, height: 45))
        catView.drawsBackground = false
        catView.showsSummary = false
        catView.setBoundsSize(NSSize(width: 400, height: 30))

        let size = NSSize(width: 600, height: 4 * 50)
        let image = NSImage(size: size, flipped: false) { _ in
            let rows: [(NSColor, String)] = [(.white, "aqua"), (NSColor(white: 0.12, alpha: 1), "darkAqua")]
            for (i, (bg, appearanceName)) in rows.enumerated() {
                // Menu bar row
                let y = size.height - CGFloat(i + 1) * 50
                bg.setFill(); NSRect(x: 0, y: y, width: 600, height: 50).fill()
                NSAppearance(named: NSAppearance.Name(rawValue: "NSAppearanceName" + appearanceName.prefix(1).uppercased() + appearanceName.dropFirst()))?.performAsCurrentDrawingAppearance {
                    let title = NSMutableAttributedString(attributedString: MenuBarSummary.title(for: summary, stepGoal: 7_500))
                    title.draw(at: CGPoint(x: 12, y: y + 16))
                    (MenuBarSummary.details(for: summary, stepGoal: 7_500) as NSString)
                        .draw(at: CGPoint(x: 230, y: y + 16), withAttributes: [.foregroundColor: NSColor.labelColor])
                }
            }
            // Desktop cat rows
            for (i, wallpaper) in [NSColor(srgbRed: 0.85, green: 0.9, blue: 0.95, alpha: 1), NSColor(srgbRed: 0.1, green: 0.15, blue: 0.3, alpha: 1)].enumerated() {
                let y = CGFloat(1 - i) * 50
                wallpaper.setFill(); NSRect(x: 0, y: y, width: 600, height: 50).fill()
                NSGraphicsContext.current?.saveGraphicsState()
                let shift = NSAffineTransform(); shift.translateX(by: 0, yBy: y); shift.scale(by: 1.5); shift.concat()
                catView.draw(catView.bounds)
                NSGraphicsContext.current?.restoreGraphicsState()
            }
            return true
        }
        let tiff = image.tiffRepresentation!
        let png = NSBitmapImageRep(data: tiff)!.representation(using: .png, properties: [:])!
        try! png.write(to: URL(fileURLWithPath: outputPath))
        print("desktop test drawn to \(outputPath)")
    }
}
