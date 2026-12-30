import Foundation
import Combine

#if canImport(SherpaOnnx)
import SherpaOnnx
#endif

/// 本地神经语音引擎：sherpa-onnx + Kokoro（中英双语，Apache-2.0），完全离线。
/// 模型文件放在 App 包的 Models/kokoro/ 下（CI 构建时自动下载并打包）。
final class KokoroEngine: ObservableObject {
    @Published var isReady = false
    @Published var status = "未加载"

    #if canImport(SherpaOnnx)
    private var tts: SherpaOnnxOfflineTtsWrapper?
    #endif

    /// 依次在 App 包内（蓝色文件夹引用）、Documents/Readify/Models 里查找模型目录
    static func modelDirectory() -> URL? {
        let fm = FileManager.default
        if let u = Bundle.main.url(forResource: "kokoro", withExtension: nil) { return u }
        if let u = Bundle.main.url(forResource: "kokoro", withExtension: nil, subdirectory: "Models") { return u }
        if let u = Bundle.main.url(forResource: "Models", withExtension: nil) { return u.appendingPathComponent("kokoro") }
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let d = docs.appendingPathComponent("Readify/Models/kokoro", isDirectory: true)
        if fm.fileExists(atPath: d.path) { return d }
        return nil
    }

    func prepare() {
        #if canImport(SherpaOnnx)
        if tts != nil { isReady = true; return }
        guard let dir = Self.modelDirectory() else { status = "未找到模型目录 kokoro"; return }
        let fm = FileManager.default
        let model = dir.appendingPathComponent("model.onnx").path
        let voices = dir.appendingPathComponent("voices.bin").path
        let tokens = dir.appendingPathComponent("tokens.txt").path
        for p in [model, voices, tokens] where !fm.fileExists(atPath: p) {
            status = "模型文件缺失：\((p as NSString).lastPathComponent)"
            return
        }
        let lexiconURLs = ["lexicon-us-en.txt", "lexicon-zh.txt"]
            .map { dir.appendingPathComponent($0) }
            .filter { fm.fileExists(atPath: $0.path) }
        let lexicon = lexiconURLs.map { $0.path }.joined(separator: ",")
        let kokoro = sherpaOnnxOfflineTtsKokoroModelConfig(
            model: model,
            voices: voices,
            tokens: tokens,
            dataDir: dir.appendingPathComponent("espeak-ng-data").path,
            dictDir: dir.appendingPathComponent("dict").path,
            lexicon: lexicon
        )
        let modelConfig = sherpaOnnxOfflineTtsModelConfig(kokoro: kokoro, debug: 0)
        var config = sherpaOnnxOfflineTtsConfig(model: modelConfig)
        tts = SherpaOnnxOfflineTtsWrapper(config: &config)
        isReady = true
        status = "Kokoro 模型已加载"
        #else
        status = "本次构建未链接 sherpa-onnx（只能使用系统语音）"
        #endif
    }

    func synthesize(text: String, sid: Int, speed: Float, to url: URL) -> Bool {
        #if canImport(SherpaOnnx)
        guard let tts else { return false }
        let arg = Unmanaged.passUnretained(self).toOpaque()
        let callback: TtsProgressCallbackWithArg = { _, _, _, _ in 1 }
        var gen = SherpaOnnxGenerationConfigSwift()
        gen.sid = sid
        gen.speed = speed
        gen.silenceScale = 0.2
        let audio = tts.generateWithConfig(text: text, config: gen, callback: callback, arg: arg)
        return audio.save(filename: url.path) == 1
        #else
        return false
        #endif
    }
}
