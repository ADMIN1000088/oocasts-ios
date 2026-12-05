# 小O投屏 · iPhone 端（1.0.7）

Windows 上写代码、GitHub 免费 macOS 机器编包、Windows 上用 Apple ID 自签安装。全程 0 元。

## 结构

```
ios/
├─ project.yml                        XcodeGen 工程描述（CI 里现场生成 .xcodeproj）
├─ OOCastSend/AppDelegate.swift       首页 UI + 拉起系统录屏选择器
├─ BroadcastExtension/SampleHandler.swift   录屏广播扩展：抓屏 → JPEG → 发电脑
└─ .github/workflows/build.yml        GitHub Actions：macOS 上编出未签名 .ipa
```

## 走的还是小O投屏自己的协议

- 发现：UDP 8870 广播 `OO1|id|名字|phone|8871`，电脑回 `OO1|id|名字|pc|8871`
- 画面：TCP 8871，握手 `OO3|iPhone|id\r\n` → 电脑回 `OK|电脑名\r\n`，之后每帧 `4 字节大端长度 + JPEG`
- 电脑端不用改，现有接收窗口直接就能显示 iPhone 画面

## 三步装到 iPhone

1. **建仓库 → 让 CI 编包**：GitHub 新建仓库，把这个 `ios/` 里的全部内容传到仓库根目录，Actions 跑完在 Artifacts 里下 `oocasts-ios-ipa`。
2. **Windows 装自签工具**：装 iTunes（微软商店版即可）+ Sideloadly。手机连电脑，把 `.ipa` 拖进 Sideloadly，填你的 Apple ID，点 Start（会要 Apple ID 密码，可能还要 App 专用密码）。
3. **手机上信任**：设置 → 通用 → VPN 与设备管理 → 开发者 App → 信任。

## 已知限制（不是 bug，是苹果的规矩）

- 免费账号签的包 **7 天过期**，过期后重跑一次 Sideloadly 即可，数据不丢。
- 一个 Apple ID 同时最多 3 个自签 App。
- 首次点“开始投屏”会弹「允许访问本地网络」，必须点允许，否则找不到电脑。
- 应用退到后台不影响投屏（录屏是系统级进程），但手机锁屏会暂停画面。