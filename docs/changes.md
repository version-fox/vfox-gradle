# Changes

[中文](zh-CN/changes.md) | [English](changes.md)

What changed in each release, as a user notices it. GitHub's
[release pages](https://github.com/version-fox/vfox-gradle/releases) list the
releases.

## Unreleased

- SDKMAN!'s `.sdkmanrc` is read: `gradle` follows its `gradle=` line when that
  release is installed. A Gradle wrapper file and `.vfox.toml` win over it. See
  [versions.md](versions.md#sdkman-projects) and
  [#27](https://github.com/version-fox/vfox-gradle/issues/27).

## 0.1.5 (2026-12-01)

- Windows: `vfox link --detect gradle` no longer runs part of a directory name as a
  command. Releases 0.1.3 and 0.1.4 quoted a path only when it had a space, so a
  folder such as `C:\Gradle\a&b` could run commands with the rights of the user who
  ran vfox. Every path is quoted now, and a path with `%`, a double quote or a control
  character is not searched. See
  [GHSA-c5q7-hrr6-gvrm](https://github.com/version-fox/vfox-gradle/security/advisories/GHSA-c5q7-hrr6-gvrm).
- Windows: a Gradle in a folder without a version in its name is found from the
  version of its launcher jar. Releases 0.1.3 and 0.1.4 listed `lib` for directories
  only, so the version in that jar was never read.
- `vfox link --detect gradle` links each mise release to its own folder. mise's
  links `8`, `8.14` and `latest` are no longer taken for releases, so a link does
  not move to a newer release when mise installs one. See
  [#14](https://github.com/version-fox/vfox-gradle/issues/14).
- Homebrew: the link is the keg's `libexec`, the directory with the Gradle `lib`,
  named by its release instead of the keg's name such as `9.7.0_1`. See
  [#17](https://github.com/version-fox/vfox-gradle/issues/17).
- `vfox link --detect gradle` also finds Gradle in the Gradle manual's `/opt/gradle`
  and `/usr/local/gradle`, Arch's `/usr/share/java/gradle`, MacPorts'
  `/opt/local/share/java/gradle`, the snap's `/snap/gradle/current/opt/gradle` and
  `GRADLE_HOME`. On Windows it also finds Scoop's `gradle-bin` and `gradle4` to
  `gradle7` apps in your Scoop root (`SCOOP`, else Scoop's `root_path`, else
  `~\scoop`) and in the global one (`SCOOP_GLOBAL`, else Scoop's `global_path`,
  else `%ProgramData%\scoop`), and Chocolatey under
  `ChocolateyInstall`. See
  [#16](https://github.com/version-fox/vfox-gradle/issues/16).
- `vfox doctor` checks installs of releases before 9.4.0 too: it records the
  launcher jar of each install and reports a deleted jar as drift.
  Installs made before 0.1.5 record nothing, so they are checked once they
  are installed again. See
  [#15](https://github.com/version-fox/vfox-gradle/issues/15).
- vfox shows one hint for another `gradle` that a manager installed. Releases 0.1.3
  and 0.1.4 printed one for each entry that matched its path, so one Gradle could get
  several. The hints name commands that work: `sdk uninstall gradle <version>`,
  `mise uninstall gradle@<version>` and `asdf uninstall gradle <version>`. The WinGet
  hint no longer names `Gradle.Gradle`, which the WinGet source did not list when it
  was checked, and the catch-all hint for any other `gradle` is gone. See
  [#18](https://github.com/version-fox/vfox-gradle/issues/18).
- The docs say that wrapper projects need vfox 1.1.0 or later, that `vfox current`
  ignores the wrapper, that `ctx.path` depends on the scope of `vfox use`, and that
  a pinned release which is not installed is not reported. An alias and its plugin
  can both take the shared link `~/.vfox/sdks/gradle`. See
  [#19](https://github.com/version-fox/vfox-gradle/issues/19).

## 0.1.4 (2026-12-01)

- `vfox search gradle` and `gradle@latest` work again. Release 0.1.3 reads the
  releases from the page gradle.org/releases, which was redesigned between
  2026-11-14 and 2026-11-19, and finds none: the search prints `no available version`
  and `vfox install gradle@latest` fails with `no available versions`, while an exact
  version, as in `gradle@9.9.3`, installs. The plugin now reads Gradle's version
  service, `https://services.gradle.org/versions/all`, and lists the releases it marks
  as final: on 2026-12-01 the same 180 that the new page lists, with no release
  candidate, milestone or nightly build. The search works right after
  `vfox update gradle`: the empty list that vfox kept goes with the files of the old
  plugin. See [versions.md](versions.md#searching) and
  [#11](https://github.com/version-fox/vfox-gradle/issues/11).
- `search` and `latest` need services.gradle.org, with a mirror set too, where
  release 0.1.3 needs gradle.org for them. See
  [mirror.md](mirror.md#what-a-mirror-has-to-serve).
- A search that finds no release in the answer, such as the page of a portal, fails
  with `no release in <address>` and is not cached. See
  [troubleshooting.md](troubleshooting.md#no-release-in-address).

## 0.1.3 (2026-11-10)

- `vfox link --detect gradle` finds the Gradle installations vfox did not
  install and links what you confirm: SDKMAN!, Homebrew, mise and asdf
  candidates, system and manual installs (including Chocolatey, Scoop and WinGet
  on Windows), and the distributions a Gradle wrapper downloaded (finished ones
  only). Needs vfox 1.1.0 or later, which brings the `Detect` hook; older vfox
  ignores the hook file. See the README and
  [development.md](development.md#vfox-110-hooks-and-the-wrapper-file).
- When another `gradle` shadows the one vfox selected, vfox 1.1.0 and later
  prints the plugin's hint with it: SDKMAN!, Homebrew, mise, asdf, Chocolatey,
  Scoop, WinGet, or a manual install, and how to get vfox first. Older vfox
  prints nothing here. See
  [troubleshooting.md](troubleshooting.md#another-gradle-shadows-the-one-vfox-selected).
- `vfox use` and `vfox doctor` warn when an install changed in place: the
  `Fingerprint` hook records the launcher jar after each install or link.
  Needs vfox 1.1.0 or later; older vfox ignores the hook file.
- In a wrapper project directory, `gradle` follows the wrapper's
  `distributionUrl` when that release is installed (`ParseLegacyFile`; a version
  named in `.vfox.toml` wins). Needs vfox 1.1.0 or later. See
  [versions.md](versions.md#wrapper-projects).
- The hook tests run on vfox 1.1.0: the Test Plugin workflow and the dev
  container pin 1.1.0, which brings the `Detect` and `Fingerprint` hooks.
  `detect_test.lua` and `fingerprint_test.lua` still pass on 1.0.13 by loading
  the hook file directly.

## 0.1.2 (2026-11-04)

- `VFOX_GRADLE_MIRRORS` works with a value that ends in a slash, as the README
  wrote it. Release 0.1.1 asks for `<mirror>//gradle-8.7-bin.zip`, which a mirror on
  nginx takes for the same file and others answer 404. See [mirror.md](mirror.md).
- Huawei Cloud's mirror works. Release 0.1.1 leaves the download to vfox, which asks
  with the `User-Agent` of Go's HTTP client, `Go-http-client/1.1`, and Huawei Cloud
  answers that with a 403 and a page of HTML in place of the zip. vfox saves the page
  and the install ends in `Checksum error`. Now the download is made as
  `vfox/<vfox version> vfox-gradle/<plugin version>`, like the requests of the plugin
  itself. See [mirror.md](mirror.md#what-a-mirror-has-to-serve) and
  [vfox#746](https://github.com/version-fox/vfox/issues/746).
- A `.sha256` file that holds more than the digest alone works: the format of
  `sha256sum` (`<digest>  <file>`), a newline after the digest, capitals. Release
  0.1.1 gives vfox the text as it is, and vfox compares it as it is, so a good
  download ends in `Checksum error`. A 200 that holds no digest, such as the page of a
  portal, stops the install with `no SHA-256 digest in <address>`.
- A mirror, or a firewall in front of one, that answers the request for the sum with
  something else than 200 or 404 stops the install with `checksum request failed:
  HTTP <status> from <address>`. Release 0.1.1 prints only `no installable runtime
  provided`. See [troubleshooting.md](troubleshooting.md).
- A mirror that keeps no `.sha256` files is verified against the sum of
  services.gradle.org. Release 0.1.1 asks only the mirror, so for such a mirror vfox
  prints `WARNING: Checksum is not provided, skip verify...` and trusts the download,
  whatever it is. Tencent Cloud's mirror is one: it has no `.sha256` for any zip it
  added after 2023-02-22, 8.7 and 9.8.2 among them. Now the zip of the mirror has to
  be the one Gradle published, or the install ends in `Checksum error`. If
  services.gradle.org gives no sum either, such as on a network that blocks it, the
  install goes on with the warning as before. See
  [mirror.md](mirror.md#what-a-mirror-has-to-serve).
- The notes printed by `vfox add gradle` and `vfox info gradle` say that Gradle needs
  a JDK and link to the README.

The rest is not in the plugin that vfox installs: the tests, the lint and license
checks, a dev container, and the documentation in English and Chinese, which includes
a page on [Java toolchains](java-toolchains.md).

## 0.1.1 (2024-04-01)

The description of the plugin, which `vfox info gradle` prints, reads "Gradle runtime
environment." in place of "gradle". The rest is the release workflow.

## 0.1.0 (2024-03-27)

The first release. `vfox search gradle` lists the releases of gradle.org,
`vfox install` downloads a release from services.gradle.org, or from the mirror that
`VFOX_GRADLE_MIRRORS` names, and verifies its SHA-256 sum, and `vfox use` sets
`GRADLE_HOME` and `PATH`.
