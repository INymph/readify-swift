import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var speaker: SpeakerCoordinator
    @Environment(\.dismiss) private var dismiss
    @StateObject private var probe = KokoroEngine()

    var body: some View {
        NavigationStack {
            Form {
                Section("阅读") {
                    HStack {
                        Text("字号")
                        Slider(value: $settings.fontSize, in: 14...40, step: 1)
                        Text("\(Int(settings.fontSize))")
                            .frame(width: 32, alignment: .trailing)
                    }
                    HStack {
                        Text("行距")
                        Slider(value: $settings.lineSpacing, in: 0...24, step: 1)
                        Text("\(Int(settings.lineSpacing))")
                            .frame(width: 32, alignment: .trailing)
                    }
                    Picker("主题", selection: $settings.themeIndex) {
                        ForEach(ReaderTheme.all) { t in
                            Text(t.name).tag(t.id)
                        }
                    }
                }

                Section("朗读引擎") {
                    Picker("引擎", selection: $settings.engineIndex) {
                        Text("系统语音（iOS 自带）").tag(0)
                        Text("Kokoro 本地神经语音（离线）").tag(1)
                    }

                    if settings.engineIndex == 0 {
                        HStack {
                            Text("语速")
                            Slider(value: $settings.rate, in: 0.5...2.0, step: 0.05)
                            Text(String(format: "%.2fx", settings.rate))
                                .frame(width: 56, alignment: .trailing)
                        }
                        HStack {
                            Text("音调")
                            Slider(value: $settings.pitch, in: 0.5...2.0, step: 0.05)
                            Text(String(format: "%.2f", settings.pitch))
                                .frame(width: 56, alignment: .trailing)
                        }
                        Text("系统语音由 iOS 提供，音质随系统版本与设备变化；可在 设置 → 辅助功能 → 朗读内容 中下载增强语音。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        HStack {
                            Text("语速")
                            Slider(value: $settings.kokoroSpeed, in: 0.5...2.0, step: 0.05)
                            Text(String(format: "%.2fx", settings.kokoroSpeed))
                                .frame(width: 56, alignment: .trailing)
                        }
                        Stepper("音色 sid：\(settings.kokoroSid)", value: $settings.kokoroSid, in: 0...199)
                        Text("Kokoro 中英双语模型（Apache-2.0）内置在 App 内，用 sherpa-onnx 在设备上离线推理，不联网。不同 sid 对应不同男声/女声/口音，可逐个试听。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("本地神经语音模型") {
                    Button {
                        probe.prepare()
                    } label: {
                        HStack {
                            Text("检查 / 加载 Kokoro 模型")
                            Spacer()
                            Text(probe.isReady ? "已就绪" : "未就绪")
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(probe.status)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if let e = speaker.lastError, !e.isEmpty {
                        Text("上次朗读提示：\(e)")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }

                Section("关于") {
                    LabeledContent("版本", value: "1.0.0")
                    Text("Readify 是一个开源风格的本地 TXT 阅读器：书架、分页、章节、护眼主题、音量朗读。所有数据只保存在本机。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
