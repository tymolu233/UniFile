# UniFile research: WebDAV/FTP and SMB client libraries

**Question** ([tymolu233/UniFile#5](https://github.com/tymolu233/UniFile/issues/5)): The development doc recommends FilesProvider for WebDAV/FTP and AMSMB2 for SMB. Are these libraries still maintained, available via SPM, what is their minimum iOS version and license? If either is a poor 1.0 dependency, what do primary sources say, and what maintained alternatives exist?

**Project constraints used for the 1.0 judgement**

- UniFile targets **iOS 15+ / iPadOS 15+** (`docs/PRD.md`, `docs/DEVELOPMENT.md`).
- WebDAV is **P0** (`FR-CONN-002`); FTP is **P1** (`FR-CONN-003`); SMB/NAS is **P0** (`FR-CONN-005`), including Force SMBv1 and SMB v3.0.2 compatibility switches.
- Playback depends on a **read-only stream** with seek, not a concrete SMB type (`docs/DEVELOPMENT.md` §2.2).
- `docs/DEVELOPMENT.md` §4.3–4.4 and §20 currently name FilesProvider and AMSMB2. `docs/TRACEABILITY.md` maps FR-CONN-005 to “SMBKit”, which does not match §4.4.

**Research date:** 2026-12-20. Sources are GitHub API reads of the named repositories, the files in those repositories, CocoaPods pages, Swift Package Index, RFC 4918, and Apple developer documentation. No compile-on-device test was run (this workstation has no Xcode).

---

## Verdict

| Library | Role in DEVELOPMENT.md | Maintained? | SPM | Min iOS | License | 1.0 recommendation |
|---|---|---|---|---|---|---|
| [amosavian/FileProvider](https://github.com/amosavian/FileProvider) (product name **FilesProvider**) | WebDAV / FTP | **No.** Last commit and last release 2019-04-04. Repo is not archived, but `master` has not moved. | Yes, a 2019 `Package.swift` exists. Not listed on Swift Package Index. | Declared **iOS 8.0** | **MIT** | **Replace** |
| [amosavian/AMSMB2](https://github.com/amosavian/AMSMB2) | SMB | **Yes.** Last commit 2026-11-23; last tagged release 4.0.3 on 2025-08-13. | Yes. Current `Package.swift` is first-class. | **iOS 14** on `master`; **iOS 13** on tag 4.0.3 | **LGPL-2.1** (wrapper Swift is MIT; libsmb2 is LGPL-2.1) | **Keep**, with license, dialect, and pin caveats |

---

## 1. FilesProvider (`amosavian/FileProvider`)

### Identity

The GitHub repository is `amosavian/FileProvider`. The Swift module / CocoaPods name is **FilesProvider**, renamed in 0.18.0 to avoid Apple’s `FileProvider` framework ([README](https://github.com/amosavian/FileProvider/blob/master/README.md), [issue #53](https://github.com/amosavian/FileProvider/issues/53), still open). DEVELOPMENT.md’s “FilesProvider” refers to this package.

The README describes WebDAV, FTP, Dropbox, OneDrive, incomplete SMB2, and local files. SMB’s “main interface is not implemented yet”; the README points SMB users at AMSMB2.

### Maintenance

| Fact | Value | Source |
|---|---|---|
| Archived | No | [GitHub repo API](https://api.github.com/repos/amosavian/FileProvider) |
| Default branch | `master` at `5d31778` | [branches](https://api.github.com/repos/amosavian/FileProvider/branches) |
| Last commit on `master` | **2019-04-04**, “Updated to Swift 5.0, Removed Swift 3 support” | [commit 5d31778](https://github.com/amosavian/FileProvider/commit/5d31778376af168ac917e0b1e8d2c4ee64cb246c) |
| Last GitHub release | **0.26.0**, published **2019-04-04**, “Swift 5 support” | [releases](https://github.com/amosavian/FileProvider/releases) |
| Other branches | `swift-2`, `swift-3` only | branches API |
| Open issues | 53 (GitHub `open_issues_count`, includes any open PRs) | repo API |
| Open PRs | One stale PR from 2019-09-19 | [pulls](https://github.com/amosavian/FileProvider/pulls) |
| `.github` workflows | None (404) | contents API |
| `pushed_at` | 2023-09-20 | repo API |

`pushed_at` of 2023-09-20 is **not** a code update. The default-branch HEAD is still the 2019 commit. On that same timestamp the maintainer closed old issues [#112](https://github.com/amosavian/FileProvider/issues/112) and [#79](https://github.com/amosavian/FileProvider/issues/79). Treat 2019-04-04 as the last source change.

Recent user issues remain open with no maintainer reply, including:

- [#186](https://github.com/amosavian/FileProvider/issues/186) (2024-05-21) `SessionDelegate` class-name conflict
- [#187](https://github.com/amosavian/FileProvider/issues/187) (2024-07-10) thread-safety / `EXC_BAD_ACCESS` on global callback dictionaries
- [#189](https://github.com/amosavian/FileProvider/issues/189) (2024-08-01) `writeContents` fails; a second user reported the same on 2025-04-14
- [#191](https://github.com/amosavian/FileProvider/issues/191) (2025-09-11) FTP cancel does not stop promptly

Issue search for `iOS 15` on this repo did not return an iOS 15 compatibility ticket. The relevant iOS 15+ evidence is age: the last compiler the project documented is Xcode 9 / Swift 4–5, and nobody has landed a Swift 6 / current-SDK fix on `master`.

### SPM, minimum iOS, license

**SPM:** yes, but frozen. [`Package.swift`](https://github.com/amosavian/FileProvider/blob/master/Package.swift) is `swift-tools-version:5.0`, product `FilesProvider`, sources in `Sources`, **no `platforms:` stanza**. The README still shows the Swift 3-era snippet `.Package(url: "...FileProvider.git", majorVersion: 0)`. [Swift Package Index](https://swiftpackageindex.com/amosavian/FileProvider) returns 404. CocoaPods still lists [FilesProvider 0.26.0](https://cocoapods.org/pods/FilesProvider), last release April 2019, and marks SPM supported.

**Minimum iOS:** README Requirements say “iOS 8.0, OSX 10.10, Xcode 9.0”. [`FilesProvider.podspec`](https://github.com/amosavian/FileProvider/blob/master/FilesProvider.podspec) sets `s.ios.deployment_target = "8.0"` and `s.swift_version = "5.0"`. The Xcode project still contains `IPHONEOS_DEPLOYMENT_TARGET = 8.0`. That floor is below UniFile’s iOS 15, so the declared minimum is compatible; the risk is bitrot, not the deployment target.

**License:** MIT. [`LICENSE`](https://github.com/amosavian/FileProvider/blob/master/LICENSE) is the MIT text, copyright 2016–17. GitHub detects `MIT`. README: “Distributed under the MIT license.”

### Why this is a poor 1.0 dependency

Primary sources show an unmaintained 2019 snapshot that UniFile would have to own:

1. No commits for more than seven years, while users still file WebDAV/FTP bugs.
2. Open crash and correctness reports (thread safety, upload body, name collisions) with no upstream fix path.
3. SPM metadata is Swift 5.0-era and absent from Swift Package Index.
4. DEVELOPMENT.md maps both P0 WebDAV and P1 FTP onto this one package, so a 1.0 WebDAV adapter would inherit FTP and cloud-provider code the product does not need for MVP.

A personal fork, [DoraemonEXA/FileProvider](https://github.com/DoraemonEXA/FileProvider), pushed 2026-11-06, updates tools to Swift 6.0 and raises an iOS deployment target to 15.6. It has **0 stars**, is not the upstream, and still vendors the original FilesProvider design. It is not a 1.0 dependency.

The library does implement useful pieces UniFile would otherwise rewrite: `PROPFIND` listing in [`WebDAVFileProvider.swift`](https://github.com/amosavian/FileProvider/blob/master/Sources/WebDAVFileProvider.swift) and HTTP `Range` reads in [`HTTPFileProvider.swift`](https://github.com/amosavian/FileProvider/blob/master/Sources/HTTPFileProvider.swift) (`contents(path:offset:length:)`). Those are reasons to read the old code as a reference, not to ship the unmaintained package.

### FTP note (P1, coupled in DEVELOPMENT.md)

Apple’s [iOS 16 release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-16-release-notes) deprecate FTP for `URLSession` and related APIs. [TN3151](https://developer.apple.com/documentation/technotes/tn3151-choosing-the-right-networking-api) states Apple has no supported FTP APIs and that a third-party FTP library must implement FTP itself rather than wrap `CFFTPStream`. FilesProvider’s [`FTPHelper.swift`](https://github.com/amosavian/FileProvider/blob/master/Sources/FTPHelper.swift) uses `InputStream` rather than `CFFTPStream`, so it is a direct implementation, but it is still the 2019 unmaintained code. Replacing FilesProvider means FTP needs its own P1 decision; it should not keep FilesProvider alive for WebDAV.

---

## 2. AMSMB2 (`amosavian/AMSMB2`)

### Maintenance

| Fact | Value | Source |
|---|---|---|
| Archived | No | [GitHub repo API](https://api.github.com/repos/amosavian/AMSMB2) |
| Default branch | `master` at `8d8e19e` | [commit 8d8e19e](https://github.com/amosavian/AMSMB2/commit/8d8e19ebeaf71cca1f66b3689034b58ba333c44f) |
| Last commit | **2026-11-23**, crash/poll fixes and unused-variable cleanup | commits API |
| Last GitHub release | **4.0.3**, published **2025-08-13** (“Swift 6.2 build issue”, “Update libsmb2”) | [releases](https://github.com/amosavian/AMSMB2/releases) |
| Stars / forks | 316 / 132 | repo API |
| Open issues | 17 (`open_issues_count`) | repo API |
| CI | `.github/workflows/swift.yml` | contents API |
| Swift Package Index | Listed; 4.0.3 compatible with Swift 6.2–6.4; `master` modified 23 Nov 2026 | [SPI AMSMB2](https://swiftpackageindex.com/amosavian/AMSMB2) |

`master` is ahead of 4.0.3. Unreleased 2026-11-23 commits include closing the connection when `wait_for_reply` fails (use-after-free / `EXC_BAD_ACCESS`) and retrying `poll()` on `EINTR`. Open PRs as of this research: [#141](https://github.com/amosavian/AMSMB2/pull/141), [#138](https://github.com/amosavian/AMSMB2/pull/138), [#134](https://github.com/amosavian/AMSMB2/pull/134).

Open functional issues include Unicode recursive listing ([#133](https://github.com/amosavian/AMSMB2/issues/133)), `CHANGE_NOTIFY` crash ([#136](https://github.com/amosavian/AMSMB2/issues/136)), and anonymous login ([#106](https://github.com/amosavian/AMSMB2/issues/106)). Those are maintenance signals, not abandonment.

Issue search for iOS 15+ found historical tickets, not a current “does not build on iOS 15” report. Closed [#78](https://github.com/amosavian/AMSMB2/issues/78) was an iOS 15 `STATUS_LOGON_FAILURE` from 2021; another user said iOS 15.2.1 connected. Closed [#128](https://github.com/amosavian/AMSMB2/issues/128) was an Xcode 26 / AMSMB2 4.0.2 sendability warning, closed when 4.0.3 shipped. Closed [#110](https://github.com/amosavian/AMSMB2/pull/110) updated libsmb2 for newer OS versions.

### SPM, minimum iOS, license

**SPM:** yes. Current [`Package.swift`](https://github.com/amosavian/AMSMB2/blob/master/Package.swift) is `swift-tools-version:6.0`, product `AMSMB2` with `type: .dynamic`, and vendored `libsmb2`. README installation is SPM. Caveat: the README snippet still says `.upToNextMinor(from: "3.0.0")`, which would **not** resolve 4.x. UniFile should pin 4.0.3 or a specific `master` revision, not copy that snippet.

CocoaPods is **stale**: [cocoapods.org/pods/AMSMB2](https://cocoapods.org/pods/AMSMB2) still shows **2.7.1**. DEVELOPMENT.md already says SPM; do not use the CocoaPods trunk version.

**Minimum iOS:** `master` `Package.swift` declares `.iOS(.v14)`. Tag [4.0.3 `Package.swift`](https://github.com/amosavian/AMSMB2/blob/4.0.3/Package.swift) declares `.iOS(.v13)` and `swift-tools-version:5.9`. Both floors are below UniFile’s iOS 15.

**License:** LGPL-2.1. GitHub detects `LGPL-2.1`. [`LICENSE`](https://github.com/amosavian/AMSMB2/blob/master/LICENSE) is the LGPL 2.1 text. README:

> While source code shipped with project is MIT licensed, but it has static link to `libsmb2` which is `LGPL v2.1`, consequently the whole project becomes `LGPL v2.1`.
>
> You **must** link this library dynamically to your app if you intend to distribute your app on App Store.

The current package already declares the AMSMB2 product as a dynamic library, which matches that instruction. App Store distribution still needs LGPL notices and a replace/relink path. libsmb2 itself states the client library is LGPL 2.1 or later ([sahlberg/libsmb2 `COPYING`](https://github.com/sahlberg/libsmb2/blob/master/COPYING)). AMSMB2 vendors libsmb2 as submodule `aedafb2`.

### Protocol coverage vs DEVELOPMENT.md / PRD

README: “wraps libsmb2 and allows to connect a SMB2/3 share”.

Maintainer on [issue #5](https://github.com/amosavian/AMSMB2/issues/5) (2018, still the project’s own statement):

> the underlying library (libsmb2) supports no protocol other than SMB2 protocol and its dialects and there is no intention to add SMB1/CIFS support. But you can use libdsm to add SMB1/CIFS support.

[`Context.swift`](https://github.com/amosavian/AMSMB2/blob/master/AMSMB2/Context.swift) exposes negotiated dialects `SMB2_VERSION_0202` through `SMB2_VERSION_0311`, including `v3_02`. `version` is a **getter** (`smb2_get_dialect`). Code search found no `smb2_set_version` in the AMSMB2 Swift sources. `SMB2Manager.connectShare` takes `encrypted: Bool` for SMB3 sealing.

Consequences for UniFile docs:

- DEVELOPMENT.md’s “`forceSMBv1` … 映射 `AMSMB2` 参数” is **not supported** by AMSMB2. Force SMBv1 needs a separate SMB1 stack or a PRD cut.
- “SMB v3.0.2 兼容” is a dialect the library can negotiate/report; a public setter that forces 3.0.2 was not found on `master`. Treat that mapping as unverified until a spike reads the 4.x API.
- TRACEABILITY.md’s “SMBKit” does not match DEVELOPMENT.md’s AMSMB2 choice. [alexiscn/SMBKit](https://github.com/alexiscn/SMBKit) is a 2022 AMSMB2 copy, last push 2022-04-29, not a maintained alternative.

Playback: [`FileHandle.swift`](https://github.com/amosavian/AMSMB2/blob/master/AMSMB2/FileHandle.swift) has `seek`, `read(length:)`, and `read(toAbsoluteOffset:length:)`, which can back `VolumeProtocol`’s read-only stream.

### Why AMSMB2 can stay the 1.0 SMB dependency

It is the maintained SPM SMB2/3 client that already matches UniFile’s iOS 15 floor, has random-access reads, and is still receiving crash fixes. The costs are LGPL dynamic linking, no SMB1, unreleased `master` fixes after 4.0.3, and a handful of open NAS bugs. Those are integration constraints, not a reason to drop the library.

---

## 3. Alternatives checked against primary sources

### WebDAV (replace FilesProvider)

RFC 4918 defines WebDAV as HTTP extensions; `PROPFIND` with `Depth` is mandatory for DAV resources ([RFC 4918 §9.1](https://www.rfc-editor.org/rfc/rfc4918.html)). Apple TN3151 names `URLSession` as the HTTP API. A first-party WebDAV adapter (PROPFIND/GET/PUT/MKCOL/MOVE/COPY/DELETE, Range reads, Keychain credentials, optional self-signed trust) is the maintained substrate. That is a recommendation from the protocol and Apple docs, not from a third-party README.

Third-party Swift WebDAV packages exist, but none is a stronger 1.0 bet than owning a thin adapter:

| Package | Last push | SPM / min iOS | License | Why not 1.0 default |
|---|---|---|---|---|
| [fanjiashu/WebDAVKitSwift](https://github.com/fanjiashu/WebDAVKitSwift) | 2025-12-17 | `Package.swift` iOS 15; README still says iOS 13 | Apache-2.0 | 15 stars, **no GitHub releases**, README/module-name mismatch (`WebDAVKitSwift` vs product `WebDavKit`) |
| [DennisDreissen/WebDAVKit](https://github.com/DennisDreissen/WebDAVKit) | 2026-11-16 | iOS 15, Swift 6 | MIT | 1 star, created 2026-05-21 |
| [mldwg/WebDAVKit](https://github.com/mldwg/WebDAVKit) | 2026-01-28 | **iOS 16** | MIT | Above UniFile’s iOS 15 floor |
| [skjiisa/WebDAV-Swift](https://github.com/skjiisa/WebDAV-Swift) | 2022-03-02 | SPM claimed | BSD-2-Clause | Stale; README says tested on Nextcloud only |
| [nextcloud/NextcloudKit](https://github.com/nextcloud/NextcloudKit) | 2026-12-18 | Nextcloud client kit | **GPL-3.0** | Nextcloud-specific; GPL is a poor fit for a proprietary 1.0 app |

If a spike later shows a third-party WebDAV kit is solid, re-evaluate then. For 1.0, replace FilesProvider with an in-tree WebDAV adapter on `URLSession`.

### FTP (P1, after FilesProvider is dropped)

[fenixkim/SwiftFTPClient](https://github.com/fenixkim/SwiftFTPClient) is MIT, iOS 13+, last push 2024-09-15, 15 stars. That is a candidate to inspect for P1, not a researched 1.0 pick. Apple’s TN3151 still prefers leaving FTP.

### SMB (only if AMSMB2 is rejected)

| Package | Last activity | SPM / min iOS | License | Fit for UniFile iOS 15 |
|---|---|---|---|---|
| [kishikawakatsumi/SMBClient](https://github.com/kishikawakatsumi/SMBClient) | commits 2026-04-26; last release **0.3.1** on 2024-12-31 | iOS 13, tools 5.9 | **MIT** | Best license alternative. README: SMB 2.0 only; maintainer on [#205](https://github.com/kishikawakatsumi/SMBClient/issues/205) said no SMB3 encryption. Open issues on large downloads ([#198](https://github.com/kishikawakatsumi/SMBClient/issues/198)) and Swift 6 Sendable ([#199](https://github.com/kishikawakatsumi/SMBClient/issues/199)). `FileReader.read(offset:length:)` exists. Weaker SMB3 story than AMSMB2. |
| [RuiNelson/SwiftSMB](https://github.com/RuiNelson/SwiftSMB) | release **v5.4.0** on 2026-12-16 | **iOS 16**, Swift tools 6.4 | Apache-2.0 wrapper; bundled libsmb2 remains **LGPL-2.1**; dynamic `libsmb2` product | Active, but **iOS 16 floor fails UniFile iOS 15**, and LGPL does not go away. |
| AMSMB2 | see §2 | iOS 14 / 13 | LGPL-2.1 | Keep |
| libsmb2 directly | [sahlberg/libsmb2](https://github.com/sahlberg/libsmb2) pushed 2026-12-17 | C library | LGPL-2.1 | Same license, more glue than AMSMB2 |
| [videolabs/libdsm](https://github.com/videolabs/libdsm) | last commit 2024-01-04 | C SMB1 | other / LGPL-family | Only relevant if PRD keeps Force SMBv1 |

SMBClient is the fallback if legal review rejects LGPL. It is not a drop-in upgrade: SMB3 encryption is explicitly unsupported, and large-file download bugs are open.

---

## 4. Recommendations

### FilesProvider — **Replace**

Do not take FilesProvider into UniFile 1.0. Upstream `master` has been frozen since 2019-04-04, SPM metadata is stale, and current WebDAV/FTP issues have no maintainer response. Implement the P0 WebDAV adapter on `URLSession` against RFC 4918, including Range reads for playback. Handle P1 FTP separately; do not keep FilesProvider just for FTP.

### AMSMB2 — **Keep**

Keep AMSMB2 as the 1.0 SMB client, consumed through SPM (not CocoaPods 2.7.1). Pin 4.0.3 or a reviewed `master` SHA that includes the 2026-11-23 crash fixes. Link dynamically and ship LGPL notices. Document that AMSMB2 is SMB2/3 only: Force SMBv1 cannot be an AMSMB2 flag. Re-read the 4.x API before documenting an SMBv3.0.2 compatibility switch. If LGPL is later rejected, evaluate MIT `kishikawakatsumi/SMBClient` with a SMB3/large-file spike; do not switch to SwiftSMB while the product floor is iOS 15.

### Doc follow-ups (not done in this research)

- DEVELOPMENT.md §4.3, §4.4, §20
- TRACEABILITY.md FR-CONN-005 (“SMBKit” vs AMSMB2)
- PRD Force SMBv1 vs AMSMB2/libsmb2 SMB2-only

---

## Sources

- UniFile issue: https://github.com/tymolu233/UniFile/issues/5
- FilesProvider repo: https://github.com/amosavian/FileProvider
- FilesProvider Package.swift, README, LICENSE, podspec, releases, issues #53, #186, #187, #189, #191
- AMSMB2 repo: https://github.com/amosavian/AMSMB2
- AMSMB2 Package.swift (`master` and tag 4.0.3), README, LICENSE, Context.swift, FileHandle.swift, issues #5, #78, #106, #128, #133, #136
- libsmb2: https://github.com/sahlberg/libsmb2 and COPYING
- Swift Package Index AMSMB2: https://swiftpackageindex.com/amosavian/AMSMB2
- CocoaPods FilesProvider 0.26.0 and AMSMB2 2.7.1
- RFC 4918: https://www.rfc-editor.org/rfc/rfc4918.html
- Apple iOS 16 release notes (FTP deprecation)
- Apple TN3151: https://developer.apple.com/documentation/technotes/tn3151-choosing-the-right-networking-api
- Alternatives: WebDAVKitSwift, DennisDreissen/WebDAVKit, mldwg/WebDAVKit, WebDAV-Swift, NextcloudKit, SMBClient, SwiftSMB, SwiftFTPClient, DoraemonEXA/FileProvider, alexiscn/SMBKit, libdsm
