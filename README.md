# UniFile

在一个 App 里管理本地、WebDAV 与 SMB 文件，并直接播放影音。

## 1.0

- 本机 Documents、WebDAV、SMB2/3
- 浏览、搜索、排序、列表/图标、属性、预览
- 新建、重命名、复制、移动、删除、分享、导入
- 下载/上传队列、Zip 解压与压缩
- 播放历史、继续观看、AVPlayer 与 MPV、倍速
- 简体中文与英文，`unifile://` 打开

需求见 `docs/PRD.md`。决策见 `docs/adr/`。完善计划见 `docs/PLAN-1.0-COMPLETE.md`。

1.5 起才包含 Alist、OAuth、字幕；2.0 才包含 Emby/Jellyfin、分享扩展与 Pro。

## 构建

本仓库用 XcodeGen 生成工程。在 macOS 上：

```bash
brew install xcodegen
xcodegen generate
open UniFile.xcodeproj
```

编译与测试走 GitHub Actions：`macos-26`、Xcode 26.6、iPhone 17 / iOS 26.5。

发行包由 `.github/workflows/release.yml` 在打 `v*` 标签时生成，并发布到 GitHub Releases。当前流程产出未签名 IPA。

## 许可

应用代码按仓库后续声明发布。第三方：

- MPVKit / libmpv / FFmpeg：LGPL
- AMSMB2 / libsmb2：LGPL 2.1，动态链接
- ZIPFoundation：MIT
