import Foundation
import AVFoundation
import Combine

/// 朗读协调器：负责「系统语音」与「Kokoro 本地神经语音」两种引擎的播放、停止与自动翻页回调。
final class SpeakerCoordinator: NSObject, ObservableObject {
    @Published var isSpeaking = false
    @Published var engineLabel = ""
    @Published var lastError: String?

    /// 一页读完后的回调（用于自动翻页 / 下一章）
    var onFinish: (() -> Void)?

    let kokoro = KokoroEngine()

    private let synth = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var tempFile: URL?
    /// 每次 speak / stop 自增，用于丢弃过期的异步合成结果
    private var token = 0

    override init() {
        super.init()
        synth.delegate = self
    }

    func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
    }

    func stop() {
        token += 1
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        player?.stop()
        player = nil
        if let f = tempFile {
            try? FileManager.default.removeItem(at: f)
            tempFile = nil
        }
        isSpeaking = false
    }

    func speakSystem(_ text: String, rate: Double, pitch: Double) {
        stop()
        configureSession()
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        let utteranceRate = Float(min(max(rate * Double(AVSpeechUtteranceDefaultSpeechRate), 0.0), 1.0))
        u.rate = utteranceRate
        u.pitchMultiplier = Float(min(max(pitch, 0.5), 2.0))
        engineLabel = "系统语音"
        synth.speak(u)
    }

    func speakKokoro(_ text: String, speed: Double, sid: Int) {
        stop()
        configureSession()
        kokoro.prepare()
        guard kokoro.isReady else {
            lastError = kokoro.status
            // 模型不可用时回退到系统语音
            speakSystem(text, rate: 1.0, pitch: 1.0)
            return
        }
        let current = token
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("readify_tts_\(UUID().uuidString).wav")
        engineLabel = "Kokoro 本地神经语音（合成中…）"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let ok = self.kokoro.synthesize(text: text, sid: sid, speed: Float(speed), to: url)
            DispatchQueue.main.async {
                guard current == self.token else {
                    try? FileManager.default.removeItem(at: url)
                    return
                }
                guard ok, let p = try? AVAudioPlayer(contentsOf: url) else {
                    self.lastError = "语音合成失败"
                    self.engineLabel = "语音合成失败"
                    try? FileManager.default.removeItem(at: url)
                    return
                }
                p.delegate = self
                p.prepareToPlay()
                self.player = p
                self.tempFile = url
                self.engineLabel = "Kokoro 本地神经语音"
                p.play()
                self.isSpeaking = true
            }
        }
    }
}

extension SpeakerCoordinator: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { [weak self] in
            self?.isSpeaking = true
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isSpeaking = false
            self.onFinish?()
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { [weak self] in
            self?.isSpeaking = false
        }
    }
}

extension SpeakerCoordinator: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        if let f = tempFile {
            try? FileManager.default.removeItem(at: f)
            tempFile = nil
        }
        isSpeaking = false
        onFinish?()
    }
}
