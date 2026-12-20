# GitHub Actions macOS runners, Xcode, and public-repo minutes for UniFile

- Question: [tymolu233/UniFile#3](https://github.com/tymolu233/UniFile/issues/3)
- Researched: 2026-12-20
- Scope: currently usable GitHub-hosted macOS runner labels, preinstalled Xcode versions, and macOS minutes rules for **public** repositories. UniFile targets iOS 15+ and `docs/DEVELOPMENT.md` requires Xcode 15+.
- Sources: GitHub official docs, `actions/runner-images`, GitHub Changelog. Image inventories below are the `main`-branch READMEs as fetched on 2026-12-20.

## Recommendation (write this into a workflow)

Use the version-pinned standard arm64 label **`macos-26`** and select **Xcode 26.6**.

```yaml
jobs:
  ios:
    runs-on: macos-26
    steps:
      - uses: actions/checkout@v6
      - name: Select Xcode 26.6
        run: sudo xcode-select -s /Applications/Xcode_26.6.app
      - name: Show selected Xcode
        run: |
          xcodebuild -version
          xcodebuild -showsdks
      - name: Build and test
        run: |
          xcodebuild test \
            -scheme UniFile \
            -destination 'platform=iOS Simulator,name=iPhone 17,OS=26.5'
```

Why this pair:

- `macos-26` is a currently listed standard GitHub-hosted label, generally available since 2026-02-26, and is the image that `macos-latest` currently maps to. Pinning `macos-26` avoids a later `-latest` migration. Sources: [GitHub-hosted runners reference](https://docs.github.com/en/actions/reference/runners/github-hosted-runners), [macos-26 GA changelog](https://github.blog/changelog/2026-02-26-macos-26-is-now-generally-available-for-github-hosted-runners/), [runner-images README](https://github.com/actions/runner-images/blob/main/README.md).
- Xcode 26.6 is the default on the current `macos-26` arm64 image (build 17F113, `/Applications/Xcode_26.6.app`). It is newer than the documented Xcode 15+ floor. Source: [macos-26-arm64 Readme](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-arm64-Readme.md).
- GitHub’s official example for selecting a preinstalled Xcode uses `sudo xcode-select -s` against `/Applications/Xcode_<version>.app`. Source: [Building and testing Xamarin applications](https://docs.github.com/en/actions/tutorials/build-and-test-code/xamarin-apps).
- `tymolu233/UniFile` is a public repository, so this standard runner is free. Larger runners are not free on public repos and are not needed for a first compile/test job. Sources: [Choosing the runner for a job](https://docs.github.com/en/actions/how-tos/write-workflows/choose-where-workflows-run/choose-the-runner-for-a-job), [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions).

Do **not** copy `docs/DEVELOPMENT.md` §18 as-is:

- `runs-on: macos-latest` currently lands on macOS 26, but `-latest` can move. Prefer `macos-26`. Sources: [runner-images README](https://github.com/actions/runner-images/blob/main/README.md), [macOS 14 retirement changelog](https://github.blog/changelog/2026-10-01-github-actions-macos-14-runner-image-retirement/) (`macos-latest` (`macos-26`)).
- `name=iPhone 15` is not in the current `macos-26` arm64 simulator list. Installed iOS 26.5 simulators include `iPhone 17`. Source: [macos-26-arm64 Readme](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-arm64-Readme.md).

Newer GA alternative, if a later job needs the Xcode 27 / iOS 27 SDK: `runs-on: xcode-27` and pin `/Applications/Xcode_27.2.app` (latest non-RC on that image). Default on `xcode-27` is Xcode 27.1; 27.3 is a release candidate. Sources: [Xcode 27 GA changelog](https://github.blog/changelog/2026-10-15-xcode-27-runner-image-generally-available/), [xcode-27-arm64 Readme](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md).

Xcode 15 itself is **not** preinstalled on any currently listed macOS image. The Xcode 15+ requirement is still met by Xcode 16.4 on `macos-15`, Xcode 26.x on `macos-26`, and Xcode 27.x on `xcode-27`.

## 1. Currently usable macOS runner labels

### Standard GitHub-hosted runners (public and private tables)

GitHub’s current standard-runner tables list these macOS workflow labels ([GitHub-hosted runners reference](https://docs.github.com/en/actions/reference/runners/github-hosted-runners); same table in [Choosing the runner for a job](https://docs.github.com/en/actions/how-tos/write-workflows/choose-where-workflows-run/choose-the-runner-for-a-job) and [workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idruns-on)):

| Architecture | CPU / RAM / SSD | Workflow labels |
| --- | --- | --- |
| Intel | 4 CPU, 14 GB RAM, 14 GB SSD | `macos-15-intel`, `macos-26-intel` |
| arm64 (M1) | 3 CPU, 7 GB RAM, 14 GB SSD | `macos-latest`, `macos-15`, `macos-26`, `xcode-27` |

Notes from the same docs:

- `-latest` images are the latest **stable** images GitHub provides, and might not be the newest OS from the vendor. Source: [GitHub-hosted runners reference](https://docs.github.com/en/actions/reference/runners/github-hosted-runners).
- During high demand, macOS jobs may take longer to start. Source: same page.
- arm64 macOS runners have no static UUID/UDID; Intel runners do. Nested virtualization is unsupported. Source: same page.

### Image-to-label map (`actions/runner-images`)

The runner-images README maps labels as follows ([README.md](https://github.com/actions/runner-images/blob/main/README.md)):

| Image | Architecture | YAML labels |
| --- | --- | --- |
| Xcode 27 | arm64 | `xcode-27`, `xcode-27-xlarge` |
| macOS 26 | x64 | `macos-latest-large`, `macos-26-intel`, `macos-26-large` |
| macOS 26 Arm64 | arm64 | `macos-latest`, `macos-26`, `macos-26-xlarge` |
| macOS 15 | x64 | `macos-15-large`, `macos-15-intel` |
| macOS 15 Arm64 | arm64 | `macos-15`, `macos-15-xlarge` |

`macos-14` is absent from both the docs tables and this README. GitHub retired the macOS 14 image on 2026-11-02; the retirement notice told users to move to `macos-latest` (`macos-26`) or `macos-15`. Source: [GitHub Actions: macOS 14 runner image retirement](https://github.blog/changelog/2026-10-01-github-actions-macos-14-runner-image-retirement/).

### Larger runners (not recommended for UniFile’s first public CI job)

Larger macOS labels ([Larger runners reference](https://docs.github.com/en/actions/reference/runners/larger-runners)):

| Size | Architecture | Labels |
| --- | --- | --- |
| Large | Intel, 12 CPU, 30 GB RAM | `macos-latest-large`, `macos-15-large`, `macos-26-large` |
| XLarge | arm64 M2, 5 CPU, 14 GB RAM | `macos-latest-xlarge`, `macos-15-xlarge`, `macos-26-xlarge`, `xcode-27-xlarge` |

Larger runners are only available for organizations and enterprises on GitHub Team or GitHub Enterprise Cloud, and they are billed even on public repositories. Sources: [Larger runners reference](https://docs.github.com/en/actions/reference/runners/larger-runners), [Actions runner pricing](https://docs.github.com/en/billing/reference/actions-runner-pricing). `tymolu233/UniFile` is a user-owned public repo ([GitHub API](https://api.github.com/repos/tymolu233/UniFile)).

### Lifecycle

- `macos-26` became generally available on 2026-02-26 with labels `macos-26`, `macos-26-intel`, `macos-26-large`, `macos-26-xlarge`. Source: [macos-26 GA changelog](https://github.blog/changelog/2026-02-26-macos-26-is-now-generally-available-for-github-hosted-runners/).
- `macos-latest` finished migrating to macOS 26; a runner-images maintainer confirmed completion on 2026-07-22. Source: [runner-images issue 14167](https://github.com/actions/runner-images/issues/14167). The current README lists `macos-latest` on the macOS 26 Arm64 image. Source: [runner-images README](https://github.com/actions/runner-images/blob/main/README.md).
- `xcode-27` entered public preview on 2026-07-16, moved onto macOS 27 on 2026-09-10, and became generally available on 2026-10-15. Sources: [preview changelog](https://github.blog/changelog/2026-07-16-xcode-27-runner-image-now-in-public-preview/), [macOS 27 changelog](https://github.blog/changelog/2026-09-10-xcode-27-runner-image-now-runs-on-macos-27/), [GA changelog](https://github.blog/changelog/2026-10-15-xcode-27-runner-image-generally-available/).
- GitHub’s Xcode 27 changelog posts describe a new support model: each newer macOS image is based on a major Xcode version, with one major Xcode version per image. Sources: same three Xcode 27 changelog posts.
- `macos-15` is still usable today, but deprecation is scheduled to start 2027-08-02 and retirement on 2027-11-29 for `macos-15`, `macos-15-xlarge`, `macos-15-intel`, and `macos-15-large`. Source: [runner-images issue 15456](https://github.com/actions/runner-images/issues/15456).

## 2. Preinstalled Xcode versions (inventories fetched 2026-12-20)

GitHub docs say the software list lives in `actions/runner-images`, images update weekly, and workflow logs link the exact image under **Set up job → Runner Image → Included Software**. Source: [GitHub-hosted runners](https://docs.github.com/en/actions/concepts/runners/github-hosted-runners).

### `macos-26` / `macos-latest` (arm64) — recommended image

Image: macOS 26.7.3, image version `20261207.0551.1`. Default Xcode: **26.6**. Source: [macos-26-arm64 Readme](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-arm64-Readme.md).

| Xcode | Build | Path |
| --- | --- | --- |
| 26.6 (default) | 17F113 | `/Applications/Xcode_26.6.app` |
| 26.5 | 17F42 | `/Applications/Xcode_26.5.app` |
| 26.4.1 | 17E202 | `/Applications/Xcode_26.4.1.app` |
| 26.3 | 17C529 | `/Applications/Xcode_26.3.app` |
| 26.2 | 17C52 | `/Applications/Xcode_26.2.app` |
| 26.1.1 | 17B100 | `/Applications/Xcode_26.1.1.app` |
| 26.0.1 | 17A400 | `/Applications/Xcode_26.0.1.app` |

Xcode 26.6 ships iOS 26.5 / Simulator iOS 26.5 SDKs. Installed iOS 26.5 simulators include iPhone 17, iPhone 17 Pro, iPhone 17 Pro Max, iPhone 17e, iPhone Air, and current iPads. Source: same README.

The Intel `macos-26` image lists the same Xcode 26.0.1–26.6 set, default 26.6. Source: [macos-26 Readme](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-Readme.md).

### `xcode-27` (arm64)

Image: macOS 27.0.1, image version `20261216.0451.1`. Default Xcode: **27.1**. Source: [xcode-27-arm64 Readme](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md).

| Xcode | Build | Path |
| --- | --- | --- |
| 27.3 (RC) | 27C47 | `/Applications/Xcode_27.3_Release_Candidate.app` |
| 27.2 | 27B52 | `/Applications/Xcode_27.2.app` |
| 27.1 (default) | 27A9275 | `/Applications/Xcode_27.1.app` |
| 27.0 | 27A266a | `/Applications/Xcode_27.app` |

This image is arm64 only. Sources: [Xcode 27 GA changelog](https://github.blog/changelog/2026-10-15-xcode-27-runner-image-generally-available/), [runner-images issue 15397](https://github.com/actions/runner-images/issues/15397).

### `macos-15` (still available, scheduled for later retirement)

Image: macOS 15.8.3. Default Xcode: **16.4**. Also installed: 16.0, 16.1, 16.2, 16.3, 26.0.1, 26.1.1, 26.2, 26.3. Xcode 15 is not listed. Sources: [macos-15-arm64 Readme](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md), [macos-15 Readme](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-Readme.md).

The runner-images support policy currently says only one major Xcode version is supported per macOS version, with RC builds provided as-is on the latest image. The live `macos-15` inventory still contains both Xcode 16 and Xcode 26, so treat the README tables as the source of truth for what is installed today. Source: [runner-images README](https://github.com/actions/runner-images/blob/main/README.md).

## 3. macOS minutes rules for public repositories

Current rules, as of the docs fetched on 2026-12-20:

1. **Standard GitHub-hosted runners in public repositories are free and unlimited.** That includes the standard macOS labels in the public-repo table (`macos-latest`, `macos-15`, `macos-26`, `xcode-27`, `macos-15-intel`, `macos-26-intel`). Sources: [Choosing the runner for a job](https://docs.github.com/en/actions/how-tos/write-workflows/choose-where-workflows-run/choose-the-runner-for-a-job), [GitHub-hosted runners reference](https://docs.github.com/en/actions/reference/runners/github-hosted-runners).
2. **That free standard-runner usage does not consume included compute.** Source: [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions): “Standard GitHub-hosted runners in public repositories” remain free independently; “The use of standard GitHub-hosted runners is free: In public repositories”.
3. **Public-repo jobs on GitHub-hosted runners have no billable minutes.** Source: [Viewing job execution time](https://docs.github.com/en/actions/how-tos/monitor-workflows/view-job-execution-time): “There are no billable minutes when using GitHub Actions in public repositories”.
4. **The January 2026 pricing change left public standard-runner usage free.** Source: [Reduced pricing for GitHub-hosted runners usage](https://github.blog/changelog/2026-01-01-reduced-pricing-for-github-hosted-runners-usage/): “Standard hosted runner usage in public repositories remains free.”
5. **Larger runners are not free on public repositories.** Sources: [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions), [Actions runner pricing](https://docs.github.com/en/billing/reference/actions-runner-pricing).
6. **Paid/private rates, for contrast only:** standard macOS 3-core or 4-core is `$0.062` per minute (`actions_macos`); macOS larger runners are `$0.077` (`macos_l`) and `$0.102` (`macos_xl`). GitHub rounds each job up to the next whole minute. These rates apply when usage is billed; they do not apply to UniFile’s standard public-repo jobs. Source: [Actions runner pricing](https://docs.github.com/en/billing/reference/actions-runner-pricing). The old `/billing/reference/actions-minute-multipliers` URL now redirects to this pricing page.
7. **Concurrency still applies even when minutes are free.** On GitHub Free, standard hosted runners allow 20 concurrent jobs total and **5 concurrent macOS jobs**. A GitHub-hosted job can run up to 6 hours. Source: [Actions limits](https://docs.github.com/en/actions/reference/limits).

`tymolu233/UniFile` is public (`"private": false`, `"visibility": "public"`). Source: [GitHub API](https://api.github.com/repos/tymolu233/UniFile). Standard `macos-26` jobs on that repo therefore fall under the free public-repo rule.

## 4. What UniFile should write

| Item | Value |
| --- | --- |
| Runner label | `macos-26` |
| Xcode | 26.6 at `/Applications/Xcode_26.6.app` |
| Select command | `sudo xcode-select -s /Applications/Xcode_26.6.app` |
| Simulator destination that exists on this image | `platform=iOS Simulator,name=iPhone 17,OS=26.5` |
| Minutes on this public repo | Free for this standard runner |
| Avoid for the first workflow | `macos-latest` (movable), `macos-14` (retired), `macos-15` (deprecation scheduled), Xcode 15 (not installed), `iPhone 15` destination (not installed on `macos-26`), larger runners (billed / org plans) |

Follow-up, not required for issue #3: if UniFile later needs the Xcode 27 SDK, switch that job to `runs-on: xcode-27` and pin Xcode 27.2 rather than the 27.1 default or the 27.3 RC.

## Sources

- https://docs.github.com/en/actions/reference/runners/github-hosted-runners
- https://docs.github.com/en/actions/how-tos/write-workflows/choose-where-workflows-run/choose-the-runner-for-a-job
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idruns-on
- https://docs.github.com/en/actions/concepts/runners/github-hosted-runners
- https://docs.github.com/en/actions/reference/runners/larger-runners
- https://docs.github.com/en/actions/reference/limits
- https://docs.github.com/en/actions/concepts/billing-and-usage
- https://docs.github.com/en/billing/concepts/product-billing/github-actions
- https://docs.github.com/en/billing/reference/actions-runner-pricing
- https://docs.github.com/en/actions/how-tos/monitor-workflows/view-job-execution-time
- https://docs.github.com/en/actions/tutorials/build-and-test-code/xamarin-apps
- https://github.com/actions/runner-images/blob/main/README.md
- https://github.com/actions/runner-images/blob/main/images/macos/macos-26-arm64-Readme.md
- https://github.com/actions/runner-images/blob/main/images/macos/macos-26-Readme.md
- https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md
- https://github.com/actions/runner-images/blob/main/images/macos/macos-15-Readme.md
- https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md
- https://github.com/actions/runner-images/issues/14167
- https://github.com/actions/runner-images/issues/15397
- https://github.com/actions/runner-images/issues/15456
- https://github.blog/changelog/2026-01-01-reduced-pricing-for-github-hosted-runners-usage/
- https://github.blog/changelog/2026-02-26-macos-26-is-now-generally-available-for-github-hosted-runners/
- https://github.blog/changelog/2026-07-16-xcode-27-runner-image-now-in-public-preview/
- https://github.blog/changelog/2026-09-10-xcode-27-runner-image-now-runs-on-macos-27/
- https://github.blog/changelog/2026-10-01-github-actions-macos-14-runner-image-retirement/
- https://github.blog/changelog/2026-10-15-xcode-27-runner-image-generally-available/
- https://api.github.com/repos/tymolu233/UniFile
- https://github.com/tymolu233/UniFile/issues/3
