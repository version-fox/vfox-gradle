# 问题排查

[中文](troubleshooting.md) | [English](../troubleshooting.md)

## 卸载仍有守护进程运行的 Gradle

未发布：0.1.5 版不会在卸载前停止 Gradle 守护进程。在 Windows 上，空闲的守护进程可能仍占用 jar 文件，导致卸载时报 `Access is denied`。使用 0.1.5 时，先运行 `vfox exec gradle@8.10 -- gradle --stop`（换成要卸载的版本），再重试卸载。

新的钩子会调用待卸载版本的 `gradle --stop`。请先等待正在运行的构建完成：此命令会停止**使用同一 Gradle 用户目录、版本号相同的所有守护进程**，包括由其他项目或其 Wrapper 启动的进程。其他版本不受影响。在 Windows 上，钩子会短暂等候列出的进程退出，然后再删除文件。如果没有可用的 JDK 或启动脚本，vfox 仍会尝试卸载。对于链接的安装，vfox 只移除链接，不会调用该钩子。 含 `%` 或 `!` 的 Windows 路径不会传给命令解释器；如有需要，请手动停止对应版本。

## 插件的提示

### `get release info failed.`

`vfox search gradle` 读不到 [services.gradle.org/versions/all](https://services.gradle.org/versions/all)：请求失败了，或者服务回应的不是 200。`gradle@latest` 需要同一份列表，这时 vfox 会在这条信息前面加上 `failed to get available versions`。见[网络](#网络)。搜索不经过镜像。

### `no release in <地址>`

版本列表的请求回应了 200，但回应里没有任何正式版本：它不是 Gradle 的列表（比如门户网站或防火墙的页面），或者列表的结构插件不认识。用 `curl` 打开这个地址看看。vfox 不缓存失败的搜索，所以下一次搜索会重新请求。

### `HTTP request error: Get "<地址>": ...`

请求 SHA-256 校验和时，还没得到回应就失败了；信息里的地址就是请求的地址：设置了 `VFOX_GRADLE_MIRRORS` 时，它是镜像的地址，见 [mirror.md](mirror.md#确认它生效了)。冒号后面是网络报告的原因。见[网络](#网络)。

### `checksum request failed: HTTP 567 from <地址>`

校验和请求得到了回应，但状态码既不是 200 也不是 404：信息里有状态码，也有地址。是镜像，或者挡在镜像前面的防火墙、门户网站拒绝了这个请求。可以用 `curl` 试这个地址，也可以取消设置 `VFOX_GRADLE_MIRRORS` 改用 services.gradle.org，或者换一个镜像，见 [mirror.md](mirror.md#检查过的镜像)。

### `no SHA-256 digest in <地址>`

校验和请求回应了 200，但回应的开头没有 64 位的十六进制摘要：可能是门户网站或防火墙的页面，也可能是被截断的文件。用 `curl` 打开这个地址看看。见 [mirror.md](mirror.md#镜像要提供什么)。

## vfox 的提示

### `no available version`

版本列表是空的时，vfox 打印这条信息，`vfox install gradle@latest` 以 `no available versions` 失败。0.1.3 版从页面 gradle.org/releases 读取版本；这个页面在 2026-11-14 到 2026-11-19 之间改版了，插件在上面一个版本也找不到，于是返回了空列表（见[变更记录](changes.md)）。0.1.4 版起，回应里没有任何正式版本时插件以 [`no release in <地址>`](#no-release-in-地址) 失败，不再返回空列表。写出确切版本号（比如 `gradle@9.9.3`）仍然可以安装。0.1.3 版保存下来的空列表，`vfox update gradle` 会和旧插件的文件一起删掉。

### `failed to download gradle@8.7.0 file, err:source file not found`

下载得到了 404：没有这个名字的版本。插件用你输入的版本原样去下载 `gradle-<版本>-bin.zip`，所以请对照 `vfox search gradle` 检查。常见的错误有两个：只写大版本号（`gradle@8`），以及写了 Gradle 不写的第三位（`gradle@8.7.0`，这个版本叫 `8.7`），见 [versions.md](versions.md#怎样写版本)。经由镜像时，镜像回应的 404 也会走到这里：它可能没有这个版本。

### `Checksum error, file: <路径>`

vfox 打印 `Checksum error, file: <路径>`，接着是 `checksum error` 和 `failed to install gradle`，并在解压之前就停了下来，所以什么也没有装上。下载的内容和插件交给 vfox 的 SHA-256 校验和对不上。最常见的原因是下载中断或在路上损坏：重试一次。如果经由镜像时总是这样，可能是镜像提供了错误的文件。vfox 1.0.13 及更早版本曾把 403 的 HTML 页面当作 zip 保存，导致这个错误（[vfox#746](https://github.com/version-fox/vfox/issues/746)）。从 1.1.0 起，下载收到 403 时会在校验前停止，并报告 `unexpected HTTP status 403 Forbidden for <url>`。取消设置 `VFOX_GRADLE_MIRRORS`，看看 services.gradle.org 能不能装上。

### `WARNING: Checksum is not provided, skip verify...`

插件没有给 vfox 校验和，所以 vfox 只能信任下载的内容。用镜像时，下面两件事同时发生了，见 [mirror.md](mirror.md#镜像要提供什么)：镜像对 `.sha256` 回应 404（没有这类文件的镜像就是这样），并且 services.gradle.org 也给不出这个版本的校验和。后者通常是因为网络挡住了 services.gradle.org，用 `curl -IL https://services.gradle.org/distributions/gradle-8.7-bin.zip.sha256` 可以看出来；版本不存在时也是这样。不用镜像时，只看后者。services.gradle.org 上每个版本都有校验和，vfox 打印的会是 `Verifying checksum <摘要>...`。

网络丢弃发往 services.gradle.org 的流量（而不是拒绝连接）时，安装要先等 vfox 的请求超时，之后才出现这条警告：默认是 30 秒，2026-11-04 用一个接受连接却从不回应的代理测得。`vfox config plugin.http.timeout 5s` 可以缩短它，对所有插件的请求都生效；用它之后，安装 1.12 大约少用了 20 秒。

### `install requires specifying a version for gradle`

`vfox install gradle@`，`@` 后面什么也没写。请写上版本，或者 `latest`。

### `gradle@8.7 is not installed`

`vfox uninstall` 只认已经安装的，而且要写全名字：`vfox list gradle` 会列出它们。`vfox use` 接受版本的开头，在已安装的版本里查找，但不接受不存在的数字：装着 8.14 时，`gradle@8.1` 什么也找不到。见 [versions.md](versions.md#vfox-use-会选中什么)。

### `vfox requires hook support. Please ensure vfox is properly initialized with 'vfox activate'`

`vfox use` 需要 vfox 已经挂载到你的 Shell。见 vfox 的[快速入门](https://vfox.dev/zh-hans/guides/quick-start.html)。

### 另一个 Gradle 盖住了 vfox 选中的版本

`vfox use` 之后，如果实际运行的 `gradle` 不是选中的版本（因为 `PATH` 更靠前的另一个可执行文件抢先），vfox 会发出警告，`vfox doctor` 也会以 `path.shadowed` 报告同样的问题。如果另一个 Gradle 来自版本管理器或包管理器，提示会给出它的命令：SDKMAN! 用 `sdk uninstall gradle <版本>`，Homebrew 用 `brew uninstall gradle`，mise 用 `mise uninstall gradle@<版本>`，asdf 用 `asdf uninstall gradle <版本>`，Chocolatey 用 `choco uninstall gradle`，Scoop 用 `scoop uninstall <应用>`。mise 和 asdf 把 Gradle 藏在 `shims/` 目录里，mise 激活后还会把 installs 目录放进 `PATH`。WinGet 的提示只说把所在的目录从 `PATH` 里拿掉：检查时 WinGet 的源里没有可以写进 `winget uninstall` 的 Gradle 包。`/opt`、`C:\Gradle` 之类地方的手动安装不会有提示。不论是哪种情况，都可以把那个目录从 `PATH` 里拿掉，或者按 vfox 打印的关于它在 `PATH` 中位置的提示去做，见 vfox 的 [path.mode](https://vfox.dev/zh-hans/guides/configuration.html#path-mode)。必须留在 vfox 前面的目录，可以列入 `path.preserve`。

## Gradle 的提示

### `ERROR: JAVA_HOME is not set and no 'java' command could be found in your PATH.`

`gradle` 运行在 JVM 上，却没有找到。请安装 JDK 并把它放进 `PATH`，或者设置 `JAVA_HOME`，见 README 里的 [Java](../../README_CN.md#java)。插件不会设置 `JAVA_HOME`。

### `Cannot find a Java installation on your machine (...) matching: {languageVersion=17, ...}. Toolchain download repositories have not been configured.`

构建要一个 Gradle 没有找到的 JDK，而且没有任何设置告诉 Gradle 去哪里下载。Gradle 不会去 vfox 的目录里找，所以 vfox 装的 JDK 除非你告诉 Gradle，否则找不到；`settings.gradle.kts` 里没有 Foojay 插件时，构建也无法自己下载。请加上这个插件，或者让 Gradle 用上那个 JDK，见 [java-toolchains.md](java-toolchains.md#gradle-不会去-vfox-的目录里找) 和 [java-toolchains.md](java-toolchains.md#让-gradle-用-vfox-装的-jdk)。

### `Class org.gradle.jvm.toolchain.JvmVendorSpec does not have member field '... IBM_SEMERU'`

构建固定使用了早于 1.0.0 的 Foojay 插件，而正在使用的 Gradle 是 9.x：运行过的是 9.8.2 配 0.10.0。把构建改用 1.0.0 或更高版本，见 [java-toolchains.md](java-toolchains.md#foojay-插件与-vfox-选中的-gradle)。

## 网络

插件从 `services.gradle.org` 读取版本列表和校验和，vfox 也从那里下载 zip。设置了 `VFOX_GRADLE_MIRRORS` 时，zip 和校验和来自镜像，镜像没有校验和的话，校验和仍从 `services.gradle.org` 读取；版本列表始终来自 `services.gradle.org`。对一个版本来说，它的文件地址会重定向：校验和重定向到 `downloads.gradle.org`，zip 重定向到 Gradle 在 `github.com` 上的发布，再由 `release-assets.githubusercontent.com` 提供（2026-11-03）。网络挡住其中任何一个主机，安装就会在需要它的那一步失败。想换一个下载地址，见 [mirror.md](mirror.md)。

vfox 自己的代理设置对插件的请求和下载都有效：

```bash
vfox config proxy.enable true
vfox config proxy.url http://127.0.0.1:7890
```

`proxy.enable` 为 `false` 时，通常的 `HTTP_PROXY`、`HTTPS_PROXY` 和 `NO_PROXY` 环境变量依然有效。只支持 `http` 和 `https` 代理。

## 看起来不对，其实没问题

- **`vfox search` 里没有你预期的版本。** vfox 会缓存搜索结果 12 小时。`vfox config cache.availableHookDuration 0` 可以关闭缓存。也可能是 Gradle 的版本服务还没有列出这个版本。候选版本永远不会被列出，见 [versions.md](versions.md#候选版本)。
- **`gradle@latest` 不是 gradle.org 上宣布的最新的东西。** `latest` 是 `vfox search gradle` 列出的第一个版本，而候选版本不在列表里。
- **项目用的 Gradle 不是你选中的那个。** 带有 Gradle Wrapper（`./gradlew`）的项目会下载它指定的 Gradle，`gradle` 命令不参与那次下载。但在项目根目录（有 `gradle/wrapper/gradle-wrapper.properties` 的地方），如果装过 wrapper 固定的版本，`gradle` 会跟随它的 `distributionUrl`（需要 vfox 1.1.0 或更高版本），不需要 `vfox use`。`.vfox.toml` 里写的版本优先。见 [versions.md](versions.md#wrapper-项目)。
- **`gradle --version` 显示的不是你选中的 Gradle。** 不带 `--global` 或 `--project` 的 `vfox use` 只对当前 Shell 有效，而且 `PATH` 里更靠前的目录里的 `gradle` 会胜出。自 vfox 1.1.1 起，`vfox current gradle` 会跟随 wrapper，并报告尚未安装的固定版本。1.1.0 及更早版本会忽略 wrapper，只显示 `vfox use` 选中的版本。没有选中版本且没有 wrapper 时，它打印 `no current version of gradle` 并以状态 1 退出。
- **构建下载了一个 vfox 已经装了的 JDK。** Gradle 在固定的几个位置找已安装的 JDK，vfox 的目录不在其中，见 [java-toolchains.md](java-toolchains.md#gradle-不会去-vfox-的目录里找)。

## Gradle 在哪里

`GRADLE_HOME` 是一个链接，由 `vfox use` 指向你选的版本：`--global` 时是 `~/.vfox/sdks/gradle`，它下面的 `bin` 在 `PATH` 里。各个版本本身在 `~/.vfox/cache/gradle/v-<版本>/gradle-<版本>`（E2E 测试里是 `/root/.vfox/cache/gradle/v-9.0.0/gradle-9.0.0`）。需要 Gradle 安装目录、又希望跟随全局选择的 IDE 或构建工具，可以直接指向前者。`~/.vfox` 是 `$VFOX_HOME` 的默认值。设置了它之后，各个版本和链接放在哪里，以及 `storage.sdkPath`，见 vfox 的[配置文档](https://vfox.dev/zh-hans/guides/configuration.html)。

## 报告问题

请到 [version-fox/vfox-gradle](https://github.com/version-fox/vfox-gradle/issues) 提 issue，附上 `vfox --version` 和 `vfox info gradle` 的输出、操作系统和 CPU、你执行的命令以及它打印的全部内容。`vfox --debug <命令>` 会打印更多信息。
