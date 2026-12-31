# Development

[中文](zh-CN/development.md) | [English](development.md)

## Layout

```text
metadata.lua                    plugin name, version and notes
hooks/available.lua             vfox search: the final releases of services.gradle.org/versions/all
hooks/pre_install.lua           vfox install: the URL of the zip (or of a mirror), its SHA-256 and the User-Agent
hooks/env_keys.lua              GRADLE_HOME and PATH
hooks/pre_use.lua               does nothing, vfox matches what was typed against the installed releases
hooks/post_install.lua          does nothing
hooks/detect.lua                vfox link --detect: Gradle installations vfox did not install
hooks/fingerprint.lua           the launcher jar of an install, for the drift check
hooks/parse_legacy_file.lua     the Gradle a wrapper project or a .sdkmanrc names
lib/util.lua                    the two URLs, the comparison of versions, the headers of a download, and the Detect helpers
tests/*_test.lua                offline hook tests, run by vfox plugin test
tests/fixtures/versions.json    a saved excerpt of services.gradle.org/versions/all, read by the test of Available
tests/e2e/                      container tests, see e2e.md
Injection.lua                   type hints for what vfox injects, never loaded
README.md, docs/                the documentation; README_CN.md and docs/zh-CN/ are the Chinese version
.devcontainer/                  Linux development container, see e2e.md
.github/workflows/              test, lint, license, e2e and publish
opencode.jsonc                  lets OpenCode agent sessions in this repository run git push, gh pr create and gh pr comment without asking
```

vfox loads `metadata.lua`, calls a hook when a command needs it, and puts `PLUGIN`
and `RUNTIME` (`osType`, `archType`, `version`) in scope, and the modules `http`
and `json`. `osType` and `archType` are Go's `GOOS` and `GOARCH` of the vfox
binary. `lib/util.lua` is loaded with `require("util")`.

## What runs for a command

| You run | Hooks |
| --- | --- |
| `vfox search gradle` | `Available` |
| `vfox install gradle@8.7` | `PreInstall` returns the URL, the digest and the User-Agent. vfox downloads, verifies and unpacks, then calls `PostInstall` |
| `vfox install gradle@latest` | vfox calls `Available` and takes its first entry, then goes on as above |
| `vfox use gradle@8.7` | `PreUse` returns nothing and vfox matches the name against the installed releases. `EnvKeys` provides the variables |
| `vfox uninstall gradle@8.7` | none, the name has to be exact |
| `vfox link --detect gradle` | `Detect` lists the Gradle installations vfox did not install, and vfox links what it finds |
| `vfox install`, `vfox link`, then `vfox use` and `vfox doctor` | `Fingerprint` records the launcher jar after an install or link, and the later commands warn when it changed |
| project versions in a wrapper or SDKMAN! project | `ParseLegacyFile` reads the wrapper's `distributionUrl`, or else `.sdkmanrc`, unless `.vfox.toml` names a Gradle |

A few contracts that cost time to find:

- `PreInstall` returns `version`, `url`, `sha256` and `headers`. `version` is the
  name of the install, and the hook returns it as typed. The key of the digest names
  the algorithm, and vfox hashes the download with it and compares the hex digest
  with the text it was given, as it stands: lower case, with nothing around it, or
  the install fails with `Checksum error` whatever the download is. So the hook
  takes the digest out of the file it read, which a mirror may have written in the
  format of `sha256sum`, and lower-cases it.
- vfox makes the download itself. Starting with 1.1.1 it sends the same
  `User-Agent` as hook requests unless `headers` overrides it. Versions through
  1.1.0 fall back to `Go-http-client/1.1`, which some mirrors reject with HTTP
  403. The hook sets the vfox user agent explicitly through
  `util:download_headers()` for compatibility with those older versions.
