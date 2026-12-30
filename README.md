# Readify（类 readify 的开源风 iOS 看书软件）

一个纯本地、无广告、无账号的 iOS TXT 阅读器：书架、分页阅读、章节识别、目录跳转、护眼主题、
文字朗读。**朗读支持两套引擎**：

1. **系统语音**：iOS 自带 `AVSpeechSynthesizer`（零体积，音质随系统）。
2. **Kokoro 本地神经语音**：开源模型 [Kokoro-82M multi-lang](https://huggingface.co/csukuangfj/kokoro-multi-lang-v1_1)（Apache-2.0），
   通过 [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx)（Apache-2.0）在手机上**完全离线**推理，中英双语，不联网。
   模型文件在构建时下载并打包进 App，安装后即可用，不需要额外导入模型。

> 已实现（SwiftUI，iOS 16+）：
> - 书架：导入系统「文件」里的 TXT（自动识别 UTF-8 / GB18030 / UTF-16），删除、进度记忆
> - 阅读：近似分页（跟随字号/行距/屏幕尺寸重排）、滑动翻页、上一章/下一章、目录跳转
> - 朗读：系统语音 / Kokoro 二选一；语速、音调、音色 sid 可调；读完自动翻页、自动续读下一章
> - 主题：默认 / 羊皮纸 / 夜间

---

## 一、如何得到 IPA（不需要自己有 Mac）

这个仓库自带 GitHub Actions 工作流 [`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml)，
在 GitHub 的 **macOS 云构建机**上完成「下载模型 → XcodeGen 生成工程 → xcodebuild 归档 → 打无签名 IPA → 上传 Artifact」。

1. 在 GitHub 新建一个仓库（私有/公开都行），把本目录 `ios-reader/` 里的全部内容推到仓库根目录（保持 `.github/`、`project.yml`、`App/`、`scripts/` 在同一层）。
2. 进入仓库 → **Actions** → 选择 `build-unsigned-ipa` → **Run workflow**（或直接 push 到 main）。
3. 等 10~25 分钟（首次要拉 sherpa-onnx SPM 依赖 + 下载约 370MB 模型）。
4. 在本次运行页面底部下载 **Artifact**：`Readify-unsigned-ipa`，解压得到 `Readify-unsigned.ipa`。

也可以在本地 Mac 上直接跑同样的命令（见第三节）。

### 安装到 iPhone（IPA 是未签名的，必须自己签名）

| 方式 | 说明 |
|---|---|
| **TrollStore**（iOS 14.0–16.6.1 部分 17.0） | 直接把 IPA 用 TrollStore 打开安装，永久可用 |
| **AltStore / Sideloadly / 爱思助手 / 牛蛙助手** 等自签 | 用你自己的 Apple ID 签名，免费账号 **7 天有效**、最多同时 3 个 App，过期重签 |
| 付费开发者证书 / 企业证书 | 1 年有效，最省心 |
| 真机 Xcode 直接 Run | 有 Mac 时用 Xcode 打开工程选自己的 Team 运行即可（7 天） |

> 自签后 App 的推送、iCloud 等能力不可用（本项目不需要它们，全部功能离线可用）。

---

## 二、目录结构

```
ios-reader/
├─ project.yml                     XcodeGen 工程描述（含 sherpa-onnx SPM 依赖）
├─ App/
│  ├─ Sources/
│  │  ├─ ReadifyApp.swift          @main 入口，注入 BookStore / AppSettings / SpeakerCoordinator
│  │  ├─ Models.swift              Book / Chapter
│  │  ├─ BookStore.swift           书架持久化、TXT 导入（UTF-8/GB18030/UTF-16）、全文读取
│  │  ├─ ChapterParser.swift       章节标题正则识别 + 无章节时按 3000 字切节
│  │  ├─ PageLayout.swift          每页字数估算、按页切分文本
│  │  ├─ AppSettings.swift         字号/行距/主题/朗读引擎等设置（UserDefaults）
│  │  ├─ KokoroEngine.swift        对 sherpa-onnx 的 Swift 封装（离线的 Kokoro TTS）
│  │  ├─ SpeakerCoordinator.swift  系统语音 + Kokoro 播放、停止、读完回调
│  │  ├─ LibraryView.swift         书架界面、TXT 导入（fileImporter）
│  │  ├─ ReaderView.swift          阅读页、分页 TabView、翻页、目录、朗读控制条
│  │  └─ SettingsView.swift        设置面板
│  └─ Resources/Models/kokoro/     模型目录（体积大不提交进 git，构建时由脚本下载）
├─ scripts/download_model.py       HuggingFace 下载 Kokoro 模型
└─ .github/workflows/build-ipa.yml macOS 云构建 → unsigned IPA
```

---

## 三、本地构建（Mac）

需要：macOS + Xcode 15 以上 + XcodeGen（`brew install xcodegen`）+ Python 3。

```bash
cd ios-reader
pip install huggingface_hub
python scripts/download_model.py            # 约 370MB，默认 v1_1；国内可加 HF_ENDPOINT=https://hf-mirror.com
xcodegen generate
# 生成 Readify.xcodeproj 后：
#  - 想直接装到自己手机：open Readify.xcodeproj，选 Team、选真机 Run
#  - 想打无签名 IPA：
xcodebuild -project Readify.xcodeproj -scheme Readify -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  -archivePath "$PWD/build/Readify.xcarchive" \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO archive
mkdir -p build/Payload && cp -R build/Readify.xcarchive/Products/Applications/Readify.app build/Payload/
cd build && zip -qry Readify-unsigned.ipa Payload
```

---

## 四、语音模型细节

### 1. Kokoro（离线神经语音）

- 仓库：`csukuangfj/kokoro-multi-lang-v1_1`（基于 Kokoro-82M，multi-lang；许可证 Apache-2.0）
- 用到的主要文件：`model.onnx`（约 326MB）、`voices.bin`、`tokens.txt`、`lexicon-us-en.txt`、`lexicon-zh.txt`、`espeak-ng-data/`、`dict/`
- 运行时（`KokoroEngine.swift`）：
  ```swift
  let kokoro = sherpaOnnxOfflineTtsKokoroModelConfig(model: model, voices: voices, tokens: tokens,
                                                     dataDir: espeakDir, dictDir: dictDir, lexicon: lexicon)
  let modelConfig = sherpaOnnxOfflineTtsModelConfig(kokoro: kokoro, debug: 0)
  var config = sherpaOnnxOfflineTtsConfig(model: modelConfig)
  let tts = SherpaOnnxOfflineTtsWrapper(config: &config)
  ```
  合成当前页文本 → 写入临时 wav → `AVAudioPlayer` 播放 → 播完自动翻页/下一章。
- 音色：Kokoro 有几十上百个 sid（不同男女声/口音），设置里用 `Stepper` 0–199 选，建议自己逐个试听。
- 速度：`speed` 0.5–2.0；默认 1.0。
- **注意**：模型约 370MB 会打包进 App，所以 IPA 会明显变大（压缩后仍是数百 MB 量级）。

### 2. 系统语音（兜底）

- `AVSpeechSynthesizer`，中文 `zh-CN`；语速 0.5x–2.0x、音调 0.5–2.0。
- 可在 设置 → 辅助功能 → 朗读内容 下载更高质量的「增强语音」。
- 如果 Kokoro 模型缺失/加载失败，自动回退到系统语音并提示。

### 3. 移除模型（更快出包 / 小体积）

不想要神经语音时，把 `.github/workflows/build-ipa.yml` 里 `Download Kokoro multi-lang model` 一步删掉，
再删掉 `project.yml` 里的 `packages:` 与 `dependencies:` 也行；App 仍能编译（`KokoroEngine` 里用
`#if canImport(SherpaOnnx)` 保护），只是朗读只有系统语音。

---

## 五、使用说明

1. 首次打开：空书架 → 右上角 `+` → 选择 TXT；或把 TXT 通过「文件/AirDrop/iTunes 文件共享」放到 我的 iPhone → Readify。
2. 点书进入阅读：左右滑动翻页；底部有 🔊 朗读按钮、页码、上一章/下一章；右上角目录与设置。
3. 设置里把「朗读引擎」切到 **Kokoro 本地神经语音（离线）**，调语速和 sid，返回阅读页点播放即可。
4. 进度自动保存（章节 + 章节内字符偏移），字号/行距变化后会按偏移重排并回到大致相同位置。

---

## 六、已知限制（诚实说明）

- **IPA 不是在这里编译的**：本项目在 Windows 上编写（本机没有 macOS / Xcode / swift），未经实机编译验证；
  IPA 只能由 GitHub Actions 的 macOS runner 或你自己/朋友的 Mac 用 Xcode 生成。首次云端构建如遇
  Swift 小版本适配问题（sherpa-onnx master 更新），按日志提示改一两行 Swift 即可，逻辑与工程都已给出。
- 分页是「按字号/行距/宽度估算每页字数」的近似分页，不是逐字排版测量；极端宽字符/英文混排时可能
  最后一行提前或推后一两个字，不影响阅读。
- 朗读按**当前页文本**合成/朗读，整页读完才翻页（不是逐句高亮卡拉OK）。
- 首次用 Kokoro 朗读一页，会先在后台合成几秒钟（设备越新越快，A13 以上通常 1–4 秒/页）。
- 章节识别覆盖常见「第X章/节/回/卷」「Chapter N」「卷X」「N. 标题」格式；没有标题的 TXT 按 3000 字
  自动切节。

---

## 七、开源与许可

- 本项目代码：可自由修改、自用。
- sherpa-onnx：Apache-2.0（其预编译 iOS xcframework 在构建时由 SPM 从 GitHub 拉取：`sherpa-onnx-v2.0.4-ios-static.xcframework` 等）。
- Kokoro 模型：Apache-2.0（HuggingFace `csukuangfj/kokoro-multi-lang-v1_1`）。
- 仅用于个人学习阅读；请勿分发盗版书籍。
