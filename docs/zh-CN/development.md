# 开发

[中文](development.md) | [English](../development.md)

## 目录结构

```text
metadata.lua                    插件名、版本和提示
hooks/available.lua             vfox search：services.gradle.org/versions/all 里的正式版本
hooks/pre_install.lua           vfox install：zip（或镜像）的地址、它的 SHA-256 和 User-Agent
hooks/env_keys.lua              GRADLE_HOME 和 PATH
hooks/pre_use.lua               什么也不做，由 vfox 把输入的内容和已安装的版本匹配
hooks/post_install.lua          什么也不做
hooks/detect.lua                vfox link --detect：vfox 没有装过的 Gradle 安装
hooks/fingerprint.lua           安装包里的 launcher jar，供 drift 检查
hooks/parse_legacy_file.lua     wrapper 项目或 .sdkmanrc 指定的 Gradle
lib/util.lua                    两个地址、版本比较、下载用的请求头和 Detect 的辅助函数
tests/*_test.lua                离线的钩子测试，由 vfox plugin test 运行
tests/fixtures/versions.json    services.gradle.org/versions/all 的一份节选，Available 的测试会读取它
tests/e2e/                      容器测试，见 e2e.md
Injection.lua                   vfox 注入内容的类型提示，从不加载
README.md, docs/                文档；README_CN.md 和 docs/zh-CN/ 是中文版
.devcontainer/                  Linux 开发容器，见 e2e.md
.github/workflows/              test、lint、license、e2e 和 publish
opencode.jsonc                  让 OpenCode 代理会话在本仓库里不经询问就能执行 git push、gh pr create 和 gh pr comment
```

vfox 加载 `metadata.lua`，命令需要时调用相应的钩子，并向钩子提供全局变量 `PLUGIN` 和 `RUNTIME`（`osType`、`archType`、`version`）以及模块 `http` 和 `json`。`osType` 和 `archType` 就是 vfox 二进制的 Go `GOOS` 和 `GOARCH`。`lib/util.lua` 用 `require("util")` 加载。

## 一条命令会调用什么

| 你执行 | 调用的钩子 |
| --- | --- |
| `vfox search gradle` | `Available` |
| `vfox install gradle@8.7` | `PreInstall` 返回地址、摘要和 User-Agent。vfox 下载、校验并解压，然后调用 `PostInstall` |
| `vfox install gradle@latest` | vfox 调用 `Available`，取它的第一项，然后同上 |
| `vfox use gradle@8.7` | `PreUse` 什么也不返回，由 vfox 把名字和已安装的版本匹配。`EnvKeys` 提供变量 |
| `vfox uninstall gradle@8.7` | 无，名字必须写全 |
| `vfox link --detect gradle` | `Detect` 列出 vfox 没有装过的 Gradle 安装，vfox 把找到的链接进来 |
| `vfox install`／`vfox link`，以及之后的 `vfox use`、`vfox doctor` | `Fingerprint` 在安装或链接后记下 launcher jar，之后的命令在它变化时警告 |
| wrapper 或 SDKMAN! 项目里的项目版本 | 没有在 `.vfox.toml` 里写 Gradle 时，`ParseLegacyFile` 读取 wrapper 的 `distributionUrl`，读不到版本时读 `.sdkmanrc` |

几个花了不少时间才弄清楚的约定：