- Without a digest vfox only warns (`Checksum is not provided`) and goes on to
  download, and it verifies a download only against a digest the hook gave it. So
  where a mirror answers 404 for the `.sha256`, which one with no such files does,
  the hook asks services.gradle.org for the digest of the same release, and vfox
  verifies the mirror's zip against that. Tencent Cloud's mirror has no `.sha256` for
  8.7 or 9.8.2, and with release 0.1.1 an install of either ended in the warning. The
  hook leaves the digest out only where that fails too: the mirror was the server
  asked for, and a network that needs one may block services.gradle.org, so it is no
  reason to stop. For the mirror itself the hook fails for any status but 200 and 404,
  and for a 200 that holds no digest, and does not ask services.gradle.org in its
  place. Release 0.1.1 returned nothing for those statuses, and vfox printed `no
  installable runtime provided`.
- `latest` is not handled by the plugin: vfox core takes the first entry of
  `Available` (`Using latest version: 9.8.2`), so the order that `lib/util.lua`
  gives the list is what `latest` means. vfox keeps the result of `Available` for 12
  hours (`vfox config cache.availableHookDuration`).
- `Available` raises where the answer names no final release, such as the page of a
  portal, or a list in another shape. An empty list that the hook returned would be kept
  for 12 hours as any other, and `search` and `latest` would find nothing until it
  expired. vfox keeps nothing for a hook that fails (vfox 1.1.0).
- `PreUse` returns nothing, and vfox matches what was typed against the installed
  releases itself, by the start of a number: `gradle@8` selects the newest 8.x
  installed, and `gradle@8.1` does not select 8.14.
- `EnvKeys` gets `ctx.path`, the link that vfox keeps pointed at the release in use
  for the scope of `vfox use`: `~/.vfox/tmp/<shell>/gradle` for `--session` (the
  default), `~/.vfox/sdks/gradle` for `--global`, and `<project>/.vfox/sdks/gradle`
  for `--project`. Within one scope `GRADLE_HOME` has the same value whichever
  release is selected; across scopes it does not. It sets `GRADLE_HOME` and `PATH`,
  nothing like `JAVA_HOME`.
- The zip holds one directory, `gradle-<version>`, and vfox finds it by itself:
  `PostInstall` has nothing to do. `bin/gradle` keeps its execute bit through the
  unpacking.
- vfox removes a leading `v` from what the user types before the hooks see it.

## The mirror

`VFOX_GRADLE_MIRRORS` is read in `PreInstall` with `os.getenv`, with slashes at the
end of the value left out. Without it the URL is `util.DownloadInfoUrl`. The
checksum is asked for at the same URL and `.sha256`, and where the mirror answers 404
the hook asks `util.DownloadInfoUrl` for it once more, so a mirror may serve the zips
alone. `Available` never uses the mirror. [mirror.md](mirror.md) is the user's side of
it.

## vfox 1.1.0 hooks, and the wrapper file

- `hooks/detect.lua` reports the Gradle installations vfox did not install, for
  `vfox link --detect gradle`: SDKMAN!, Homebrew, mise and asdf candidates (mise's
  directories that are not links, and one level deeper where the version directory
  is not the home itself; a Homebrew keg's `libexec`), system and manual installs
  (`/usr/share/gradle`, `/usr/share/java/gradle`, `/opt`, `/opt/gradle`, `/usr/local`,
  `/usr/local/gradle`, `/opt/local/share/java/gradle`, `/snap/gradle/current/opt/gradle`,
  `GRADLE_HOME`, `C:\Gradle`, Scoop's apps in the user root (`SCOOP`, else Scoop's
  `root_path`, else `~\scoop`) and in the global one (`SCOOP_GLOBAL`, else
  `global_path`, else `%ProgramData%\scoop`),
  Chocolatey and WinGet packages), and the
  distributions a Gradle wrapper downloaded (`wrapper/dists`, only finished ones
  with `.zip.ok`). Each entry is the directory `EnvKeys` expects (`GRADLE_HOME`),
  named as `vfox search` names it ("8.7", "9.8.2"), with a note saying where it was
  found. The version comes from the directory name ("gradle-8.7", "8.7",
  "gradle-9.5.1-bin") or, where the name carries none, from
  `lib/gradle-launcher-<version>.jar`. Duplicates collapse to the first hit, and
  vfox skips what is already installed or linked. On Windows every path goes to
  `cmd` in double quotes, and a path with `%`, a double quote or a control character is not listed
  (GHSA-c5q7-hrr6-gvrm).
