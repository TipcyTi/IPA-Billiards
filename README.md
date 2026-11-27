# 黑八 · NOIR EIGHT — iOS 未签名 IPA

把工作区里的单文件离线台球游戏《黑八 · NOIR EIGHT》封装成原生 iOS App，用 GitHub Actions 的 macOS 机器直接编译、打包，**不使用任何证书或签名**。

- 游戏：完整 15 颗目标球、双人同机八球规则、按住台面蓄力、Web Audio 合成音效；单文件 HTML，零网络请求。
- 外壳：Swift + WKWebView，`loadFileURL` 读取包内 `index.html`，`viewport-fit=cover` 配合安全区，全屏无地址栏。
- 产物：`NoirEight-1.0-unsigned.ipa`（arm64，最低 iOS 16.0，iPhone）。

![界面预览](Design/preview.png)

## 安装

这是完全未签名的包，不能上架 App Store：

- **TrollStore**：直接安装；
- **AltStore / Sideloadly**：由安装器自行签名后装入；
- 仅供自用测试，请确保你拥有设备和账号的合法使用权。

## 构建

推送到 `main` 或手动触发 `Build Unsigned IPA`：

1. macOS runner 安装 XcodeGen；
2. `xcodegen generate` 生成 `NoirEight.xcodeproj`；
3. `xcodebuild archive`，显式关闭签名（`CODE_SIGNING_ALLOWED=NO` 等）；
4. 拷贝 `.app` 到 `Payload/` 并压成 IPA；
5. 校验包内没有 `_CodeSignature`、`embedded.mobileprovision`、`CodeResources`、`SC_Info`；
6. 上传 artifact `NoirEight-1.0-unsigned-ipa`。

本地没有 macOS 时，可只做静态检查：

```bash
python Design/make_icons.py
```

## 操作

| 操作 | 说明 |
| --- | --- |
| 拖动 / 按住台面 | 同时瞄准与蓄力，松手击球 |
| 轻点台面 | 只调整方向 |
| 自由球时拖动白球 | 放到合法空位 |
| 顶部按钮 | 声音 / 全屏 / 规则 / 重新开局 |

## 结构

```
.
├─ .github/workflows/build.yml      # macOS 未签名构建
├─ Sources/NoirEight/
│  ├─ AppDelegate.swift             # 窗口、方向、音频会话、常亮
│  ├─ GameViewController.swift      # 全屏 WKWebView
│  └─ Assets.xcassets/              # AppIcon + 启动底色
├─ Web/index.html                   # 游戏本体（离线单文件）
├─ Design/                          # 图标母版、生成脚本、预览
├─ Info.plist
└─ project.yml                      # XcodeGen 工程定义
```

## 版本

- `1.0 (1)`，Bundle ID `com.tipcyti.noireight`，显示名「黑八」。
- 支持竖屏与横屏（不含倒置）；状态栏与 Home Indicator 自动隐藏。
