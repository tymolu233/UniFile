# UniFile

在一个 App 里管理本地、WebDAV 与 SMB 文件，并直接播放影音。

## 1.0 MVP

- 本机 Documents、WebDAV、SMB2/3
- 浏览、排序、文件操作、下载、上传、Zip 解压
- 播放历史与继续观看
- AVPlayer 与 MPV

需求见 `docs/PRD.md`。决策见 `docs/adr/`。

## 构建

本仓库用 XcodeGen 生成工程。在 macOS 上：

```bash
brew install xcodegen
xcodegen generate
open UniFile.xcodeproj
```

编译与测试走 GitHub Actions：`macos-26`、Xcode 26.6、iPhone 17 / iOS 26.5。

## 许可

应用代码按仓库后续声明发布。第三方：

- MPVKit / libmpv / FFmpeg：LGPL
- AMSMB2 / libsmb2：LGPL 2.1，动态链接
- ZIPFoundation：MIT
