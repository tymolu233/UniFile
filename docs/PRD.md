# 产品需求文档（PRD）

**项目名称（工作名）**：UniFile / 你的品牌名  
**对标参考**：Filebar 1.4.16（静态分诊，非 1:1 克隆）  
**文档版本**：1.0  
**目标平台**：iOS 15+、iPadOS 15+（二期：Apple TV、macOS Catalyst 可选）  
**编写环境说明**：需求可在 Windows 上维护；iOS 编译与上架需 macOS。

---

## 1. 文档目的与范围

### 1.1 目的

定义一款 **统一文件位置 + 多媒体播放 + 媒体库** 的 iOS 生产力/影音应用，对标 Filebar 已验证的能力面，形成可评审、可拆 sprint、可验收的需求基线。

### 1.2 范围

| 在范围内 | 不在范围内（V1） |
|----------|------------------|
| 本地文件、协议盘、网盘 OAuth、Alist 聚合 | 完整复刻每家国内网盘非公开 API |
| 视频/音频播放、字幕、Library 历史 | Plex 完整客户端级功能 |
| 压缩解压、Wi‑Fi 传文件、分享扩展 | 投屏/Screencast 量产级（可作实验室） |
| Emby/Jellyfin 核心浏览与播放 | Windows/Android 正式版 |
| StoreKit 买断/订阅 Pro | 逆向 Filebar 闭源实现 |

### 1.3 术语

| 术语 | 定义 |
|------|------|
| **位置（Location）** | 用户可浏览的文件根：本地、某条连接、某网盘账号、Emby 库等 |
| **连接（Connection）** | 保存的远程登录配置（含凭证引用，不落明文密码到 iCloud） |
| **虚拟路径（VirtualPath）** | 位置内层级路径，对 UI 统一，对适配器可映射为协议路径 |
| **Pro** | 付费解锁的主题、图标、高级播放/实验室能力等 |

### 1.4 证据来源

`Filebar/evidence/`：`E-subagent-ui-strings.md`、`E-implementation-guide.md`、`E-subagent-adapters.md`、`E-subagent-bundle-surface.md`。

---

## 2. 产品愿景与定位

### 2.1 一句话

**在一个 App 里管理所有文件来源，并直接播放几乎任何格式的影音。**

### 2.2 目标用户

| 画像 | 需求 |
|------|------|
| NAS 用户 | SMB/WebDAV/SFTP，大文件视频边下边播 |
| 网盘用户 | OAuth 登录，目录与播放一体 |
| 影音重度 | MKV、外挂字幕、播放记录、继续观看 |
| Emby/Jellyfin 家庭用户 | 海报墙、剧集、进度同步（V2） |
| 轻度用户 | 本地导入 + Wi‑Fi 从电脑传文件 |

### 2.3 竞争差异（自研可强调）

- 协议 + 网盘 + 播放器 **一体化**（非纯播放器）
- **Alist** 聚合减少对接家数
- 可配置 **SMB/MPV 策略**（兼容性开关）
- 隐私：**连接与文件默认不上传厂商服务器**（自研策略需写入隐私政策）

---

## 3. 信息架构与导航

### 3.1 主导航（Tab）

| Tab | 名称 | 核心内容 |
|-----|------|----------|
| T1 | **文件** | 位置列表、当前目录浏览、搜索 |
| T2 | **云端** | 连接管理、添加服务（可与 T1 合并为侧边栏，V1 建议单「文件」入口 + 连接面板） |
| T3 | **媒体库** | 继续观看、播放历史、收藏（Emby/本地） |
| T4 | **设置** | 见 3.2 |

> 对标：Filebar 有 Library Tab、RootTabViewController；V1 可用 **3 Tab：浏览 / 库 / 设置** 降低工期。

### 3.2 设置结构（对标 Filebar）

| 分组 | 子项 |
|------|------|
| **通用** | 清除缓存、Library 播放历史、记住上次 Tab、清除 IAP 缓存、测试 IAP 网络 |
| **文件** | 缩略图（图/视频/音频/EPUB/PDF/文本）、隐藏扩展名、隐藏文件、排序规则、文件夹主题 |
| **云端** | 默认清晰度、同步播放记录（阿里等）、iCloud 同步连接 |
| **外观** | 主题、字体、tint、**备用 App 图标**（Pro） |
| **视频播放器** | 默认引擎（系统/MPV/VLC）、MPV 设置、SMBv1 专用 MPV、字幕、弹幕、PiP、HDR、缓存流 |
| **音乐播放器** | 播放模式（目录/递归/选中）、封面 |
| **实验室** | Plex 尝鲜、投屏早期、fnOS 等 — **默认关，带风险提示** |
| **应用锁** | Face ID / 密码、启动即锁 |
| **关于** | 语言、反馈与日志、评价、启动页、联系我们 |

