#if DEBUG
import CoreGraphics
import Foundation
import QuartzCore

/// Launch-argument driven autoplay, for frame-cost measurements and App Store captures.
///
///     -demoStore electronics      start a run in this store straight away
///     -demoStress YES             keep the store full and the wallet topped up, log frame cost
///     -demoShot YES               stage a busy run for App Store screenshots, freeze it, then write tmp/demo-ready
///     -demoVideo YES              the same for the app preview, but the run keeps going
///     -demoScreen hub|title|settings|help|upgrade|difficulty|won|lost|tutorial|pause|lure
@MainActor
enum DemoMode {
    static let store = UserDefaults.standard.string(forKey: "demoStore")
    static let stress = UserDefaults.standard.bool(forKey: "demoStress")
    static let video = UserDefaults.standard.bool(forKey: "demoVideo")
    static let shot = UserDefaults.standard.bool(forKey: "demoShot") || video
    /// Set once the staged moment has been triggered.
    static var staged = false
    static var frozen = false

    /// Tells the capture script that the screen is worth recording.
    static func markReady(after delay: TimeInterval = 0) {
        Task {
            try? await Task.sleep(for: .seconds(delay))
            FileManager.default.createFile(atPath: NSTemporaryDirectory() + "demo-ready", contents: nil)
        }
    }

    static let screen = UserDefaults.standard.string(forKey: "demoScreen")
    static var isActive: Bool { store != nil }

    private static var samples: [Double] = []
    private static var frames = 0

    /// Records one `update(_:)` cost and prints a summary every 600 frames.
    static func record(since start: CFTimeInterval, clerks: Int, nodes: Int) {
        frames += 1
        guard frames > 120 else { return }
        samples.append((CACurrentMediaTime() - start) * 1000)
        guard samples.count == 600 else { return }
        let sorted = samples.sorted()
        let mean = samples.reduce(0, +) / Double(samples.count)
        NSLog("DEMOPERF mean=%.3fms p50=%.3fms p99=%.3fms max=%.3fms clerks=%d nodes=%d",
              mean, sorted[300], sorted[594], sorted[599], clerks, nodes)
        samples.removeAll(keepingCapacity: true)
    }
}
#endif
