# Troubleshooting

[中文](zh-CN/troubleshooting.md) | [English](troubleshooting.md)

## Uninstalling Gradle with a running daemon

Unreleased: release 0.1.5 does not stop Gradle daemons before uninstalling. On Windows an idle daemon can keep its jars open and cause `Access is denied` during removal. With 0.1.5, first run `vfox exec gradle@8.10 -- gradle --stop` (substitute your version), then uninstall again.

The new hook runs the installed distribution's `gradle --stop`. Finish ongoing builds first: this stops **all daemons of that Gradle version using the same Gradle user home**, even ones started by another project or its wrapper. It does not stop other Gradle versions. On Windows the hook waits briefly for the reported processes to exit before removal. If the JDK or launcher is unavailable, vfox still attempts the uninstall. Linked installations are only unlinked; vfox does not call the hook for them. Windows paths containing `%` or `!` are not passed to the shell; stop that version manually if necessary.

## Messages from the plugin

### `get release info failed.`

`vfox search gradle` could not read
[services.gradle.org/versions/all](https://services.gradle.org/versions/all): the
request failed, or the service answered something else than 200. `gradle@latest`
needs the same list, and vfox puts `failed to get available versions` in front of the
message. See [Network](#network). The search does not go through a mirror.

### `no release in <address>`

The request for the list was answered 200, but the answer names no final release: it
is not Gradle's list, such as the page of a portal or a firewall, or the list has a
shape the plugin does not know. Open the address with `curl`. vfox keeps nothing for
a search that fails, so the next one asks again.

### `HTTP request error: Get "<address>": ...`

The request for the SHA-256 sum failed before it got an answer, and the address in
the message is the one that was asked: with `VFOX_GRADLE_MIRRORS` set, it is the
mirror's, see [mirror.md](mirror.md#checking-that-it-applies). After the colon
comes what the network said. See [Network](#network).

### `checksum request failed: HTTP 567 from <address>`

The request for the sum was answered, with something else than 200 or 404: the
status is in the message, and so is the address. A mirror, a firewall or a portal
that sits in front of one is refusing the request. Try the address with `curl`,
unset `VFOX_GRADLE_MIRRORS` to use services.gradle.org, or pick another mirror,
see [mirror.md](mirror.md#mirrors-that-were-checked).

### `no SHA-256 digest in <address>`

The request for the sum was answered 200, but what came back holds no 64-digit
hexadecimal digest at its start: the page of a portal or a firewall, or a file cut
short. Open the address with `curl`. See [mirror.md](mirror.md#what-a-mirror-has-to-serve).

## Messages from vfox

### `no available version`

vfox prints this when the list of releases is empty, and `vfox install gradle@latest`
fails with `no available versions`. Release 0.1.3 read the releases from the page
gradle.org/releases, which was redesigned between 2026-11-14 and 2026-11-19, and found
none in it, so it returned an empty list (see [changes.md](changes.md)). Since 0.1.4
the plugin does not return an empty list: when the answer names no final release, it
fails with [`no release in <address>`](#no-release-in-address). A release named in
full, as in `gradle@9.9.3`, installs. An empty list that vfox kept from 0.1.3 goes with
`vfox update gradle`.

### `failed to download gradle@8.7.0 file, err:source file not found`

The download answered 404: there is no release by that name. The plugin downloads
`gradle-<version>-bin.zip` with the version as you typed it, so check it against
`vfox search gradle`. The common mistakes are a bare major (`gradle@8`) and a third
number that Gradle does not write (`gradle@8.7.0`, the release is `8.7`), see
[versions.md](versions.md#writing-a-version). Through a mirror, a 404 from the
mirror ends here too: it may not carry the release.

### `Checksum error, file: <path>`

vfox printed `Checksum error, file: <path>`, then `checksum error` and
`failed to install gradle`, and stopped before it unpacked anything, so nothing is
installed. The download does not match the SHA-256 sum the plugin gave vfox. A
download cut short or damaged on the way is the usual cause: try again. If it
keeps happening through a mirror, the mirror may serve the wrong file. vfox
1.0.13 and older could save a 403 HTML page as the zip and report this error
([vfox#746](https://github.com/version-fox/vfox/issues/746)). Starting with
vfox 1.1.0, a 403 stops the download before checksum verification with
`unexpected HTTP status 403 Forbidden for <url>`. Unset
`VFOX_GRADLE_MIRRORS` to see whether services.gradle.org installs.

### `WARNING: Checksum is not provided, skip verify...`

The plugin gave vfox no sum, so vfox trusts the download. With a mirror, both of
these happened, see [mirror.md](mirror.md#what-a-mirror-has-to-serve): the mirror
answered 404 for the `.sha256`, as one that keeps no such files does, and
services.gradle.org gave no sum for the release either. A network that blocks
services.gradle.org is the usual reason for that, and `curl -IL
https://services.gradle.org/distributions/gradle-8.7-bin.zip.sha256` shows it; a
release that does not exist is the other. Without a mirror, only that applies. From
services.gradle.org every release has one, and vfox prints `Verifying checksum
<digest>...` instead.

A network that drops the traffic to services.gradle.org, rather than refusing it,
holds the install up for the request timeout of vfox before the warning: 30 seconds
by default, measured on 2026-11-04 with a proxy that accepted the connection and never
answered. `vfox config plugin.http.timeout 5s` shortens it, for the requests of every
plugin; an install of 1.12 took about 20 seconds less with it.

### `install requires specifying a version for gradle`

`vfox install gradle@` with nothing after the `@`. Write a version, or `latest`.

### `gradle@8.7 is not installed`

`vfox uninstall` only knows what is installed, and by the whole name:
`vfox list gradle` shows them. `vfox use` takes the start of a version among the
installed ones, but not a number that is not there: `gradle@8.1` finds nothing
while 8.14 is installed. See [versions.md](versions.md#what-vfox-use-selects).

### `vfox requires hook support. Please ensure vfox is properly initialized with 'vfox activate'`

`vfox use` needs vfox to be hooked into your shell. See vfox's
[quick start](https://vfox.dev/guides/quick-start.html).

### Another Gradle shadows the one vfox selected

After `vfox use`, vfox warns when the `gradle` that runs is not the one it
selected, because another executable sits earlier in `PATH`, and `vfox doctor`
reports the same as `path.shadowed`. When the other Gradle comes from a version
manager or a package manager, the hint names its command: SDKMAN! with
`sdk uninstall gradle <version>`, Homebrew with `brew uninstall gradle`, mise with
`mise uninstall gradle@<version>`, asdf with `asdf uninstall gradle <version>`,
Chocolatey with `choco uninstall gradle`, and Scoop with `scoop uninstall <app>`.
mise and asdf hide their Gradle behind a `shims/` directory, and mise also puts its
installs on `PATH` when it is activated. The WinGet hint only says to take its
folder out of `PATH`: when this was checked, the WinGet source had no Gradle package
to name in `winget uninstall`. A manual install, such as
one in `/opt` or `C:\Gradle`, gets no hint. In every case you can take the
directory out of `PATH`, or follow the advice vfox prints about where it sits in
`PATH`; see vfox's [path.mode](https://vfox.dev/guides/configuration.html#path-mode).
A directory that has to stay in front of vfox's can be listed in `path.preserve`.

## Messages from Gradle

### `ERROR: JAVA_HOME is not set and no 'java' command could be found in your PATH.`

`gradle` runs on a JVM and found none. Install a JDK and put it on the `PATH`, or
set `JAVA_HOME`, see [Java](../README.md#java) in the README. The plugin does not
set `JAVA_HOME`.

### `Cannot find a Java installation on your machine (...) matching: {languageVersion=17, ...}. Toolchain download repositories have not been configured.`

The build asks for a JDK that Gradle did not find, and nothing tells Gradle where to
download one. Gradle does not look in vfox's directories, so a JDK that vfox installed
is not found unless you tell Gradle, and without the Foojay plugin in
`settings.gradle.kts` the build cannot download one. Add the plugin, or let Gradle use
the JDK, see [java-toolchains.md](java-toolchains.md#gradle-does-not-look-in-vfoxs-directories)
and [java-toolchains.md](java-toolchains.md#letting-gradle-use-the-jdks-vfox-installed).

### `Class org.gradle.jvm.toolchain.JvmVendorSpec does not have member field '... IBM_SEMERU'`

The build pins a Foojay plugin older than 1.0.0, and the Gradle in use is 9.x: 0.10.0
with 9.8.2 was run. Move the build to 1.0.0 or later, see
[java-toolchains.md](java-toolchains.md#the-foojay-plugin-and-the-gradle-that-vfox-selects).

## Network

The plugin reads the list and the sum from `services.gradle.org`, and vfox downloads
the zip from there too. With `VFOX_GRADLE_MIRRORS` set, the zip and the sum come from
the mirror, and the sum from `services.gradle.org` where the mirror has none; the list
still comes from `services.gradle.org`. For a release the address of its files redirects:
the sum to `downloads.gradle.org`, and the zip to Gradle's releases on `github.com`, which
hand it out from `release-assets.githubusercontent.com` (2026-11-03). A network that blocks
one of these hosts breaks the install at the step that needs it. For another address
for the downloads, see [mirror.md](mirror.md).

vfox's own proxy setting covers the requests of the plugin and the download:

```bash
vfox config proxy.enable true
vfox config proxy.url http://127.0.0.1:7890
```

While `proxy.enable` is `false`, the usual `HTTP_PROXY`, `HTTPS_PROXY` and
`NO_PROXY` environment variables apply. Only `http` and `https` proxies are
supported.

## Things that look wrong and are not

- **A release you expect is missing from `vfox search`.** vfox keeps the result
  for 12 hours. `vfox config cache.availableHookDuration 0` turns the cache off.
  Gradle's version service may not list the release yet either. Release candidates
  are never listed, see [versions.md](versions.md#release-candidates).
- **`gradle@latest` is not the newest thing gradle.org announces.** `latest` is
  the first release `vfox search gradle` lists, and a release candidate is not on
  the list.
- **A project builds with another Gradle than the one you selected.** A project
  with a Gradle wrapper (`./gradlew`) downloads the Gradle it names, and the
  `gradle` command is not involved in that download. In the project root (where
  `gradle/wrapper/gradle-wrapper.properties` is), though, `gradle` follows the
  wrapper's `distributionUrl` when that release is installed (vfox 1.1.0 or later): no `vfox use`
  needed. A version named in `.vfox.toml` wins. See
  [versions.md](versions.md#wrapper-projects).
- **`gradle --version` shows another Gradle than the one you selected.** `vfox use`
  without `--global` or `--project` applies to the current shell only, and a
  `gradle` in an earlier directory of the `PATH` wins. Starting with vfox 1.1.1,
  `vfox current gradle` follows the wrapper and reports a pinned release that
  is missing. Through 1.1.0 it ignored the wrapper and showed the release
  selected by `vfox use`. With nothing selected and no wrapper, it prints
  `no current version of gradle` and exits 1.
- **A build downloaded a JDK although vfox has installed it.** Gradle looks for
  installed JDKs in a fixed set of places, and vfox's directories are not among them,
  see [java-toolchains.md](java-toolchains.md#gradle-does-not-look-in-vfoxs-directories).

## Where Gradle is

`GRADLE_HOME` is a link that `vfox use` points at the release you chose. For
`--global` it is `~/.vfox/sdks/gradle`, and `bin` in it is on the `PATH`. The
releases themselves are in `~/.vfox/cache/gradle/v-<version>/gradle-<version>`
(`/root/.vfox/cache/gradle/v-9.0.0/gradle-9.0.0` in the E2E tests). An IDE or a
build tool that wants a Gradle installation directory and should follow your
global choice can point at the first. `~/.vfox` is the default `$VFOX_HOME`. See
vfox's [configuration](https://vfox.dev/guides/configuration.html) for where the
releases and the links go when it is set, and for `storage.sdkPath`.

## Reporting a problem

Open an issue at [version-fox/vfox-gradle](https://github.com/version-fox/vfox-gradle/issues)
with the output of `vfox --version` and `vfox info gradle`, the operating system
and CPU, the command, and everything it printed. `vfox --debug <command>` prints
more.
