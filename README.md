# 黑八 · NOIR EIGHT — 原生 iOS 未签名 IPA

《黑八 · NOIR EIGHT》的 **UIKit + Core Graphics** 原生重写版：15 颗目标球、双人同机八球规则、按住台面蓄力、300 Hz 自写物理、运行时合成音效。没有 `WKWebView`、没有 HTML/JS、没有图片/音频/字体文件、没有网络请求、没有第三方库。

![界面预览](Design/preview.png)

## 运行

- 真机：TrollStore 直接安装 `NoirEight-1.0-unsigned.ipa`；AltStore / Sideloadly 由安装器自行重签后安装。
- 构建：推送到 `main` 或手动触发 `Build Unsigned IPA`，见 `.github/workflows/build.yml`。

## 原生实现

| 模块 | 实现 |
| --- | --- |
| 渲染 | `UIView.draw(_:)` + `CGContext`，逐帧绘制台呢、库边、袋口、球、球杆、瞄准线、蓄力环 |
| 循环 | `CADisplayLink` 驱动，300 Hz 固定子步进物理 |
| 物理 | 等质量圆-圆弹性碰撞、库边反射、滚动阻尼、袋口捕获、开球黑八回位 |
| 规则 | Swift 状态机：开球、定球组、犯规、自由球、黑八胜负 |
| 输入 | `touchesBegan/Moved/Ended`，拖动瞄准 + 按住蓄力 + 自由球拖动 |
| 音效 | `AVAudioEngine` 启动时合成 PCM，无音频文件；碰撞力度映射音量 |
| 布局 | UIKit Auto Layout + 安全区；顶部记分板、中央球台、底部状态栏、Intro/结果页、规则弹窗 |
| 资源 | 无图片、无音频、无外部字体、无网络；仅 `Info.plist` 与 App 图标 |

## 构建

1. macOS runner 安装 XcodeGen；
2. `xcodegen generate` 生成 `NoirEight.xcodeproj`；
3. `xcodebuild archive`，显式关闭签名（`CODE_SIGNING_ALLOWED=NO` 等）；
4. 拷贝 `.app` 到 `Payload/` 并压成 IPA；
5. 校验包内没有 `_CodeSignature`、`embedded.mobileprovision`、`CodeResources`、`SC_Info`；
6. 上传 artifact `NoirEight-1.0-unsigned-ipa`。

## 操作

| 操作 | 说明 |
| --- | --- |
| 拖动 / 按住台面 | 同时瞄准与蓄力，松手击球 |
| 轻点台面 | 只调整方向 |
| 自由球时拖动白球 | 放到合法空位 |
| 顶部按钮 | 声音 / 规则 / 重新开局 |

## 结构

```
.
├─ .github/workflows/build.yml      # macOS 未签名构建
├─ Sources/NoirEight/
│  ├─ AppDelegate.swift             # 窗口、方向、音频会话、常亮
│  ├─ GameViewController.swift      # 布局、循环、弹窗与流程
│  ├─ GameEngine.swift              # 物理 + 八球规则
│  ├─ GameView.swift                # Core Graphics 渲染 + 触摸
│  ├─ HUDViews.swift                # 记分板、顶部栏、底部状态
│  ├─ OverlayViews.swift            # Intro/结果、规则弹窗、Toast
│  ├─ SoundEngine.swift             # AVAudioEngine 合成音效
│  ├─ Theme.swift / Models.swift
│  └─ Assets.xcassets/              # AppIcon + 启动底色
├─ Design/                          # 图标母版、生成脚本、预览
├─ Info.plist
└─ project.yml                      # XcodeGen 工程定义
```

## 版本

- `1.0 (2)`，Bundle ID `com.tipcyti.noireight`，显示名「黑八」。
- 支持竖屏与横屏（不含倒置）；状态栏与 Home Indicator 自动隐藏。