---

## 4. 功能需求

以下用 **P0/P1/P2** 标注优先级。ID 格式 `FR-模块-序号`。

### 4.1 连接与位置（FR-CONN）

#### FR-CONN-001 添加本地（P0）

- 使用 App Sandbox `Documents`
- 支持 **文件共享**（iTunes/Finder 可见，`UIFileSharingEnabled`）
- **挂载本地目录**：通过 Security-Scoped Bookmark 引用用户从「文件」App 选的文件夹（P1）

#### FR-CONN-002 WebDAV（P0）

- 字段：显示名、主机、端口、路径、用户名、密码、图标（P1）
- TLS：允许自签证书（设置 ATS 例外说明，见非功能）
- 高级：超时、是否验证证书（P1）

#### FR-CONN-003 FTP（P1）

- Active / Passive / Extended Passive
- 编码（UTF-8 优先，P2）

#### FR-CONN-004 SFTP（P1）

- 密码 / 私钥（P2）

#### FR-CONN-005 SMB / NAS（P0）

- 手动：地址、共享名、域、用户、密码
- **发现共享**：Bonjour `_smb._tcp` + 手动扫描（P1）
- **Force SMBv1**、**SMB v3.0.2 兼容** 开关（对标文案）
- 群晖：DSM 登录 + **两步验证** 提示（P2）

#### FR-CONN-006 网盘 OAuth（分期）

| 服务 | 优先级 | 说明 |
|------|--------|------|
| Google Drive | P1 | OAuth2，Team Drive 绑定 P2 |
| OneDrive | P1 | `msauth.<bundleid>` 回调 |
| Dropbox | P2 | PKCE |
| Box / pCloud | P2 | |
| 阿里云盘 Open | P2 | 备份盘/资源盘、回收站 |
| 百度 / 夸克 / 115 / 123 | P3 | 仅官方/开放 API 或 **经 Alist** |
| **Alist** | **P1** | URL + Token，一次接入多盘 |

#### FR-CONN-007 媒体服务器（P2）

- **Emby**：服务器 URL、令牌、库浏览、剧集、播放进度上报
- **Jellyfin**：与 Emby API 兼容分支
- **fnOS**（P3，实验室）
- **Plex**（P3，Pro 实验室，文案级早期）

#### FR-CONN-008 IPTV（P2）

- M3U/M3U8 URL 或文件
- 分组、频道列表、自动刷新（P2）

#### FR-CONN-009 连接管理（P0）

- 列表：排序、标签、置顶、强制刷新
- 编辑 / 删除（tvOS 文案：播放暂停键编辑 — 二期）
- **电影模式**：进入远程目录时 UI 简化（P2）
- 隐藏服务器地址（隐私，P2）

#### FR-CONN-010 iCloud 同步连接（P2）

- 仅同步 **连接元数据**（加密令牌存 Keychain，同步引用）
- 文案级：iPhone 添加 → Apple TV 可见（需 tvOS target）

#### FR-CONN-011 Wi‑Fi 传文件（P1）

- 局域网 HTTP 服务 + 网页上传（对标 GCDWebServer）
- 展示 URL、同 Wi‑Fi 提示
- 上传时：**勿锁屏/离开 App** 警告

---

### 4.2 文件浏览（FR-BRW）

#### FR-BRW-001 列表与视图（P0）

- 列表 / 图标
- 排序：名称、日期、大小、类型；升/降序；文件夹置顶
- 显示：扩展名、隐藏文件、完整时间、剩余空间、视频时长

#### FR-BRW-002 缩略图（P1）

- 图/视频/音频/EPUB/PDF/文本
- **声明**：SMB/WebDAV 等可能无视频缩略图（对标提示）

#### FR-BRW-003 搜索（P1）

- 当前目录 / 全局（P2）

#### FR-BRW-004 文件操作（P0）

| 操作 | 优先级 |
|------|--------|
| 新建文件夹 | P0 |
| 重命名 | P0 |
| 复制 / 移动 | P0 |
| 删除 | P0 |
| 分享（系统面板） | P0 |
| 多选 | P0 |
| 批量重命名 | P1 |
| 书签 / 快捷方式 | P1 |
| 属性信息面板 | P1 |
| 用其他 App 打开（Infuse 等 URL scheme 查询） | P2 |

#### FR-BRW-005 压缩与解压（P1）

