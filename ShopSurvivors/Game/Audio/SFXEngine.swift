import AVFoundation

/// Plays short effects through one always-running `AVAudioEngine`.
///
/// `AVAudioPlayer.play()` builds an audio queue on the calling thread, which cost up to ~45 ms
/// inside `GameScene.update`. Here every effect is decoded up front and all engine work happens
/// on a private queue, so the game loop only pays for an `async`.
nonisolated final class SFXEngine: @unchecked Sendable {
    private struct Voice {
        let node: AVAudioPlayerNode
        var busyUntil: TimeInterval = 0
    }

    private let queue = DispatchQueue(label: "ShopSurvivors.sfx", qos: .userInteractive)
    // Everything below is only touched on `queue`.
    private let engine = AVAudioEngine()
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private var voices: [Voice] = []
    private let voiceCount = 14
    private var configObserver: NSObjectProtocol?

    func load(names: [String]) {
        queue.async { [self] in
            guard voices.isEmpty else { return }
            for name in names {
                guard let url = Bundle.main.url(forResource: name, withExtension: "wav"),
                      let file = try? AVAudioFile(forReading: url),
                      let buffer = AVAudioPCMBuffer(
                        pcmFormat: file.processingFormat,
                        frameCapacity: AVAudioFrameCount(file.length)
                      ),
                      (try? file.read(into: buffer)) != nil else {
                    print("Missing or unreadable \(name).wav")
                    continue
                }
                buffers[name] = buffer
            }
            guard let format = buffers.values.first?.format else { return }
            // Voices share one format; anything that differs would trap in scheduleBuffer.
            buffers = buffers.filter { $0.value.format == format }
            for _ in 0..<voiceCount {
                let node = AVAudioPlayerNode()
                engine.attach(node)
                engine.connect(node, to: engine.mainMixerNode, format: format)
                voices.append(Voice(node: node))
            }
            configObserver = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
            ) { [weak self] _ in
                self?.queue.async { self?.startIfNeeded() }
            }
            startIfNeeded()
        }
    }

    func play(_ name: String, volume: Float) {
        queue.async { [self] in
            guard let buffer = buffers[name], startIfNeeded() else { return }
            let now = ProcessInfo.processInfo.systemUptime
            // All voices busy: drop the effect rather than cut another one off.
            guard let index = voices.firstIndex(where: { $0.busyUntil <= now }) else { return }
            let node = voices[index].node
            voices[index].busyUntil = now + Double(buffer.frameLength) / buffer.format.sampleRate
            node.volume = volume
            node.scheduleBuffer(buffer, at: nil, options: .interrupts)
            node.play()
        }
    }

    /// Stops the render thread while the app is in the background.
    func suspend() {
        queue.async { [self] in engine.pause() }
    }

    @discardableResult
    private func startIfNeeded() -> Bool {
        if engine.isRunning { return true }
        guard !voices.isEmpty else { return false }
        do {
            try engine.start()
            return true
        } catch {
            print("SFX engine start failed: \(error)")
            return false
        }
    }
}
