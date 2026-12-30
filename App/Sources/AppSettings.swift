import SwiftUI
import UIKit

struct ReaderTheme: Identifiable {
    let id: Int
    let name: String
    let background: Color
    let foreground: Color

    static let all: [ReaderTheme] = [
        ReaderTheme(id: 0, name: "默认", background: Color(uiColor: .systemBackground), foreground: Color(uiColor: .label)),
        ReaderTheme(id: 1, name: "羊皮纸", background: Color(red: 0.96, green: 0.93, blue: 0.86), foreground: Color(red: 0.24, green: 0.20, blue: 0.15)),
        ReaderTheme(id: 2, name: "夜间", background: Color(red: 0.08, green: 0.08, blue: 0.09), foreground: Color(red: 0.78, green: 0.78, blue: 0.78))
    ]
}

final class AppSettings: ObservableObject {
    private let d = UserDefaults.standard

    @Published var fontSize: Double { didSet { d.set(fontSize, forKey: "fontSize") } }
    @Published var lineSpacing: Double { didSet { d.set(lineSpacing, forKey: "lineSpacing") } }
    @Published var themeIndex: Int { didSet { d.set(themeIndex, forKey: "themeIndex") } }
    /// 0 = 系统语音 AVSpeechSynthesizer；1 = Kokoro 本地神经语音（sherpa-onnx）
    @Published var engineIndex: Int { didSet { d.set(engineIndex, forKey: "engineIndex") } }
    @Published var rate: Double { didSet { d.set(rate, forKey: "rate") } }
    @Published var pitch: Double { didSet { d.set(pitch, forKey: "pitch") } }
    @Published var kokoroSpeed: Double { didSet { d.set(kokoroSpeed, forKey: "kokoroSpeed") } }
    @Published var kokoroSid: Int { didSet { d.set(kokoroSid, forKey: "kokoroSid") } }

    init() {
        let ud = UserDefaults.standard
        fontSize = ud.object(forKey: "fontSize") == nil ? 21 : ud.double(forKey: "fontSize")
        lineSpacing = ud.object(forKey: "lineSpacing") == nil ? 9 : ud.double(forKey: "lineSpacing")
        themeIndex = ud.object(forKey: "themeIndex") == nil ? 0 : ud.integer(forKey: "themeIndex")
        engineIndex = ud.object(forKey: "engineIndex") == nil ? 0 : ud.integer(forKey: "engineIndex")
        rate = ud.object(forKey: "rate") == nil ? 1.0 : ud.double(forKey: "rate")
        pitch = ud.object(forKey: "pitch") == nil ? 1.0 : ud.double(forKey: "pitch")
        kokoroSpeed = ud.object(forKey: "kokoroSpeed") == nil ? 1.0 : ud.double(forKey: "kokoroSpeed")
        kokoroSid = ud.object(forKey: "kokoroSid") == nil ? 0 : ud.integer(forKey: "kokoroSid")
    }

    var theme: ReaderTheme { ReaderTheme.all[themeIndex % ReaderTheme.all.count] }
}