- Zip 解压/压缩；密码压缩（P2）
- Rar / 7z（P2，注意授权与体积）
- 解压完成是否删除源包
- 私有目录 / 保护文件（P2）

#### FR-BRW-006 下载与上传（P0）

- 从远程下载到本地（队列）
- 上传到当前远程路径
- **前台约束**：部分协议不支持后台下载时提示（对标）

#### FR-BRW-007 回收站（P2）

- 云盘回收站（如阿里云 trash）与本地删除确认

---

### 4.3 播放（FR-PLAY）

#### FR-PLAY-001 视频（P0）

- 引擎：**AVPlayer（系统）**、**MPV**、**VLC 兜底**（P1）
- 格式：MP4/MOV 必达；MKV/AVI/FLV 等由 MPV/VLC
- 控制：进度、倍速、音轨、画质（云盘原画/转码 P2）
- **打开方式**：内置 / **系统播放器**（P1）
- PiP、外接显示（P2）
- HDR（P2，Pro）

#### FR-PLAY-002 SMB/协议与 MPV 策略（P1）

- 文案逻辑：**MPV 对 SMB/NFS/FTP/SFTP 可能不可用**
- 独立开关：**仅 SMB v1 使用 MPV**
- 策略实现：远程 → 缓存到临时文件 → 再交 MPV（P1）

#### FR-PLAY-003 字幕（P1）

- 内嵌 / 外挂加载
- 双字幕（P2，Pro）
- 样式：字体、位置、背景、缩放、延迟
- ASS 样式忽略开关（对标）
- 在线源：Shooter / Assrt 等（**仅用公开 API**，P2）

#### FR-PLAY-004 弹幕（P3）

- 本地 XML；dandanplay / 自定义服务器（实验室）
- 文件头哈希匹配（对标 15–16MB）

#### FR-PLAY-005 音乐（P1）

- 本地与远程
- 模式：当前目录 / 递归 / 选中列表
- ID3 封面（P1）
- 后台播放（`audio` background mode）

#### FR-PLAY-006 播放历史与进度（P1）

- SQLite 记录：路径、位置 ID、秒数、总时长、时间戳
- Library：**继续观看**、历史列表、从库中隐藏但保留记录（对标开关）
- Emby/Jellyfin 进度同步（P2）

#### FR-PLAY-007 EPUB（P2）

- 阅读、主题（亮/暗/护眼/灰阶）、书签

#### FR-PLAY-008 文本（P2）

- 新建/编辑文本（轻量编辑器，对标 Runestone 级能力可降级为 UITextView + 高亮）

---

### 4.4 媒体库（FR-LIB）

| ID | 需求 | 优先级 |
|----|------|--------|
| FR-LIB-001 | 继续观看 | P1 |
| FR-LIB-002 | 播放历史 | P1 |
| FR-LIB-003 | 收藏视频/剧集（Emby） | P2 |
| FR-LIB-004 | 管理媒体库 / 隐藏库 | P2 |

---

### 4.5 扩展与系统整合（FR-SYS）

| ID | 需求 | 优先级 |
|----|------|--------|
| FR-SYS-001 | **Share/Action Extension**：「拷贝到 App」，最多 99 项 | P1 |
| FR-SYS-002 | App Group 与主 App 共享容器 | P1 |
| FR-SYS-003 | URL Scheme：`yourapp`、`yourapp-oauth` | P0 |
| FR-SYS-004 | Bonjour 声明 `_ftp/_smb/_webdav/_sftp/_nfs` | P1 |
| FR-SYS-005 | 文档类型 `public.item` Alternate | P1 |
| FR-SYS-006 | 备用图标（Pro） | P2 |
| FR-SYS-007 | 多 Scene、iPad 多窗口 | P2 |
| FR-SYS-008 | 外接屏播放 Scene | P3 |

---

### 4.6 安全与账户（FR-SEC）

| ID | 需求 | 优先级 |
|----|------|--------|
| FR-SEC-001 | 应用锁 Face ID / 密码 | P1 |
| FR-SEC-002 | 凭证 Keychain 存储 | P0 |
| FR-SEC-003 | 可选证书 Pinning（NAS） | P2 |
| FR-SEC-004 | 反馈上传**加密**诊断日志（可选） | P2 |

---

### 4.7 商业化（FR-IAP）

| ID | 需求 | 优先级 |
|----|------|--------|
| FR-IAP-001 | **Pro 买断**（对标终身） | P1 |
| FR-IAP-002 | StoreKit 2 + 可选 RevenueCat | P1 |
| FR-IAP-003 | Pro 权益：主题/图标、高级字幕、Plex 实验室、部分云功能 | P1 |
| FR-IAP-004 | 恢复购买、 entitlement 校验失败提示 | P1 |

