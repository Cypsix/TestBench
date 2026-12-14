import AVFoundation

/// iOS pauses apps a few seconds after you lock the phone.
/// To make a delayed fake call still ring with the screen locked, we play
/// silence in the background (the "audio" background mode keeps us alive).
/// It mixes with other audio, so your music keeps playing.
final class KeepAwake {
    static let shared = KeepAwake()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var silence: AVAudioPCMBuffer?
    private(set) var isRunning = false

    private init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)

        if let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44_100) {
            buffer.frameLength = buffer.frameCapacity
            if let channel = buffer.floatChannelData?[0] {
                for i in 0..<Int(buffer.frameLength) { channel[i] = 0 }
            }
            silence = buffer
        }
    }

    func start() {
        guard !isRunning, let silence = silence else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, options: [.mixWithOthers])
            try session.setActive(true)
            if !engine.isRunning { try engine.start() }
            player.scheduleBuffer(silence, at: nil, options: .loops, completionHandler: nil)
            player.play()
            isRunning = true
            EventLog.shared.add("Keep-awake: on (silent audio, so the app survives a locked screen)")
        } catch {
            EventLog.shared.add("Keep-awake: could not start — \(error.localizedDescription)")
        }
    }

    /// - Parameter releaseSession: pass false while a CallKit call is starting,
    ///   because CallKit takes over the audio session itself.
    func stop(releaseSession: Bool) {
        guard isRunning else { return }
        player.stop()
        engine.stop()
        isRunning = false
        if releaseSession {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        EventLog.shared.add("Keep-awake: off")
    }
}
