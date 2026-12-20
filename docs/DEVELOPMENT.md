# 技术开发文档

**关联 PRD**：`docs/PRD.md`  
**工作名**：UniFile（替换为你的 Bundle 名）  
**技术栈**：Swift 5.9+、iOS 15+、UIKit 为主 + SwiftUI 局部、Xcode 15+（**需在 macOS 上构建**）  
**文档版本**：1.0

---

## 1. 开发环境与仓库约定

### 1.1 你在 Windows 上能做什么

| 工作 | 工具 |
|------|------|
| 维护 PRD/本文档、接口草案 | 任意编辑器 |
| 架构图、JSON Schema | 本仓库 `Filebar/docs/` |
| Android/Flutter 原型（可选） | 验证业务逻辑 |

### 1.2 必须有 macOS 的环节

- Xcode 编译、签名、Simulator、TestFlight  
- 真机调试 NAS/局域网、Bonjour  
- Archive 与 App Store Connect  

推荐：**云 Mac 按小时**（仅打包）或借一台 Mac mini。

### 1.3 建议仓库结构（新建 Xcode 工程后）

```text
UniFile/
├── App/                    # @main, SceneDelegate, Tab
├── Modules/
│   ├── Core/               # VirtualPath, FileItem, Errors
│   ├── ConnectionKit/      # ConnectionManager, Keychain
│   ├── Adapters/
│   │   ├── Local/
│   │   ├── WebDAV/
│   │   ├── SMB/
│   │   ├── SFTP/
│   │   ├── CloudOAuth/
│   │   ├── Alist/
│   │   ├── Emby/
│   │   └── IPTV/
│   ├── BrowserUI/
│   ├── PlayerKit/
│   ├── LibraryKit/
│   ├── TransferKit/        # WiFi HTTP upload
│   ├── ArchiveKit/
│   └── SettingsUI/
├── Extensions/
│   └── ShareExtension/
├── Resources/
├── Tests/
└── docs/                   # 与 Filebar/docs 同步或迁移
```

---

## 2. 架构

### 2.1 分层

```mermaid
flowchart TB
  subgraph presentation [Presentation]
    BrowserVC[BrowserViewController]
    LibraryVC[LibraryViewController]
    PlayerVC[PlayerContainerViewController]
    SettingsNC[Settings Navigation]
  end
  subgraph application [Application Services]
    ConnMgr[ConnectionManager]
    BrowseSvc[BrowseService]
    PlayCoord[PlaybackCoordinator]
    DownloadMgr[DownloadManager]
    SyncSvc[ConnectionSyncService]
  end
  subgraph domain [Domain]
    FileItem[FileItem]
    VirtualPath[VirtualPath]
    Connection[Connection]
    PlaybackState[PlaybackState]
  end
  subgraph adapters [Volume Adapters]
    VolumeProtocol[VolumeProtocol]
  end
  presentation --> application
  application --> domain
  BrowseSvc --> VolumeProtocol
  PlayCoord --> VolumeProtocol
```

### 2.2 依赖规则

- `Presentation` → `Application` → `Domain` ← `Adapters`  
- `Adapters` **不得** import UIKit  
- 播放器依赖 `VolumeProtocol` 的 **只读流**，不依赖具体 SMB 类型  

---

## 3. 领域模型

### 3.1 FileItem

```swift
struct FileItem: Identifiable, Hashable {
    enum Kind: String, Codable {
        case directory, file, symlink, unknown
    }
    let id: String              // 适配器内稳定 ID
    let name: String
    let kind: Kind
    let size: Int64?
    let modifiedAt: Date?
    let createdAt: Date?
    let mimeHint: String?       // 可选，用于图标
    let extras: [String: String] // 如 Emby itemId, duration
}
```

### 3.2 VirtualPath

```swift
struct VirtualPath: Codable, Hashable {
    let locationId: UUID        // 对应 Connection.id
    let components: [String]    // 相对路径分段，"" 表示根
}
```

### 3.3 Connection

```swift
struct Connection: Identifiable, Codable {
    let id: UUID
    var displayName: String
    var kind: ConnectionKind
    var iconName: String?
    var tags: [String]
    var sortIndex: Int
    var credentialRef: String   // Keychain account key
    var metadata: ConnectionMetadata  // 每种类型的 Codable 子结构
}

enum ConnectionKind: String, Codable {
    case localDocuments
    case localBookmark
    case webdav, ftp, sftp, smb
    case googleDrive, oneDrive, dropbox, box, pCloud
    case alist
    case emby, jellyfin
    case iptvPlaylist
}
```

### 3.4 VolumeProtocol（核心端口）