- `PLUGIN.shadowHints` in `metadata.lua` tells vfox what to say when another
  `gradle` shadows the selected one. Detecting the shadowing is done by vfox for
  every plugin; there is no `PATH` scan in `PreUse`. See
  [troubleshooting.md](troubleshooting.md#another-gradle-shadows-the-one-vfox-selected).
- `hooks/fingerprint.lua` records the launcher jar of an install right after an
  install or a link: the one `lib/gradle-launcher.properties` names
  (`jarFile=gradle-launcher-9.8.2.jar`, from 9.4.0 on), or
  `lib/gradle-launcher-<version>.jar` where the file does not exist (releases
  before 9.4.0). `vfox use` and `vfox doctor` read it again and warn when the
  install changed in place, with `vfox install --reinstall` as the way out. Facts
  are returned only while that jar can be opened, so a deleted jar shows as an
  unreadable launcher. The distribution never changes itself, so this only fires
  on a swapped or damaged install; a linked SDK that changed is an info notice,
  since vfox does not own it. One small file read, no processes, no network.
- `hooks/parse_legacy_file.lua` reads the Gradle a wrapper project pins: the
  `distributionUrl` in `gradle/wrapper/gradle-wrapper.properties`, declared in
  `PLUGIN.legacyFilenames`. The wrapper pins one exact release, so it is
  returned as is whatever the resolution strategy: vfox selects it when
  installed. Starting with vfox 1.1.1, `vfox current gradle` reports a missing
  pinned release as `no current version of gradle (7.1 in project scope, not installed)`
  for a wrapper pinning 7.1. Through 1.1.0, `vfox current gradle` ignores the wrapper
  and shows only the release selected by `vfox use`. Released `vfox doctor` still
  does not mention the missing wrapper release. A `-all` distribution
  takes the same version. The file is read from the current directory only, and
  a version named in `.vfox.toml` wins. See [versions.md](versions.md#wrapper-projects).
  The hook also reads SDKMAN!'s `.sdkmanrc`, listed after the wrapper file in
  `legacyFilenames`: vfox takes the first file that yields a version. The last
  `gradle=` line with a value counts, with comments and whitespace dropped as
  SDKMAN! does. See [versions.md](versions.md#sdkman-projects).
- The Foojay toolchain plugin downloads JDKs, not Gradle, and takes no part in
  this plugin either. See [java-toolchains.md](java-toolchains.md).
- Managers that do not distribute Gradle need nothing here: nvm, for example,
  manages Node.js only.

`PLUGIN.minRuntimeVersion` stays at 0.3.0: older vfox never loads a hook file it
does not know and skips metadata fields it does not know.

## Tests

The hook tests run offline under `vfox plugin test`, which vfox 1.0.13 and later
has. It finds every `tests/**/*_test.lua` and runs each file in a VM of its own, so
a new test file needs no entry anywhere:

```bash
vfox plugin test .
vfox plugin test . --file tests/pre_install_test.lua
```

Run it from the repository root. The Test Plugin workflow installs the release
pinned in `.github/workflows/test.yml`, and the dev container carries the same one.

A test file calls `test.load()` from `vfox.test` once, and calls the real hooks
through what it returns, as in `plugin:PreInstall({ version = "8.7" })`. `test.load`
takes the platform (`os`, `arch`), the environment variables (`env`) and a function
that answers every HTTP request (`http`). The modules in `lib` can be required
after it. See vfox's [Test and debug a plugin](https://vfox.dev/plugins/create/testing.html).
The context and the result of a hook go through the decoding vfox does, so a hook
that returns a bare string where vfox wants a table fails the test.

- `available_test.lua` reads `tests/fixtures/versions.json` and checks the list
  that comes out: every final release and no other build, newest first although the
  service lists them by date, and one request to services.gradle.org. It also covers
  the one error for a status that is not 200 and for a request that fails, and the
  other one for an answer that names no final release.
- `pre_install_test.lua` answers the request for the sum from a table of URLs, and
  asserts which URLs the hook asked for, in order. It covers the URL with and without a
  mirror, the User-Agent, the forms of the digest file, and every outcome of the
  request: 200, 404, any other status, and a failure of the network. For a mirror's
  404 it covers what services.gradle.org then answers, and that a mirror's other
  failures do not reach it.
- `env_keys_test.lua` and `util_test.lua` cover `EnvKeys` and the comparison of
  versions.
- `detect_test.lua` covers the version parsing and the roots of `Detect`
  (`util:parse_version_from_dirname`, `util:parse_version_from_launcher`,
  `util:is_valid_version_name`, `util:detect_roots`), then runs `Detect` itself
  against a faked machine: SDKMAN! with its links, mise's real directories (its
  links are not versions), Homebrew's libexec, asdf, `/opt` and `/opt/gradle`, a
  version-less system install, `GRADLE_HOME`, and a finished plus an unfinished
  wrapper download. `detect_windows_test.lua` runs it with `os = "windows"` and
  checks each command it hands to `io.popen`: a path in double quotes, no path with
  `%`, `dir /b` for lib, `dir /b /ad-l` for mise, and the Scoop, Chocolatey and
  `GRADLE_HOME` roots. It stubs
  `io.popen` and `io.open` after `test.load()`, so the plugin loading itself
  still reads the real files. Where the core knows the `Detect` hook (vfox
  1.1.0+) it calls it through the test proxy, otherwise it loads
  `hooks/detect.lua` directly, so the file passes on 1.0.13 and 1.1.0.
- `fingerprint_test.lua` and `parse_legacy_file_test.lua` cover the two new
  hooks the same way: stubbed `io.open` and call-through-proxy-or-direct-load,
  and temporary files with wrapper properties for the legacy cases (`-bin` and
  `-all`, escaped and unescaped URLs, mirrors, release candidates, Windows line
  endings, and files with no URL). The Test Plugin workflow and the dev
  container pin vfox 1.1.0, which brings the `Detect` and `Fingerprint` hooks.
  `parse_legacy_file_test.lua` also covers `.sdkmanrc` and which of the two files
  wins, and the `version-files` job of that workflow runs it on macOS and Windows
  too.
  `fingerprint_test.lua` also covers releases before 9.4.0, where the version names
  the jar, and a deleted jar, which records nothing. `metadata_test.lua` checks
  which shadow hint each manager's path gets, since vfox prints every hint that
  matches.

The tests do not see the environment of the machine: `os.getenv` answers for
`VFOX_GRADLE_MIRRORS` from a table in `pre_install_test.lua`, which sets the mirror
for each case, so a mirror in your own shell does not change them. gopher-lua 1.1.1
loses a `local x = nil` that a closure assigns after a `pcall`: the outer scope
still reads `nil`. That is why the state the HTTP function reads is kept in a table
field.

To call one hook against the real servers, vfox 1.0.13 and later has
`vfox plugin run`. It does not register the plugin, `--os` and `--arch` answer for
another platform, `--offline` rejects HTTP, and `VFOX_GRADLE_MIRRORS` applies, so
unset it first if your shell sets it:

```bash
vfox plugin run . Available --json
vfox plugin run . PreInstall --input '{"version":"8.7"}' --json
vfox plugin run . EnvKeys --input '{"path":"C:\\vfox\\gradle-8.7"}' --os windows --arch amd64 --json
```

`vfox --debug <command>` shows what vfox does with a hook, which is how to find an
error it swallows.

The container tests, lint and license headers are in [e2e.md](e2e.md#local-checks).
Lua is formatted with StyLua (`stylua.toml`: 4 spaces, 120 columns), checked by LuaLS
at `Warning` level (`.luarc.json` declares `PLUGIN` and `RUNTIME`), and the
workflows by actionlint. Source files (Lua, Go, YAML, TOML, PowerShell and the Dockerfiles)
carry the license header, Markdown and JSON do not.

## Refreshing the fixture

`tests/fixtures/versions.json` is a copy of entries of the live list, see
[its README](../tests/fixtures/README.md). When the service changes the shape of the
list, the container tests show it, because they run `vfox search gradle` against the
real one. Replace the entries with ones of the new shape, and change `Available` and
the test together.

## Known gaps

- `Available` depends on `https://services.gradle.org/versions/all`, and the search
  and `latest` fail where it cannot be read, with a mirror set too. The list holds every
  build, about 436 KB of JSON (53 KB with gzip) on 2026-12-01, and the hook asks for
  all of it. It keeps the entries marked `final`, so the release candidates in it are
  not listed.
- Only the binary-only distribution (`-bin`) is installed, not the complete one
  (`-all`). Snapshots and nightlies, which Gradle serves from `distributions-snapshots`,
  are out of reach.
- The digest of a mirror that has a `.sha256` comes from the same server as the zip,
  so it guards against a damaged download, not against a mirror that serves a pair
  that fits. A mirror with none is held to the digest of services.gradle.org, which is
  stricter, and services.gradle.org is not asked where the mirror has one: asking it
  first would hold every mirror to it, and need it on the networks that use a mirror
  because it is slow or blocked.
- vfox 1.1.0 and later require HTTP 200 for archive downloads. In 1.0.13 and older,
  vfox rejected 404 but could save the body of other error responses, such as a
  403 HTML page, and report `Checksum error`
  ([vfox#746](https://github.com/version-fox/vfox/issues/746)).
- The container tests cover Linux and Windows containers, amd64 and arm64. macOS has
  no job, and the Windows suite leaves out the checks that use the mirror stand-in, see
  [e2e.md](e2e.md#what-the-suite-leaves-out).

## Releasing

A maintainer publishes from **Actions → Plugin → Run workflow** on the default
branch, entering a stable plugin version without the `v` prefix. The shared
workflow, [plugin-manifest-action](https://github.com/version-fox/plugin-manifest-action),
updates `metadata.lua`, creates the version commit and the tag, and publishes the
ZIP and the manifest in this repository. No local tag or extra release token is
needed. Pull requests run the checks only; PR titles no longer trigger publication.

Pushing a version tag publishes too, when `PLUGIN.version` already matches the tag.
If publication fails, re-run the original failed job to resume it. The workflow
follows the shared `@v1` release tool, and updating the tool does not release this
plugin. The shared workflow's documentation has the package contract and the
requirements of a first rollout. Afterwards `plugins/gradle.json` in
[vfox-plugins](https://github.com/version-fox/vfox-plugins) shows the version that
`vfox add gradle` serves.

### After a release

While `main` is ahead of the last release, the documentation marks what is newer
with "Unreleased" ("未发布" in Chinese): the entries sit under an "Unreleased"
heading at the top of [changes.md](changes.md), a page that describes the new
behavior adds a remark that starts with "Unreleased: release X.Y.Z" and tells what
the last release does, and the README has a paragraph that explains the mark and
points at [changes.md](changes.md) and
[install-from-source.md](install-from-source.md). After a release, move the entries
in [changes.md](changes.md) under the new version, with its date, and take the
remarks and the README paragraph out, in both languages:
`grep -rn -i -e unreleased -e 未发布 docs README*` (the hits in this section stay).
Also search for the number of the previous release: a few sentences compare against
it without saying "Unreleased", some of them without the number ("before this", "used
to"), and a few point at a remark that is going out, such as "see above".

## Writing the docs

English pages are in `docs/`, the Chinese ones in `docs/zh-CN/` under the same names
(the Chinese README is `README_CN.md`), and each page starts with a link to the other
language. A new page goes into the Documentation list of both READMEs. Pages that
quote data give the day it was taken (the mirror list, the number of releases, the
redirects of a download), and nothing checks them. CI does not lint Markdown, so run
the commands you add, and the outputs in a page are the ones they printed. When a
change in the plugin makes a page wrong, change the page and its translation in the
same pull request. A link to `page.md#heading` in a Chinese page uses the heading of
the Chinese page, whose address is not the English one.