- `PreInstall` 返回 `version`、`url`、`sha256` 和 `headers`。`version` 是安装后的名字，钩子按输入原样返回它。摘要那个键的名字就是算法，vfox 用这个算法对下载的文件求哈希，再把十六进制摘要和拿到的文本原样比较：小写，前后什么也没有，否则无论下载的内容如何，安装都会因 `Checksum error` 失败。所以钩子要从读到的文件里把摘要取出来（镜像可能是按 `sha256sum` 的格式写的），并转成小写。
- 下载由 vfox 发起。自 1.1.1 起，下载默认使用与钩子请求相同的 `User-Agent`，也可以通过 `headers` 覆盖。1.1.0 及更早版本默认使用 `Go-http-client/1.1`，一些镜像会对它回应 HTTP 403。钩子通过 `util:download_headers()` 显式设置 vfox 的用户代理，以兼容旧版本。
- 没有摘要时 vfox 只是警告（`Checksum is not provided`），然后继续下载，而且它只会拿钩子给它的摘要去校验下载。所以镜像对 `.sha256` 回应 404（没有这类文件的镜像就是这样）时，钩子会向 services.gradle.org 要同一个版本的摘要，vfox 再用它校验镜像上的 zip。腾讯云的镜像没有 8.7 和 9.8.2 的 `.sha256`，用 0.1.1 版装它们都以那条警告收场。只有这一步也落空时，钩子才不给摘要：被问的服务器是镜像，而需要镜像的网络可能挡住了 services.gradle.org，这不是停下安装的理由。对镜像本身，钩子在 200 和 404 以外的状态码、以及没有摘要的 200 时报错，并且不会改去问 services.gradle.org。0.1.1 版对这些状态码什么也不返回，vfox 就只打印 `no installable runtime provided`。
- `latest` 不由插件处理：vfox 核心取 `Available` 的第一项（`Using latest version: 9.8.2`），所以 `lib/util.lua` 给列表排的顺序，就是 `latest` 的含义。vfox 把 `Available` 的结果缓存 12 小时（`vfox config cache.availableHookDuration`）。
- 回应里没有任何正式版本时（比如门户网站的页面，或者结构变了的列表），`Available` 会报错。如果钩子返回空列表，vfox 会像缓存其他结果一样把它缓存 12 小时，`search` 和 `latest` 在缓存过期之前什么也找不到；钩子失败时 vfox 则什么也不缓存（vfox 1.1.0）。
- `PreUse` 什么也不返回，由 vfox 自己把输入的内容和已安装的版本匹配，按版本号的开头匹配：`gradle@8` 选中已安装的最新 8.x，`gradle@8.1` 选不中 8.14。
- `EnvKeys` 拿到的 `ctx.path` 取决于 `vfox use` 的作用域：`--session`（默认）是 `~/.vfox/tmp/<shell>/gradle`，`--global` 是 `~/.vfox/sdks/gradle`，`--project` 是 `<项目>/.vfox/sdks/gradle`。每个作用域里，vfox 都让这个链接指向该作用域正在使用的版本，所以同一个作用域里无论选中哪个版本，`GRADLE_HOME` 的值都一样；不同作用域之间则不同。它设置 `GRADLE_HOME` 和 `PATH`，没有 `JAVA_HOME` 之类的东西。
- zip 里只有一个目录 `gradle-<版本>`，vfox 自己能找到它：`PostInstall` 无事可做。`bin/gradle` 的可执行权限在解压后依然保留。
- vfox 会在钩子看到用户输入之前，去掉开头的 `v`。

## 镜像

`VFOX_GRADLE_MIRRORS` 在 `PreInstall` 里用 `os.getenv` 读取，值末尾的斜杠会被去掉。没有设置时，地址是 `util.DownloadInfoUrl`。校验和从同一个地址加 `.sha256` 读取，镜像回应 404 时，钩子会再向 `util.DownloadInfoUrl` 要一次，所以镜像可以只提供 zip。`Available` 从不使用镜像。[mirror.md](mirror.md) 是从用户角度写的说明。

## vfox 1.1.0 的钩子，以及 wrapper 文件