```swift
protocol VolumeProtocol: Sendable {
    var locationId: UUID { get }
    var displayName: String { get }
    var capabilities: VolumeCapabilities { get }

    func list(path: VirtualPath) async throws -> [FileItem]
    func metadata(path: VirtualPath, item: FileItem) async throws -> FileMetadata
    func openReadStream(path: VirtualPath, item: FileItem, range: ByteRange?) async throws -> AsyncThrowingStream<Data, Error>

    // 可选能力 — 默认 throw unsupported
    func createDirectory(path: VirtualPath, name: String) async throws
    func delete(path: VirtualPath, items: [FileItem]) async throws
    func move(from: VirtualPath, to: VirtualPath, items: [FileItem]) async throws
    func upload(path: VirtualPath, localURL: URL, progress: Progress?) async throws
}

struct VolumeCapabilities: OptionSet {
    let rawValue: UInt32
    static let list = Self(1 << 0)
    static let read = Self(1 << 1)
    static let write = Self(1 << 2)
    static let randomAccess = Self(1 << 3)  // MPV 直链需要
    static let thumbs = Self(1 << 4)
    static let backgroundDownload = Self(1 << 5)
}
```

### 3.5 工厂注册

```swift
protocol VolumeFactory {
    func makeVolume(connection: Connection) async throws -> VolumeProtocol
}

final class VolumeRegistry {
    func register(_ kind: ConnectionKind, factory: VolumeFactory)
    func volume(for connection: Connection) async throws -> VolumeProtocol
}
```

---

## 4. 模块实现要点

### 4.1 ConnectionManager

| 职责 | 说明 |
|------|------|
| CRUD | `connections.json` + Keychain |
| 凭证 | 密码/Token/OAuth refresh 存 Keychain，`credentialRef = "conn.\(uuid)"` |
| 解析 | 调用 `VolumeRegistry` |
| iCloud | P2：`NSUbiquitousKeyValueStore` 仅存 Connection 元数据 **不含** secret |

**持久化路径**：`Application Support/connections.json`（加密敏感字段仅用 Keychain）。

### 4.2 Local Adapter

- `Documents`：`FileManager`  
- `localBookmark`：`bookmarkData` 恢复 `startAccessingSecurityScopedResource()`  

### 4.3 WebDAV / FTP（FilesProvider）

