import AVFoundation

/// Sonidos propios, creados por código. No hay archivos de terceros.
final class SoundBank {
    enum Effect: CaseIterable { case shot, hit, headshot, reload, hurt }

    private let engine = AVAudioEngine()
    private var players: [Effect: AVAudioPlayerNode] = [:]
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]
    private let rate = 44_100.0

    init() {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else { return }
        for effect in Effect.allCases {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            players[effect] = node
            buffers[effect] = render(effect, format)
        }
    }

    func start() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        if !engine.isRunning { try? engine.start() }
    }

    func play(_ effect: Effect) {
        if !engine.isRunning { try? engine.start() }
        guard engine.isRunning, let node = players[effect], let buffer = buffers[effect] else { return }
        node.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !node.isPlaying { node.play() }
    }

    private func render(_ effect: Effect, _ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let length: Double
        switch effect {
        case .shot: length = 0.18
        case .hit: length = 0.09
        case .headshot: length = 0.22
        case .reload: length = 1.3
        case .hurt: length = 0.25
        }
        let frames = AVAudioFrameCount(length * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        var phase = 0.0
        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            let noise = Double.random(in: -1...1)
            var frequency = 0.0
            var s = 0.0
            switch effect {
            case .shot:
                frequency = 140 + 1500 * exp(-t * 32)
                s = (sin(phase) * 0.55 + noise * 0.4 * exp(-t * 45)) * exp(-t * 20)
            case .hit:
                frequency = 1250
                s = sin(phase) * exp(-t * 45) * 0.6
            case .headshot:
                frequency = t < 0.07 ? 1400 : 2100
                s = sin(phase) * exp(-t * 12) * 0.6
            case .reload:
                for click in [0.05, 0.55, 1.1] where t >= click {
                    s += noise * exp(-(t - click) * 90) * 0.5
                }
            case .hurt:
                frequency = 90 + 60 * exp(-t * 20)
                s = sin(phase) * exp(-t * 12) * 0.9
            }
            phase += 2 * Double.pi * frequency / rate
            out[i] = Float(s)
        }
        return buffer
    }
}
