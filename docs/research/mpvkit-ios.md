# MPVKit on current iOS: SPM integration, floor, license, size, streams

Research for [UniFile issue #4](https://github.com/tymolu233/UniFile/issues/4). Snapshot date: 2026-12-20. Latest MPVKit release at that time: **1.1.1** (published 2026-12-14), bundling **mpv v0.42.0**, **FFmpeg n9.1**, libplacebo v7.387.0, MoltenVK v1.4.2.

Primary sources: MPVKit README, `Package.swift`, GitHub releases, and license files. Demo sources, build scripts, and the bundled mpv/FFmpeg license texts are cited only where the four primary files point at them or leave a gap (custom streams, static linking, TLS). MobileVLCKit is covered briefly because [issue #8](https://github.com/tymolu233/UniFile/issues/8) depends on the fallback choice.

UniFile’s own baseline is iOS 15+ (`docs/PRD.md`, `docs/DEVELOPMENT.md`).

---

## Direct answers

| Question | Answer |
|---|---|
| How to integrate via SPM today | Add `https://github.com/mpvkit/MPVKit.git`, pin **1.1.1**, link product **`MPVKit`** (LGPL) or **`MPVKit-GPL`**. App code talks to **libmpv C API** (`import Libmpv`); MPVKit ships no Swift player wrapper. |
| Minimum iOS | **iOS 15.0**. `Package.swift` declares `.iOS(.v15)`. Raised in release 1.0.0. |
| Can UniFile target iOS 15? | **Yes.** |
| License | Default product **LGPL v3.0**. **`MPVKit-GPL` / `enable-gpl` → GPL v3.0**. Samba needs the GPL product. |
| Binary size order of magnitude | SPM downloads **~350 MB** of multi-platform xcframework zips for LGPL iOS (~**450 MB** with GPL + Libsmbclient). Linked App Store slice is smaller (device-only, static, dead-stripped) but still **tens of MB**. UniFile’s 80–120 MB IPA budget with MPV+VLC is in the right band, not a measured IPA. |
| Custom streams / remote playback | README does **not** document custom streams. Official demo plays **HTTPS URLs** with `loadfile`. Custom byte streams are **libmpv `stream_cb`**, marked **not stable**. SMB is GPL-only. Default TLS is GnuTLS. |

---

## 1. Current SPM integration

### 1.1 Package URL and products

README installation is only:

```
https://github.com/mpvkit/MPVKit.git
```

and a version table:

| Version | License | Note |
|---|---|---|
| MPVKit | LGPL | FFmpeg / mpv details |
| MPVKit-GPL | GPL | Support samba protocol, same as old MPVKit version |

Sources:

- https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/README.md
- https://github.com/mpvkit/MPVKit/releases/tag/1.1.1

`Package.swift` at tag 1.1.1 (identical to `main` on 2026-12-20):

- `swift-tools-version:5.9`
- platforms: `.macOS(.v12), .iOS(.v15), .tvOS(.v15), .visionOS(.v1)`
- products: `MPVKit` → target `_MPVKit`; `MPVKit-GPL` → target `_MPVKit-GPL`
- both products depend on binary xcframeworks hosted as GitHub release zips with checksums
- `_MPVKit` depends on `Libmpv`, `_FFmpeg`, `Libuchardet`, `Libbluray`; `Libluajit` is **macOS-only**
- `_FFmpeg-GPL` additionally depends on `Libsmbclient`
- linker settings include AVFoundation, CoreAudio, AudioToolbox, CoreVideo, CoreMedia, Metal, VideoToolbox, plus system libs (`bz2`, `iconv`, `expat`, `resolv`, `xml2`, `z`, `c++`)

Source: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Package.swift

Release 1.1.1 binary URLs are pinned in that manifest, for example:

- https://github.com/mpvkit/MPVKit/releases/download/1.1.1/Libmpv.xcframework.zip
- https://github.com/mpvkit/MPVKit/releases/download/1.1.1/Libavcodec.xcframework.zip

An iOS app therefore does **not** compile mpv/FFmpeg. Xcode/SPM downloads the prebuilt xcframeworks listed in `Package.swift`.

### 1.2 What the official iOS demo actually does

The 1.1.1 iOS demo (`Demo/Demo-iOS`) links product **`MPVKit-GPL`**, not the LGPL product.

Source: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Demo/Demo-iOS/Demo-iOS.xcodeproj/project.pbxproj

The demo’s project deployment target is **iOS 16.4**. That is the demo app, not the package floor.

Playback path in the demo:

1. `import Libmpv`
2. `mpv_create()` / set options / `mpv_initialize()`
3. `loadfile` with `url.absoluteString`
4. Metal path: `vo=gpu-next`, `gpu-api=vulkan`, `gpu-context=moltenvk`, `hwdec=videotoolbox`
5. OpenGL path still exists, with a comment that OpenGL cannot play 10-bit video correctly on iOS/tvOS

Sources:

- https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Demo/Demo-iOS/Demo-iOS/Player/Metal/MPVMetalViewController.swift
- https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Demo/Demo-iOS/Demo-iOS/Player/OpenGL/MPVViewController.swift
- https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Demo/Demo-iOS/Demo-iOS/ContentView.swift

The demo ContentView loads remote HTTPS files, including MKV, HDR, and Dolby Vision samples. There is **no** `mpv_stream_cb_*` usage in the demo.

MPVKit’s own Swift targets are stubs (`Sources/_MPVKit/dummy.c` is empty). Integration is “SPM binary package + libmpv C API + your own render view”.

Source: https://github.com/mpvkit/MPVKit/tree/1.1.1/Sources/_MPVKit

### 1.3 Practical Xcode steps (from the sources above)

1. File → Add Package Dependencies → `https://github.com/mpvkit/MPVKit.git`
2. Use version **1.1.1** (or exact revision `a92e560`), not a floating `main`
3. Add library **`MPVKit`** unless SMB-in-mpv is required; then **`MPVKit-GPL`**
4. In player code: `import Libmpv` (the xcframework module), not a high-level Swift API
5. Keep the app deployment target ≥ iOS 15.0
6. Expect a first resolve to download many xcframework zips (see §4)

README also warns:

> MPVKit is only suitable for learning `libmpv` and will not be maintained too frequently.

and points production users at AetherEngine. That is a maintenance caveat, not a technical block.

Metal support is described as a patch ([mpv PR #7857](https://github.com/mpv-player/mpv/pull/7857)) that “does not officially support it yet.”

Source: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/README.md

---

## 2. Minimum iOS version

**Package floor: iOS 15.0.**

Evidence:

- `Package.swift` 1.1.1: `platforms: [.macOS(.v12), .iOS(.v15), .tvOS(.v15), .visionOS(.v1)]`  
  https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Package.swift
- Release 1.0.0 notes: “raise minimum OS versions to iOS 15.0 / macOS 12.0 / tvOS 15.0”  
  https://github.com/mpvkit/MPVKit/releases/tag/1.0.0
- PR #80: raised to match MoltenVK’s Xcode project  
  https://github.com/mpvkit/MPVKit/pull/80
- Build scripts set `PlatformType.ios` / `isimulator` `minVersion` to `"15.0"`  
  https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Sources/BuildScripts/XCFrameworkBuild/base.swift

Older 0.41.0 raised the floor only to iOS 14. Current 1.1.1 is iOS 15.

**UniFile can target iOS 15 with MPVKit 1.1.1.** The demo’s 16.4 setting does not raise the package minimum.

xcframework `Info.plist` `MinimumOSVersion` is **`100.0`**. The build script comment says this is an App Store workaround for static frameworks after Xcode 15.4 (ITMS-90208), not the real OS floor.

Inspected slice: https://github.com/mpvkit/MPVKit/releases/download/1.1.1/Libavdevice.xcframework.zip (`ios-arm64/Libavdevice.framework/Info.plist`).

---

## 3. License

### 3.1 MPVKit’s own statements

README License section:

- MPVKit **source** is **LGPL v3.0**
- Bundles (`frameworks`, `xcframeworks`) with libmpv + FFmpeg are also **LGPL v3.0**
- If built with `enable-gpl`, or if prebuilt binaries with **`-GPL` postfix** are used, bundles become **GPL v3.0**

Source: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/README.md

Repo `LICENSE` is the GNU LGPL v3 text:

- https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/LICENSE
- https://github.com/mpvkit/MPVKit/blob/main/LICENSE

There is no separate `LICENSE-GPL` file in the repo root (404 on `main`). GPL is declared in the README, not as a second license file.

### 3.2 Upstream licenses MPVKit points at

README table links:

- FFmpeg: https://github.com/FFmpeg/FFmpeg/blob/master/LICENSE.md  
  For the bundled n9.1 text: https://raw.githubusercontent.com/FFmpeg/FFmpeg/n9.1/LICENSE.md
- mpv: https://github.com/mpv-player/mpv/blob/master/Copyright  
  For the bundled v0.42.0 text: https://raw.githubusercontent.com/mpv-player/mpv/v0.42.0/Copyright

Relevant upstream facts:

- Default FFmpeg is LGPL v2.1+; `--enable-gpl` makes FFmpeg GPL v2+; `--enable-version3` upgrades to (L)GPL v3.
- FFmpeg `LICENSE.md`: **smbclient is GPL v3**, so combining it requires `--enable-gpl` and `--enable-version3`.
- mpv can be built LGPL (`-Dgpl=false`) for libmpv; linked libraries can still change the final license.

MPVKit 1.1.1 FFmpeg configure always passes `--enable-version3`. GPL builds also pass `--enable-gpl` and `--enable-libsmbclient`.

Source: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Sources/BuildScripts/XCFrameworkBuild/main.swift

Default (non-GPL) FFmpeg also links **gmp / GnuTLS**. gmp is LGPL v3, which is why FFmpeg is built with `--enable-version3`. That matches MPVKit’s “bundles are LGPL v3.0” claim.

### 3.3 Linking model and App Store implication

FFmpeg is configured `--enable-static --disable-shared`. Inspected `Libavdevice` `ios-arm64` binary is a **static archive** (`!<arch>`) inside a fat Mach-O wrapper.

LGPL v3 §4 Combined Works: if the library is not used through a “suitable shared library mechanism”, the distributor must provide Minimal Corresponding Source and Application Code sufficient to relink a modified library.

Source: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/LICENSE

iOS App Store distribution of these static xcframeworks therefore carries LGPL relink/source obligations for the default product, and **GPL v3 obligations** if `MPVKit-GPL` is used. GPL v3 and App Store terms are a known conflict; this note records the license facts, not legal advice.

`Package.swift` still pulls **Libssl / Libcrypto** (OpenSSL 3.3.5). OpenSSL 3 is Apache-2.0: https://www.openssl.org/source/license.html. FFmpeg `LICENSE.md` treats Apache-2.0 as incompatible with LGPL v2.1 / GPL v2 unless version 3 is enabled. MPVKit already enables version 3.

---

## 4. Binary size, order of magnitude

GitHub release asset sizes are **compressed multi-platform xcframework zips** (iOS device + simulator, tvOS, macOS, visionOS, Mac Catalyst). They are **not** the App Store IPA delta.

### 4.1 MPVKit 1.1.1 own zips (LGPL)

From https://github.com/mpvkit/MPVKit/releases/tag/1.1.1 and the GitHub releases API:

| Asset | Bytes | ~MiB |
|---|---:|---:|
| Libavcodec.xcframework.zip | 60,853,544 | 58.0 |
| Libmpv.xcframework.zip | 20,376,913 | 19.4 |
| Libavformat.xcframework.zip | 14,294,909 | 13.6 |
| Libavutil.xcframework.zip | 8,335,245 | 7.9 |
| Libswscale.xcframework.zip | 7,859,030 | 7.5 |
| Libavfilter.xcframework.zip | 6,231,312 | 5.9 |
| Libswresample.xcframework.zip | 857,576 | 0.8 |
| Libavdevice.xcframework.zip | 112,272 | 0.1 |
| **LGPL mpv+FFmpeg zips** | **118,920,801** | **113.4** |

GPL counterparts are essentially the same size (~113.6 MiB). Combined archives on the same release: `FFmpeg-all.zip` 90.6 MB, `libmpv-all.zip` 19.1 MB.

### 4.2 Extra binary targets SPM also downloads

`Package.swift` pulls these additional zips (sizes from each dependency GitHub release):

| Library | Release | Zip bytes |
|---|---|---:|
| Libcrypto | openssl-build 3.3.5 | 40,086,699 |
| Libssl | openssl-build 3.3.5 | 11,094,420 |
| gnutls | gnutls-build 3.8.11 | 19,332,880 |
| Libshaderc_combined | libshaderc-build 2025.5.0 | 60,556,126 |
| MoltenVK | moltenvk-build 1.4.2 | 27,062,830 |
| Libdovi | libdovi-build 3.3.2 | 11,443,744 |
| Libharfbuzz | libass-build 0.17.5 | 11,161,356 |
| Libplacebo | libplacebo-build 7.387.0 | 10,562,526 |
| Libfreetype | libass-build 0.17.5 | 7,551,740 |
| Libdav1d | libdav1d-build 1.5.3 | 5,322,442 |
| hogweed / nettle / gmp | gnutls-build 3.8.11 | 5.2 / 5.0 / 4.7 MiB |
| Libuavs3d, lcms2, Libbluray, Libass, Libuchardet, Libfribidi, Libunibreak | various | smaller |
| Libsmbclient (GPL only) | libsmbclient-build 4.15.13-2512 | 99,404,518 |
| Libluajit | macOS only | not needed for iOS |

**LGPL iOS SPM download total (no Libluajit, no Libsmbclient): 352,845,691 bytes ≈ 337 MiB / 353 MB.**

**GPL iOS SPM download total (adds Libsmbclient): 452,429,270 bytes ≈ 431 MiB / 452 MB.**

Largest single zips: Libavcodec ~58 MiB, Libshaderc_combined ~58 MiB, OpenSSL pair ~49 MiB, MoltenVK ~26 MiB, Libmpv ~19 MiB, Libsmbclient ~95 MiB.

### 4.3 What that means for an IPA

These zips contain many platform slices. The shipped iOS app links only the **ios-arm64 static** slice, then App Store thinning/stripping applies. Order of magnitude for the **linked** player stack is **tens of megabytes**, not the 350 MB download.

This research did **not** produce a thinned IPA measurement. UniFile NFR-SIZE-001 (“含 MPV+VLC 预期 80–120MB IPA”) remains a planning figure. Adding MobileVLCKit on top of MPVKit is the combination that budget already assumes.

Download URLs for the extra libraries are in `Package.swift`, e.g.:

- https://github.com/mpvkit/openssl-build/releases/download/3.3.5/Libcrypto.xcframework.zip
- https://github.com/mpvkit/moltenvk-build/releases/download/1.4.2/MoltenVK.xcframework.zip
- https://github.com/mpvkit/libsmbclient-build/releases/download/4.15.13-2512/Libsmbclient.xcframework.zip

---

## 5. Custom streams and remote playback

### 5.1 What MPVKit itself documents

README, `Package.swift`, releases, and LICENSE **do not** document custom streams, `stream_cb`, WebDAV, SMB URL formats, cookies, or TLS CA files.

The only official remote-playback example is the demo’s HTTPS `loadfile`.

`docs/` in the MPVKit repo contains only `Package.template.swift`:  
https://github.com/mpvkit/MPVKit/tree/1.1.1/docs

UniFile `docs/DEVELOPMENT.md` says “MPV `custom stream`（MPVKit 文档）”. That pointer does not match the current MPVKit tree. The actual API is **libmpv**, which MPVKit redistributes.

### 5.2 Built-in remote URL playback

Demo Metal/OpenGL controllers call `loadfile` with `url.absoluteString`. ContentView uses `https://` URLs.

FFmpeg is built `--enable-network` and `--enable-protocols`. mpv 0.42’s libcurl backend is **disabled**; networking stays on FFmpeg lavf. Comment in the mpv build: “keep the FFmpeg lavf networking path for deterministic cross-builds.”

Source: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Sources/BuildScripts/XCFrameworkBuild/main.swift

mpv manual (v0.42.0 / current stable) for HTTP:

- `--http-header-fields` for custom headers
- `--cookies` default **no**
- `--tls-verify` default yes
- `--network-timeout` default 60s

Sources:

- https://mpv.io/manual/stable/#options-http-header-fields
- https://raw.githubusercontent.com/mpv-player/mpv/v0.42.0/DOCS/man/mpv.rst

So tokenized HTTPS (Alist/direct HTTP) can be played as a URL if mpv/FFmpeg can open it. Auth headers/cookies are **mpv options**, not an MPVKit helper.

### 5.3 Custom streams (`stream_cb`)

libmpv header shipped with the same mpv version MPVKit 1.1.1 uses:

https://raw.githubusercontent.com/mpv-player/mpv/v0.42.0/include/mpv/stream_cb.h

Facts from that header:

- “Warning: this API is not stable yet.”
- Register with `mpv_stream_cb_add_ro()`, then `loadfile myprotocol://…`
- Required callbacks: `read_fn`, `close_fn`. `seek_fn` / `size_fn` optional; missing seek means unseekable.
- After open, mpv **seeks to 0** to test seekability. Return `MPV_ERROR_UNSUPPORTED` if not seekable.
- Callbacks **must not** call libmpv APIs on the same handle (deadlock).
- `read_fn` must block until data is available; short reads allowed; 0 = EOF; -1 = error.
- Optional `cancel_fn` since client API 1.106, called from another thread, must not block.
- Protocol stays registered until the mpv core is destroyed.

Implications for UniFile `VolumeProtocol.openReadStream`:

- A sequential `AsyncThrowingStream<Data, Error>` is **not** enough for typical MKV/MP4 playback. mpv needs **seek + size** (or it treats the stream as unseekable).
- `VolumeCapabilities.randomAccess` in `docs/DEVELOPMENT.md` matches this requirement.
- Bridging Swift async reads into blocking C callbacks needs a dedicated queue and cancellation; calling back into mpv from the callback is forbidden.
- Prefer a local cache file or an HTTP URL mpv can open itself when the adapter can produce a seekable URL. Use `stream_cb` when the source is not a URL mpv understands (custom protocol, authenticated adapter stream).

### 5.4 SMB / Samba

README: **MPVKit-GPL** “Support samba protocol”.

`Package.swift`: only `_FFmpeg-GPL` depends on `Libsmbclient`.

mpv manual: `smb://PATH` “Requires FFmpeg support.”  
https://raw.githubusercontent.com/mpv-player/mpv/v0.42.0/DOCS/man/mpv.rst

Closed MPVKit issue #21: anonymous/guest `smb://` against Windows shares failed; maintainer said libsmbclient is incompatible with anonymous Windows share access and suggested a guest account in the URL. Credentialed `smb://username:password@server/share/file` was reported working by the reporter.

https://github.com/mpvkit/MPVKit/issues/21

UniFile already plans AMSMB2 for SMB browsing. Feeding mpv `smb://` URLs would require the **GPL** product and putting credentials in the URL. Caching to a local file, or a custom `stream_cb` over AMSMB2, avoids libsmbclient. That is a product choice, not something MPVKit documents.

Default **LGPL `MPVKit` cannot open `smb://` via libsmbclient.**

### 5.5 TLS / HTTPS caveats

Current 1.1.1 FFmpeg dependency list for TLS is **GnuTLS** (plus gmp/nettle), not Secure Transport.

`Package.swift` still links OpenSSL binaries; FFmpeg’s declared dependency list in the build script is GnuTLS.

Open MPVKit PR #88 (not merged as of this snapshot) claims GnuTLS system-trust on iOS/tvOS is incomplete and proposes an opt-in LGPL-2.1 + Secure Transport build. Treat that as an **open proposal**, not a verified 1.1.1 fact: https://github.com/mpvkit/MPVKit/pull/88

Practical remote-HTTPS caveats that **are** sourced:

- Demo plays public HTTPS URLs.
- mpv TLS verify defaults to yes.
- Custom CA / client certs use mpv `tls-ca-file` / `tls-cert-file`.
- Self-signed NAS HTTPS is a likely failure mode unless verification is overridden or a CA file is supplied.

### 5.6 Other playback caveats from first-party MPVKit sources

- Metal is a patch, not official mpv support (README).
- Demo Metal controller: disable Metal API Validation or HDR playback can crash; cites MoltenVK issue 2226.
- Demo background/foreground workaround: set `vid=no` on background to avoid a black screen on return.
- OpenGL path: 10-bit video broken on iOS/tvOS (demo comment, mpv issue 7846).
- Simulator OpenGL path disables videotoolbox (`hwdec=no`).
- README maintenance warning: learning-oriented, infrequent maintenance.

---

## 6. MobileVLCKit as fallback (issue #8)

Issue #8 asks whether 1.0 should include VLC. UniFile docs currently list **MobileVLCKit** as the P1 fallback and note LGPL.

### 6.1 Is MobileVLCKit still the usual iOS artifact?

**Yes, for the stable iOS CocoaPods line.** VideoLAN still publishes **MobileVLCKit** as the iOS pod.

Latest stable pod at research time: **MobileVLCKit 3.7.5** (CocoaPods trunk, released 2026-10-31).

- Spec: https://trunk.cocoapods.org/api/v1/pods/MobileVLCKit/specs/3.7.5
- License field: **LGPL v2.1**, file `COPYING.txt`
- Platform: iOS **9.0**
- Binary: `https://download.videolan.org/pub/cocoapods/prod/MobileVLCKit-3.7.5-a213fd11-6de05adc.tar.xz`  
  Content-Length **232,853,416** bytes (~222 MiB compressed)

VideoLAN wiki still describes MobileVLCKit as the iOS-specific VLCKit subset, including network streaming:

https://wiki.videolan.org/VLCKit/

The GitHub mirror README is stale (still shows CocoaPods `~>3.3.0` and iOS 8.4):  
https://raw.githubusercontent.com/videolan/vlckit/master/README.md

### 6.2 VLCKit 4 / SPM is a different product line

Current VLCKit `master` `Package.swift` is **not** named MobileVLCKit. It ships a unified **VLCKit** binary:

- platforms include `.iOS(.v15)`
- url: `https://download.videolan.org/cocoapods/prod/VLCKit-4.0-20261217-1231.zip`
- Content-Length **874,168,329** bytes (~834 MiB)

Source: https://raw.githubusercontent.com/videolan/vlckit/master/Package.swift

VLCKit `NEWS` for 4.0.0: unified framework for Apple platforms, libvlc 4, **removed support to compile VLCKit as a static framework**.

Source: https://raw.githubusercontent.com/videolan/vlckit/master/NEWS

CocoaPods still lists old 4.0.0a1/a2 alphas from 2022–2023; 3.7.5 is the current stable MobileVLCKit.

### 6.3 License

- VLCKit / MobileVLCKit: **LGPL v2.1 or later**
- COPYING: https://raw.githubusercontent.com/videolan/vlckit/master/COPYING
- README: https://raw.githubusercontent.com/videolan/vlckit/master/README.md
- GitHub license metadata: LGPL-2.1 — https://github.com/videolan/vlckit

README FAQ: LGPL allows proprietary apps **if the license is followed** (publish changes, disclose embedding, grant users access to VLCKit code and additions). UniFile `docs/DEVELOPMENT.md` already records dynamic linking and source-offer duties.

VLCKit 4 NEWS says static framework builds were removed, which is the LGPL-friendlier dynamic model. MobileVLCKit 3.7.5 remains LGPL v2.1.

### 6.4 Relevance to ticket 8

- MobileVLCKit **is still the usual named iOS fallback** on CocoaPods (3.7.x, LGPL v2.1).
- Current SPM on VLCKit master is **VLCKit 4.0**, iOS 15, very large zip, not the MobileVLCKit name UniFile docs use.
- Adding either VLC artifact on top of MPVKit adds another **LGPL** engine and another **hundreds of MB** of download / tens of MB linked. That matches issue #8’s recommendation to keep VLC out of 1.0 unless a measured format gap remains after AVPlayer + MPV.

---

## 7. Implications for UniFile (facts, not a decision)

1. **iOS 15 is supported** by MPVKit 1.1.1.
2. Prefer product **`MPVKit` (LGPL v3)** unless the app must open `smb://` inside mpv.
3. SPM integration is real and current; the app still has to own libmpv setup, Metal/MoltenVK rendering, and lifecycle.
4. Custom streams are a **libmpv** feature, unstable, and need seek/size. MPVKit does not wrap them.
5. Remote HTTPS is the path the official demo actually tests. SMB-in-mpv is GPL and historically picky about anonymous shares.
6. Size: plan for a **large SPM download (~350 MB LGPL)** and a **tens-of-MB** linked cost; measure a real IPA on macOS before locking NFR-SIZE-001.
7. Static LGPL linking needs a compliance plan (source offer / relink). Adding MobileVLCKit adds a second LGPL engine.
8. README’s “learning only” warning is a maintenance risk for a shipping player.

---

## Source index

### MPVKit (required primary set)

- README 1.1.1: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/README.md
- README main: https://raw.githubusercontent.com/mpvkit/MPVKit/main/README.md
- Package.swift 1.1.1: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Package.swift
- Package.swift main: https://raw.githubusercontent.com/mpvkit/MPVKit/main/Package.swift
- LICENSE: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/LICENSE
- Releases: https://github.com/mpvkit/MPVKit/releases
- Release 1.1.1: https://github.com/mpvkit/MPVKit/releases/tag/1.1.1
- Release 1.0.0: https://github.com/mpvkit/MPVKit/releases/tag/1.0.0
- Latest release API: https://api.github.com/repos/mpvkit/MPVKit/releases/latest

### MPVKit supporting first-party files

- iOS demo project: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Demo/Demo-iOS/Demo-iOS.xcodeproj/project.pbxproj
- Metal player: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Demo/Demo-iOS/Demo-iOS/Player/Metal/MPVMetalViewController.swift
- OpenGL player: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Demo/Demo-iOS/Demo-iOS/Player/OpenGL/MPVViewController.swift
- Demo ContentView: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Demo/Demo-iOS/Demo-iOS/ContentView.swift
- Build scripts: https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Sources/BuildScripts/XCFrameworkBuild/main.swift
- Build base (min version, static framework plist): https://raw.githubusercontent.com/mpvkit/MPVKit/1.1.1/Sources/BuildScripts/XCFrameworkBuild/base.swift
- PR #80: https://github.com/mpvkit/MPVKit/pull/80
- Issue #21: https://github.com/mpvkit/MPVKit/issues/21
- Open PR #88: https://github.com/mpvkit/MPVKit/pull/88

### Bundled upstream

- FFmpeg n9.1 LICENSE.md: https://raw.githubusercontent.com/FFmpeg/FFmpeg/n9.1/LICENSE.md
- mpv v0.42.0 Copyright: https://raw.githubusercontent.com/mpv-player/mpv/v0.42.0/Copyright
- mpv stream_cb.h: https://raw.githubusercontent.com/mpv-player/mpv/v0.42.0/include/mpv/stream_cb.h
- mpv manual: https://mpv.io/manual/stable/
- OpenSSL license: https://www.openssl.org/source/license.html

### MobileVLCKit / VLCKit

- GitHub mirror: https://github.com/videolan/vlckit
- README: https://raw.githubusercontent.com/videolan/vlckit/master/README.md
- COPYING: https://raw.githubusercontent.com/videolan/vlckit/master/COPYING
- Package.swift: https://raw.githubusercontent.com/videolan/vlckit/master/Package.swift
- NEWS: https://raw.githubusercontent.com/videolan/vlckit/master/NEWS
- Wiki: https://wiki.videolan.org/VLCKit/
- CocoaPods MobileVLCKit 3.7.5: https://trunk.cocoapods.org/api/v1/pods/MobileVLCKit/specs/3.7.5
- CocoaPods versions: https://trunk.cocoapods.org/api/v1/pods/MobileVLCKit
- Packaging JSON (3.7.2 listed; 3.7.5 is on trunk): https://raw.githubusercontent.com/videolan/vlckit/master/Packaging/MobileVLCKit.json

### UniFile context (not used as MPVKit evidence)

- Issue #4: https://github.com/tymolu233/UniFile/issues/4
- Issue #8: https://github.com/tymolu233/UniFile/issues/8
- `docs/PRD.md`, `docs/DEVELOPMENT.md`