---

## 5. 非功能需求（NFR）

### 5.1 性能

| ID | 要求 |
|----|------|
| NFR-PERF-001 | 万级文件目录：分页加载，主线程不阻塞 |
| NFR-PERF-002 | 缩略图：磁盘缓存 + 并发上限 |
| NFR-PERF-003 | 播放器首帧：局域网 < 3s（千兆环境目标，非 KPI 合同） |

### 5.2 可靠性

| ID | 要求 |
|----|------|
| NFR-REL-001 | 下载断点续传（Tiercel 类库） |
| NFR-REL-002 | 网络切换提示、OAuth 令牌刷新 |
| NFR-REL-003 | 崩溃收集（Firebase/Sentry 二选一） |

### 5.3 安全与合规

| ID | 要求 |
|----|------|
| NFR-SEC-001 | 隐私政策：令牌与文件不经自有服务器（若真如此） |
| NFR-SEC-002 | ATS：如需任意加载，App Store 审核说明 NAS 场景 |
| NFR-SEC-003 | 不上传用户网盘文件到分析后台 |
| NFR-SEC-004 | 第三方 SDK 隐私清单（Privacy Nutrition） |

### 5.4 国际化

| ID | 要求 |
|----|------|
| NFR-I18N-001 | V1：简体中文 + 英文 |
| NFR-I18N-002 | 字符串表与 Filebar 键位无关，自研文案 |

### 5.5 体积

| ID | 要求 |
|----|------|
| NFR-SIZE-001 | 含 MPV+VLC 预期 **80–120MB** IPA；评估按需下载或 Pro 分包（P2） |

### 5.6 可维护性

| ID | 要求 |
|----|------|
| NFR-MAINT-001 | 新连接类型仅新增 Adapter，不改 UI 核心 |
| NFR-MAINT-002 | Feature Flag 控制实验室功能 |

---

## 6. 权限与系统能力

| 权限 | 用途 |
|------|------|
| 本地网络 | Bonjour、Wi‑Fi 传文件、投屏 |
| 相册 | 保存截图 |
| 相机 | 扫码（115 等 OAuth） |
| Face ID | 应用锁 |
| 后台音频 | 音乐播放 |

---

## 7. 用户故事（抽样）

1. **作为** NAS 用户，**我希望** 用 SMB 浏览并点击 MKV 播放，**以便** 不用先拷到手机。  
2. **作为** 网盘用户，**我希望** OAuth 登录后像本地一样列目录，**以便** 统一操作。  
3. **作为** 追剧用户，**我希望** 继续观看上次进度，**以便** 跨天播放。  
4. **作为** Pro 用户，**我希望** 换图标和主题，**以便** 个性化。

---

## 8. 发布里程碑

| 版本 | 内容 | 目标 |
|------|------|------|
| **0.1 技术验证** | 本地 + WebDAV + MPV 播放 | 内部 |
| **1.0 MVP** | + SMB、下载、Zip、设置、历史 | TestFlight |
| **1.5** | + Alist + 一家 OAuth + 字幕 | App Store |
| **2.0** | + Emby/Jellyfin + Extension + Pro | 增长 |
| **2.x** | IPTV、实验室、tvOS | 可选 |

---

## 9. 验收标准（MVP 示例）

- [ ] 可添加 WebDAV 并列出 ≥1000 个文件不崩溃  
- [ ] 可播放本地 MP4 与 WebDAV 上 MKV（经缓存策略）  
- [ ] SMB 连接成功并浏览（含 v1 开关）  
- [ ] 删除/重命名/上传/下载各至少 1 个用例通过  
- [ ] 播放进度重启 App 后可恢复  
- [ ] Keychain 中无明文密码 plist  

---

## 10. 风险与依赖

| 风险 | 缓解 |
|------|------|
| 网盘 API 变更 | 优先 Alist + 官方 OAuth |
| IPA 体积过大 | 先 MPV 或先 VLC 单引擎 |
| 无 Mac 无法出包 | 云 Mac / 合作方编译 |
| SMB 兼容性 | 暴露 v1/v3 开关 + 系统播放器兜底 |

---

## 11. 附录：对标功能矩阵（精简）

见 `docs/TRACEABILITY.md`（与本文同步维护）或 `evidence/E-subagent-ui-strings.md` 全量词条。

---

**文档维护**：功能变更请更新 FR ID 与 `DEVELOPMENT.md` 模块映射。