# Versions and names

[中文](zh-CN/versions.md) | [English](versions.md)

## Writing a version

A version is the name of a Gradle release as `vfox search gradle` lists it. The
plugin puts it into the file name as it comes, `gradle-<version>-bin.zip`, and
downloads that, so a name that is not a release ends in a download that answers
404:

| You write | What happens |
| --- | --- |
| `gradle@8.7` | installs 8.7 |
| `gradle@8.14.3` | installs 8.14.3 |
| `gradle@9.0.0` | installs 9.0.0 |
| `gradle@v8.7` | vfox drops the `v`, and installs 8.7 |
| `gradle@latest` | vfox takes the first release `vfox search gradle` lists, the newest one: 9.9.3 on 2026-12-01 |
| `gradle@8` | `source file not found`: there is no release called 8 |
| `gradle@8.7.0` | `source file not found`: the release is called 8.7 |
| `gradle@` | `install requires specifying a version for gradle` |

Gradle writes the first release of a line without a third number up to 8.x
(`8.14`, `8.7`, `7.6`) and with it from 9.0.0 on (`9.0.0`, `9.1.0`). Both `8.14`
and `8.14.3` are releases, but `8.14.0` is not. Copy the name from the list.

## Searching

```bash
vfox search gradle
```

```text
Available versions:
 - 9.9.3
 - 9.9.2
 - 9.9.1
 ...
```

The plugin reads Gradle's version service,
[services.gradle.org/versions/all](https://services.gradle.org/versions/all), and
keeps the entries marked as final: 180 of 540, from 0.7 to 9.9.3 (2026-12-01). The
service lists them by date, so 8.14.8 and 8.14.7 sit between 9.9.2 and 9.9.1, and
the plugin sorts them by their numbers, newest first. A missing number counts as
zero: 8.14 and 8.14.0 would be equal. The first entry is what `latest` means.

An installed release is marked `(installed)`. In an interactive terminal the
search lets you pick a release and installs it. vfox keeps the result for 12
hours, so a release that Gradle published a minute ago may be missing:
`vfox config cache.availableHookDuration 0` turns the cache off. A search that
fails is not kept. The search does not go through a [mirror](mirror.md): the list
always comes from services.gradle.org.

## Release candidates

The search lists final releases only. The service has the release candidates,
milestones and nightly builds as well, and the plugin leaves them out. A release
candidate is not in the search and is never `latest`, but it installs by name,
while Gradle still serves it:

```bash
vfox install gradle@9.0.0-rc-1
```

That installed on 2026-11-03 and was verified against its checksum like any other
release. Snapshots and nightly builds are out of reach: Gradle serves them from
`distributions-snapshots`, and the plugin only knows `distributions`.

## Binary distribution only

The plugin installs `gradle-<version>-bin.zip`, the binary-only distribution.
Gradle also publishes a complete one with the sources and the documentation,
`gradle-<version>-all.zip`, which is not available.

## Installed names

The name of an install is the version: `vfox install gradle@latest` installs 9.9.3
under that name and not under `latest`. `vfox list gradle` shows the names, one
`->` line for each, in descending version order since vfox 1.1.1 (8.14 before
8.7). Through 1.1.0 it used descending text order (8.7 before 8.14).

`vfox uninstall` needs the whole name. Unlike `vfox use`, it takes no start of a
version: `vfox uninstall gradle@8` answers `gradle@8 is not installed` while 8.7
is installed.

## What `vfox use` selects

```bash
vfox use gradle@8.7              # the current shell
vfox use --project gradle@8.7    # the current directory
vfox use --global gradle@8.7     # every new shell
```

Unlike an install, `vfox use` takes the start of a version and looks among the
installed releases. With 8.7, 8.14, 8.14.3 and 9.0.0 installed (checked with vfox
1.0.13), `vfox use gradle@8` selects 8.14.3, the newest 8.x, `gradle@8.14` selects
8.14 and not 8.14.3, and `gradle@8.1` finds nothing: it is not the start of a
number of any of them. That is vfox's own matching. The plugin's `PreUse` hook
does nothing.

## Wrapper projects

A Gradle wrapper pins its release in `gradle/wrapper/gradle-wrapper.properties`
(`distributionUrl`). In a project directory with that file, `gradle` follows the
pinned release: with 8.7 and 9.8.2 installed, a wrapper naming 8.7 selects 8.7,
without any `vfox use`. A version named in `.vfox.toml` wins over the wrapper
file, and the file is read from the current directory only. The `-all`
distribution takes the same version (the plugin installs `-bin`); a release
candidate or snapshot URL is returned as is, and installing it may fail like a
manual install of a name that is not a release. `./gradlew` is unaffected: it
still downloads and runs its own Gradle.

Running the pinned release through the shell hook needs vfox 1.1.0 or later.
Starting with vfox 1.1.1, `vfox current gradle` also follows the wrapper. If
the pinned release is missing, it reports that version as uninstalled in project
scope. Through 1.1.0, `vfox current gradle` ignored the wrapper.
If the pinned release is missing, `gradle` still runs the release that `vfox use`
selected, and `vfox doctor` does not mention the missing one.

## SDKMAN! projects

A `.sdkmanrc` (`sdk env init`) names its Gradle in a line such as
`gradle=8.10.2`. `gradle` follows it where no wrapper file names a release: the
wrapper file wins when a project has both, and a version named in `.vfox.toml`
wins over the two. The file is read from the current directory only, the way
SDKMAN! reads it: `#` starts a comment, spaces are dropped and the last `gradle=`
line with a value counts. The value is returned as it is, so write the name that
`vfox search gradle` lists. The vfox versions above apply here too: 1.1.0 or
later for the shell hook, and 1.1.1 or later for `vfox current gradle`.