- SPM：[FilesProvider](https://github.com/amosavian/FileProvider)（iOS 目标）  
- 映射 `WebDAVFileProvider` / `FTPFileProvider` → `VolumeProtocol`  
- 自签：`URLSessionDelegate` 接受证书（设置项控制，默认警告）

### 4.4 SMB

- **AMSMB2**（SPM）  
- Bonjour：`NWBrowser` for `_smb._tcp`  
- 设置项：`forceSMBv1`、`enableSMBv302Footer` 映射 `AMSMB2` 参数（查库文档）

### 4.5 SFTP

- **NMSSH**（CocoaPods 或 SPM fork）— 注意维护状态，评估 **Citadel** / **SwiftNIO SSH** 长期方案  
- 支持密码；密钥 P2

### 4.6 OAuth 云盘

| 服务 | SDK / API | Redirect |
|------|-----------|----------|
| Google | GoogleSignIn + Drive API v3 | URL Scheme |
| Microsoft | MSAL | `msauth.<bundleId>` |
| Dropbox | OAuth2 PKCE 自实现 | `yourapp-oauth://` |

**流程**：

1. `ASWebAuthenticationSession` 或 SDK 拿 code/token  
2. 存 Keychain  
3. `*VolumeFactory` 带 refresh  

**不要**在没有授权的情况下爬取百度/115 私有 API；国内盘 **P3 走 Alist**。

### 4.7 Alist Adapter（P1 推荐）

- OpenAPI：`/api/fs/list`、`/api/fs/get`、下载直链  
- 一条 Connection = Alist baseURL + token  

### 4.8 Emby / Jellyfin

- REST：`/emby/Users/AuthenticateByName`、`/Items`、`/Videos/{Id}/stream`  
- `isJellyfin`：仅改 base path / header（对标逻辑）  
- 进度：`/Sessions/Playing/Progress`  

### 4.9 IPTV

- 解析 M3U：`#EXTINF`、分组  
- 播放：URL 交 `PlayerFacade`（HLS 用 AVPlayer）

---

## 5. 文件浏览 UI

### 5.1 BrowserViewController

- `UICollectionView` + `UICollectionViewDiffableDataSource`  
- Section：面包屑 + 文件列表  
- Context Menu：打开、信息、删除、分享、重命名  

### 5.2 缩略图管道

```text
FileItem → ThumbnailRequest → Cache(disk) → Provider
                                    ↓
              远程无 thumbs：QuickLook / 占位图标 / 视频通用图标
```

### 5.3 批量重命名

- 规则引擎：序号、日期、正则替换（PRD FR-BRW-005）  
- 预览列表 → 确认 → 适配器循环 `move`/`rename` API  

---

## 6. 播放器（PlayerKit）

### 6.1 PlayerFacade

```swift
enum PlayerBackend {
    case avPlayer
    case mpv
    case vlc
}

protocol PlayerFacadeDelegate: AnyObject {
    func playerDidUpdateTime(_ current: TimeInterval)
    func playerDidFinish()
}

final class PlayerFacade {
    func play(item: PlayableItem, backend: PlayerBackend) throws
    func loadExternalSubtitle(url: URL)
    var supportsRemoteRandomAccess: Bool { get }
}
```

### 6.2 后端选型（对标策略）

```swift
func selectBackend(location: ConnectionKind, file: FileItem, userPrefs: VideoPrefs) -> PlayerBackend {
    if userPrefs.forceSystemPlayer { return .avPlayer }
    if isSMBLike(location) && !userPrefs.mpvForSMBv1Only { return .avPlayer /* 或先缓存再 mpv */ }
    if needsMKV(file) { return .mpv }
    return .avPlayer
}
```

### 6.3 远程播放缓存

- `TransferKit` 写入 `Caches/streams/<uuid>.part`  
- 边下边播：`VolumeProtocol.openReadStream` → MPV `custom stream`（MPVKit 文档）  
- 播放器关闭删除临时文件（对标开关：慎用磁盘）

### 6.4 SPM 依赖（播放）

| 库 | 用途 |
|----|------|
| [MPVKit](https://github.com/mpvkit/MPVKit) | 主播放器 |
| MobileVLCKit | 兜底（注意 LGPL 义务） |
| 系统 AVKit | PiP/HDR |

### 6.5 音乐

- `AVQueuePlayer` 或 MPV 音频模式  
- `MPNowPlayingInfoCenter` + 远程控制  

### 6.6 字幕

- MPV：`loadExternalSubtitle`  
- 在线：独立 `SubtitleProvider` 协议（Shooter/Assrt HTTP）  

---

## 7. 下载（DownloadManager）

- 基于 **Tiercel** 或 URLSession `downloadTask`  
- 模型：`DownloadTask(id, sourcePath, destURL, state)`  
- UI：前台队列；后台能力按协议标 `capabilities.backgroundDownload`  

---

## 8. Wi‑Fi 传文件（TransferKit）

- 内嵌 **GCDWebServer**（或轻量自研 `NWListener` + 静态页）  
- 绑定 `Documents` 可写目录  
- Bonjour 发布 `_http._tcp`（可选）  
- 生命周期：进入「Wi‑Fi 传输」页启动，离开停止  

---

## 9. 压缩（ArchiveKit）

| 格式 | 库 |
|------|-----|
| Zip | ZIPFoundation / SSZipArchive |
| 7z | PLzmaSDK（P2） |
| Rar | 解耦为「用系统分享解压」或 UnrarKit（P2，许可） |

---

## 10. 媒体库（LibraryKit）

### 10.1 SQLite Schema

```sql
CREATE TABLE playback_history (
  id TEXT PRIMARY KEY,
  location_id TEXT NOT NULL,
  virtual_path TEXT NOT NULL,
  item_id TEXT NOT NULL,
  title TEXT,
  position_sec REAL,
  duration_sec REAL,
  updated_at REAL
);
CREATE INDEX idx_history_updated ON playback_history(updated_at DESC);
```

### 10.2 继续观看

- 查询 `position_sec / duration_sec > 0.05 AND < 0.95`  
- 与 Emby 进度合并时以 **时间戳新者** 为准（P2）  

---

## 11. 设置与 Feature Flags

```swift
enum FeatureFlag: String {
    case labPlex, labCast, labDanmaku, labFnOS
}
```

- `UserDefaults` + Pro entitlement 检查  
- 实验室默认 **关**

---

## 12. 商业化

### 12.1 StoreKit 2

- 产品 ID：`pro.lifetime`（示例）  
- `Transaction.currentEntitlements`  

### 12.2 RevenueCat（可选）

- 封装 `Purchases.shared`  
- 与 PRD FR-IAP 对齐权益表  

### 12.3 Pro 门禁

```swift
protocol ProGate {
    func isProActive() async -> Bool
}
```

---

## 13. 扩展（Share Extension）

- App Group：`group.<yourbundle>`  
- `FileboxAction` 对标：接收最多 99 个文件 → 拷贝到 Group 容器 → 通知主 App  
- Info.plist：`NSExtensionActivationSupportsFileWithMaxCount` = 99  

---

## 14. Info.plist 清单

| Key | 值 / 说明 |
|-----|-----------|
| `UIFileSharingEnabled` | true |
| `LSSupportsOpeningDocumentsInPlace` | true |
| `NSBonjourServices` | `_smb._tcp`, `_webdav._tcp`, … |
| `NSLocalNetworkUsageDescription` | 发现 NAS |
| `NSAppTransportSecurity` | 按需 `NSAllowsArbitraryLoads` + 审核说明 |
| `UIBackgroundModes` | `audio` |
| `CFBundleURLTypes` | OAuth schemes |
| `UIApplicationSupportsMultipleScenes` | iPad true（P2） |

---

## 15. 错误处理

```swift
enum UniFileError: Error {
    case authExpired(ConnectionKind)
    case network(underlying: Error)
    case notSupported(String)
    case pathNotFound(VirtualPath)
    case cancelled
}
```

- UI：`NSError` 映射为用户可读 + **可重试** 标记  
- OAuth 过期 → 引导重新登录  

---

## 16. 日志与诊断

- `os.Logger` 分 subsystem  
- 反馈：打包最近日志（脱敏 token）  
- 避免记录完整 URL 带密码  

---

## 17. 测试策略

| 层 | 内容 |
|----|------|
| Unit | VirtualPath、批量重命名规则、M3U 解析 |
| Adapter 集成 | Mock HTTP WebDAV（Docker）、本地 SMB 虚拟机（P1） |
| UI | 关键流程 XCUITest：添加 WebDAV → 列表 → 播放 |
| 真机 | SMB v1/v3、大文件 seek、后台音频 |

Windows 上可跑：**Swift Package 纯逻辑测试**（若抽成 SPM 模块）— 需在 Mac 或 Linux Swift 工具链。

---

## 18. CI/CD（建议）

```yaml
# 需 macos-latest runner
- xcodebuild test -scheme UniFile -destination 'platform=iOS Simulator,name=iPhone 15'
- xcodebuild archive ... # 签名 secrets
```

无 Mac 时：CI 仅跑 **lint + docs**；Archive 手动云 Mac。

---

## 19. 分阶段实现检查表

### Phase 1 — MVP（4–8 周，有 Mac）

- [ ] Xcode 工程 + Tab + Connection CRUD  
- [ ] Local + WebDAV `VolumeProtocol`  
- [ ] Browser UI 列表/排序/多选  
- [ ] PlayerFacade AVPlayer + MPV 本地  
- [ ] Zip 解压  
- [ ] playback_history SQLite  

### Phase 2 — 局域网与传输（3–4 周）

- [ ] SMB + Bonjour  
- [ ] SFTP  
- [ ] Tiercel 下载  
- [ ] GCDWebServer 上传页  
- [ ] 字幕外挂  

### Phase 3 — 云与库（持续）

- [ ] Alist  
- [ ] Google 或 Microsoft OAuth 选一  
- [ ] Emby/Jellyfin  
- [ ] Share Extension + App Group  
- [ ] StoreKit Pro  

---

## 20. SPM / 第三方依赖汇总

| 依赖 | 模块 | 备注 |
|------|------|------|
| FilesProvider | WebDAV/FTP | |
| AMSMB2 | SMB | |
| NMSSH / 替代 | SFTP | 评估维护 |
| MPVKit | 播放 | 体积 |
| MobileVLCKit | 播放 | LGPL |
| Tiercel | 下载 | |
| GCDWebServer | Wi‑Fi | |
| ZIPFoundation | 压缩 | |
| KeychainAccess（可选） | 凭证 | 可自封装 Security |

---

## 21. 与对标样本的追溯

| PRD 章节 | 证据文件 |
|----------|----------|
| 连接类型 | `evidence/E-subagent-adapters.md` |
| 设置/文案 | `evidence/E-subagent-ui-strings.md` |
| 架构 | `evidence/E-implementation-guide.md` |
| 系统入口 | `evidence/E-subagent-bundle-surface.md` |

---

## 22. 法律与合规声明（开发必读）

- 本文档基于 **公开接口与静态元数据** 做**原创实现**设计，不复制 Filebar 闭源代码。  
- 网盘集成遵守各平台开发者协议；无协议则通过 **Alist** 或放弃。  
- VLC/LGPL 遵守动态链接与源码提供义务。

---

**维护**：接口变更请同步 `PRD.md` FR ID 与本节模型定义。