- `hooks/detect.lua` 报告 vfox 没有装过的 Gradle 安装，给 `vfox link --detect gradle` 用：SDKMAN!、Homebrew、mise 和 asdf 的候选目录（mise 只取非链接的目录，`installs/gradle` 里版本目录本身不是安装目录时再往下找一层；Homebrew 的 keg 取其中的 `libexec`）、系统和手动安装（`/usr/share/gradle`、`/usr/share/java/gradle`、`/opt`、`/opt/gradle`、`/usr/local`、`/usr/local/gradle`、`/opt/local/share/java/gradle`、`/snap/gradle/current/opt/gradle`、`GRADLE_HOME`、`C:\Gradle`、Scoop（用户目录里的应用由 `SCOOP`、Scoop 的 `root_path` 或 `~\scoop` 决定，全局目录由 `SCOOP_GLOBAL`、Scoop 的 `global_path` 或 `%ProgramData%\scoop` 决定）、Chocolatey、WinGet 的包目录），以及 Gradle wrapper 下载好的发行包（`wrapper/dists`，只收录带 `.zip.ok` 的完整下载）。每一项都是 `EnvKeys` 要的目录（`GRADLE_HOME`），名字和 `vfox search` 的一致（“8.7”“9.8.2”），并用 note 写明是在哪里找到的。版本号从目录名（“gradle-8.7”“8.7”“gradle-9.5.1-bin”）来，目录名里没有就从 `lib/gradle-launcher-<版本>.jar` 来。重复的版本只保留第一个，vfox 会跳过已经装过或链接过的。Windows 上每个路径都用双引号交给 `cmd`，含 `%`、双引号或控制字符的路径不列出（GHSA-c5q7-hrr6-gvrm）。
- `metadata.lua` 里的 `PLUGIN.shadowHints` 告诉 vfox：另一个 `gradle` 盖住选中的版本时该说什么。发现被盖住是 vfox 对每个插件都做的事，`PreUse` 里不需要去扫 `PATH`。见[troubleshooting.md](troubleshooting.md#另一个-gradle-盖住了-vfox-选中的版本)。
- `hooks/fingerprint.lua` 在安装或链接后记下安装的 launcher jar：`lib/gradle-launcher.properties` 里指定的那个（`jarFile=gradle-launcher-9.8.2.jar`，9.4.0 起），文件不存在时（9.4.0 之前的版本）则是 `lib/gradle-launcher-<版本>.jar`。`vfox use` 和 `vfox doctor` 会再读一次，安装包在原地被换掉或损坏时警告，用 `vfox install --reinstall` 恢复。只有这个 jar 能打开时才记录事实，所以 jar 被删掉会报告为无法读取（unreadable）。发行包自己不会改变，所以这只会在安装目录被换掉或损坏时触发；链接进来的 SDK 变了只是提示（info），因为 vfox 并不拥有它。只读一个小文件，不起进程，不走网络。
- `hooks/parse_legacy_file.lua` 读取 wrapper 项目固定下来的 Gradle：`gradle/wrapper/gradle-wrapper.properties` 里的 `distributionUrl`，在 `PLUGIN.legacyFilenames` 里声明。wrapper 固定的是某一个确切版本，所以不管解析策略是什么，都原样返回：装过就选中它。自 vfox 1.1.1 起，对于固定 7.1 但未安装该版本的 wrapper，`vfox current gradle` 报告 `no current version of gradle (7.1 in project scope, not installed)`。1.1.0 及更早版本的 `vfox current gradle` 忽略 wrapper，只显示 `vfox use` 选中的版本。已发布版本的 `vfox doctor` 仍不报告缺失的 wrapper 版本。`-all` 发行包取同样的版本号。文件只从当前目录读取，`.vfox.toml` 里写的版本优先。见 [versions.md](versions.md#wrapper-项目)。它也读取 SDKMAN! 的 `.sdkmanrc`，在 `legacyFilenames` 里排在 wrapper 文件之后：vfox 取第一个给出版本的文件。以最后一个带值的 `gradle=` 行为准，注释和空白按 SDKMAN! 的做法去掉。见 [versions.md](versions.md#sdkman-项目)。
- Foojay toolchain 插件下载的是 JDK，不是 Gradle，和本插件也没有关系。见 [java-toolchains.md](java-toolchains.md)。
- 不发行 Gradle 的管理器不需要任何适配：比如 nvm 只管 Node.js。

`PLUGIN.minRuntimeVersion` 保持 0.3.0：旧版 vfox 从不加载自己不认识的钩子文件，也跳过元数据里不认识的字段。

## 测试

钩子测试在 `vfox plugin test` 下离线运行，vfox 1.0.13 及更高版本才有这个命令。它会找出每个 `tests/**/*_test.lua`，每个文件在各自的虚拟机里运行，所以新增测试文件不需要在任何地方登记：

```bash
vfox plugin test .
vfox plugin test . --file tests/pre_install_test.lua
```

请在仓库根目录运行。Test Plugin 工作流安装的是 `.github/workflows/test.yml` 里固定的版本，开发容器带的也是同一个。

测试文件只调用一次 `vfox.test` 的 `test.load()`，并通过它返回的对象调用真正的钩子，比如 `plugin:PreInstall({ version = "8.7" })`。`test.load` 接受平台（`os`、`arch`）、环境变量（`env`）和一个回答所有 HTTP 请求的函数（`http`）。之后就可以 require `lib` 里的模块。见 vfox 的[测试和调试插件](https://vfox.dev/zh-hans/plugins/create/testing.html)。钩子的上下文和返回值都会经过 vfox 的解码，所以在 vfox 要求返回 table 的地方返回了字符串的钩子，会让测试失败。

- `available_test.lua` 读取 `tests/fixtures/versions.json`，检查得到的列表：所有正式版本都在，也没有其他构建；尽管服务按日期排列，结果仍从新到旧；只向 services.gradle.org 发一次请求。它还覆盖两条错误：状态码不是 200 或者请求失败时的那一条，以及回应里没有任何正式版本时的那一条。
- `pre_install_test.lua` 用一张按地址索引的表来回答校验和请求，并按顺序断言钩子请求了哪些地址。它覆盖有镜像和没有镜像时的地址、User-Agent、摘要文件的各种写法，以及请求的每一种结果：200、404、其他状态码和网络失败。对镜像的 404，它还覆盖 services.gradle.org 随后可能给出的各种回应，以及镜像的其他失败不会走到这一步。
- `env_keys_test.lua` 和 `util_test.lua` 覆盖 `EnvKeys` 和版本比较。
- `detect_test.lua` 覆盖 `Detect` 的版本解析和扫描起点（`util:parse_version_from_dirname`、`util:parse_version_from_launcher`、`util:is_valid_version_name`、`util:detect_roots`），再用一台假机器实际运行 `Detect`（SDKMAN! 的链接、mise 的真实目录（链接不算版本）、Homebrew 的 libexec、asdf、`/opt` 和 `/opt/gradle`、目录名里没有版本的系统安装、`GRADLE_HOME`，以及一个完整和一个没下完的 wrapper 下载）。`detect_windows_test.lua` 用 `os = "windows"` 运行它，检查交给 `io.popen` 的每一条命令：路径都带双引号，含 `%` 的路径不出现，lib 用 `dir /b` 列出，mise 用 `dir /b /ad-l`，以及 Scoop、Chocolatey 和 `GRADLE_HOME` 的根。它在 `test.load()` 之后再桩掉 `io.popen` 和 `io.open`，所以加载插件本身读的还是真实文件。核心认识 `Detect` 钩子时（vfox 1.1.0+）走测试代理调用它，不认识时直接加载 `hooks/detect.lua`，所以这个文件在 1.0.13 和 1.1.0 上都能过。
- `fingerprint_test.lua` 和 `parse_legacy_file_test.lua` 用同样的方式覆盖新增的两个钩子：桩掉 `io.open`、代理或直接加载二选一，以及用临时文件构造 wrapper properties 的各种 legacy 场景（`-bin` 和 `-all`、转义和未转义的地址、镜像、候选版、Windows 换行，以及没有地址的文件）。Test Plugin 工作流和开发容器固定的都是 vfox 1.1.0（带来了 `Detect` 和 `Fingerprint` 钩子）。`parse_legacy_file_test.lua` 还覆盖 `.sdkmanrc` 以及两个文件谁优先，该工作流的 `version-files` 任务让它在 macOS 和 Windows 上也运行。
- `fingerprint_test.lua` 还覆盖 9.4.0 之前的版本（jar 由版本名决定），以及被删掉的 jar（不记录任何东西）。`metadata_test.lua` 检查每个版本管理器的路径会得到哪条盖住提示：vfox 会打印所有匹配的提示。

测试看不到所在机器的环境：`os.getenv` 对 `VFOX_GRADLE_MIRRORS` 的回答来自 `pre_install_test.lua` 里的一张表，它为每个用例设置镜像，所以你自己 Shell 里的镜像不会影响测试。gopher-lua 1.1.1 会丢失被闭包在 `pcall` 之后赋值的 `local x = nil`：外层作用域读到的仍是 `nil`。这就是 HTTP 函数读取的状态保存在表字段里的原因。

想用真实的服务器调用某一个钩子，vfox 1.0.13 及更高版本有 `vfox plugin run`。它不会注册插件，`--os` 和 `--arch` 可以代表另一个平台，`--offline` 会拒绝 HTTP，`VFOX_GRADLE_MIRRORS` 同样生效，所以如果你的 Shell 里设置了它，请先取消设置：

```bash
vfox plugin run . Available --json
vfox plugin run . PreInstall --input '{"version":"8.7"}' --json
vfox plugin run . EnvKeys --input '{"path":"C:\\vfox\\gradle-8.7"}' --os windows --arch amd64 --json
```

`vfox --debug <命令>` 会显示 vfox 对钩子做了什么，被它吞掉的错误就靠这个找出来。

容器测试、lint 和许可证头见 [e2e.md](e2e.md#本地检查)。Lua 用 StyLua 格式化（`stylua.toml`：4 个空格，120 列），用 LuaLS 在 `Warning` 级别检查（`.luarc.json` 声明了 `PLUGIN` 和 `RUNTIME`），工作流用 actionlint 检查。源文件（Lua、Go、YAML、TOML、PowerShell 和 Dockerfile）带许可证头，Markdown 和 JSON 不带。

## 更新夹具

`tests/fixtures/versions.json` 是在线列表中几个条目的副本，见[它的 README](../../tests/fixtures/README.md)。版本服务改了列表的结构之后，容器测试会暴露出来，因为它们针对真实的列表运行 `vfox search gradle`。请把这些条目换成新结构的条目，并同时修改 `Available` 和测试。

## 已知的缺口

- `Available` 依赖 `https://services.gradle.org/versions/all`：读不到它时，搜索和 `latest` 都会失败，设置了镜像也一样。这份列表包含每一个构建，2026-12-01 时 JSON 约 436 KB（gzip 压缩后 53 KB），钩子每次请求整份列表。它只保留标记为 `final` 的条目，所以列表里的候选版本不会被列出。
- 只安装 binary-only 发行包（`-bin`），不安装 complete 版本（`-all`）。快照和每夜构建由 Gradle 放在 `distributions-snapshots` 下，装不上。
- 有 `.sha256` 的镜像，摘要和 zip 来自同一台服务器，所以它防的是下载损坏，防不住镜像同时提供一对互相吻合的文件。没有 `.sha256` 的镜像则由 services.gradle.org 的摘要来约束，更严格。镜像有 `.sha256` 时不会去问 services.gradle.org：先问它，就会让每个镜像都受它约束，也会让那些因为它太慢或被挡住才用镜像的网络依赖它。
- vfox 1.1.0 及更高版本要求归档下载返回 HTTP 200。1.0.13 及更早版本会拒绝 404，却可能把其他错误响应（例如 403 的 HTML 页面）当作压缩包保存，随后报告 `Checksum error`（[vfox#746](https://github.com/version-fox/vfox/issues/746)）。
- 容器测试覆盖 Linux 和 Windows 容器，包括 amd64 和 arm64。macOS 没有对应的任务，Windows 套件也没有包含用到镜像替身的检查，见 [e2e.md](e2e.md#套件没有覆盖什么)。

## 发布

维护者在默认分支上从 **Actions → Plugin → Run workflow** 发布，输入不带 `v` 前缀的稳定版插件版本号。共用的工作流 [plugin-manifest-action](https://github.com/version-fox/plugin-manifest-action) 会更新 `metadata.lua`，创建版本提交和标签，并在本仓库发布 ZIP 和清单。不需要本地打标签，也不需要额外的发布令牌。拉取请求只运行检查，PR 标题不再触发发布。

推送版本标签同样会发布，前提是 `PLUGIN.version` 已经与标签一致。如果发布失败，重新运行最初失败的那个作业即可继续。工作流跟随共用的 `@v1` 发布工具，更新这个工具不会发布本插件。共用工作流的文档里有包的约定和首次启用的要求。之后，[vfox-plugins](https://github.com/version-fox/vfox-plugins) 里的 `plugins/gradle.json` 会显示 `vfox add gradle` 提供的版本。

### 发布之后

`main` 比最新发布版更新期间，文档用“未发布”（英文是“Unreleased”）标记新的内容：条目放在 [changes.md](changes.md) 顶部的“未发布”标题下；描述新行为的页面加一条以“未发布：X.Y.Z 版”开头的说明，写明最新发布版的行为；README 里有一段解释这个标记，并指向 [changes.md](changes.md) 和 [install-from-source.md](install-from-source.md)。发布之后，把 [changes.md](changes.md) 里的条目移到新版本下面，写上发布日期，并把这些说明和 README 里的那一段去掉，两种语言都要处理：`grep -rn -i -e unreleased -e 未发布 docs README*`（本节里的命中要保留）。还要搜索上一个发布版的版本号：有几句话拿它做了对比，却没有写“未发布”，有的连版本号也没写（“在这之前”“以前”），还有几处指向即将删掉的说明，比如“见上文”。

## 编写文档

英文页面在 `docs/`，中文页面在 `docs/zh-CN/`，文件名相同（中文 README 是 `README_CN.md`），每个页面开头都有指向另一种语言的链接。新页面要加进两个 README 的文档列表。引用数据的页面会写明取数据的日期（镜像列表、版本数量、一次下载的重定向），没有任何东西会检查它们。CI 不检查 Markdown，所以你加的命令都要自己运行，页面里的输出就是它们打印的内容。插件的改动让某个页面不再正确时，在同一个拉取请求里同时修改这个页面和它的译文。中文页面里指向 `page.md#标题` 的链接用的是中文页面的标题，它的地址和英文页面的不一样。
