# 镜像

[中文](mirror.md) | [English](../mirror.md)

插件从 `https://services.gradle.org/distributions` 下载版本，这个地址会再跳转到 Gradle 在 GitHub 上的发布，SHA-256 校验和也从同一个地址读取。想用保存着同样文件的镜像，设置 `VFOX_GRADLE_MIRRORS`。注意末尾的 S：名字是复数。

```bash
export VFOX_GRADLE_MIRRORS=https://repo.huaweicloud.com/gradle
vfox install gradle@8.7
```

这个值是 `gradle-<版本>-bin.zip` 所在的地址。插件会在后面接上一个 `/`、文件名，读取校验和时再接上 `.sha256`。以 8.7 为例：

| `VFOX_GRADLE_MIRRORS` | vfox 下载 | 校验和从这里读取 |
| --- | --- | --- |
| 未设置 | `https://services.gradle.org/distributions/gradle-8.7-bin.zip` | 同一个地址加 `.sha256` |
| `https://repo.huaweicloud.com/gradle` | `https://repo.huaweicloud.com/gradle/gradle-8.7-bin.zip` | 同一个地址加 `.sha256`；镜像没有时，从 services.gradle.org 读取 |

值末尾的斜杠会被去掉，所以 `https://repo.huaweicloud.com/gradle/` 请求的是同样的文件。

值为空等同于没有设置。

## 怎样设置

这个变量是从运行 vfox 的进程的环境里读取的，所以要按你所用 Shell 设置环境变量的方式来设置它：

```bash
# bash、zsh：写在 ~/.bashrc 或 ~/.zshrc 里
export VFOX_GRADLE_MIRRORS=https://repo.huaweicloud.com/gradle

# fish
set -Ux VFOX_GRADLE_MIRRORS https://repo.huaweicloud.com/gradle

# 只对一条命令生效
VFOX_GRADLE_MIRRORS=https://repo.huaweicloud.com/gradle vfox install gradle@8.7
```

```powershell
# PowerShell：只对当前会话有效
$env:VFOX_GRADLE_MIRRORS = "https://repo.huaweicloud.com/gradle"

# PowerShell：对当前用户生效，之后打开的 Shell 里都有
[Environment]::SetEnvironmentVariable("VFOX_GRADLE_MIRRORS", "https://repo.huaweicloud.com/gradle", "User")
```

## 镜像要提供什么

`services.gradle.org/distributions` 上的文件，放在镜像自己的地址下。zip 必须有，`.sha256` 可以没有，见下文：

```text
<mirror>/gradle-8.7-bin.zip.sha256
<mirror>/gradle-8.7-bin.zip
```

- `.sha256` 里是摘要，64 位十六进制数字。Gradle 自己的文件里只有摘要。用 `sha256sum` 写出的文件（`<摘要>  <文件名>`）、摘要后面带换行的文件和用大写字母的文件也都可以：插件会把摘要取出来并转成小写。状态码是 200、里面却没有摘要的回应（比如门户网站的页面），会让安装停下来，并提示 `no SHA-256 digest in <地址>`。vfox 把摘要和它下载到的文件的哈希比较，zip 与摘要对不上的镜像，最终会报 `Checksum error`。镜像自己提供摘要时，摘要同样来自镜像，所以它防的是下载损坏，防不住镜像同时提供一个互相吻合的 zip 和摘要；有的镜像则把 `.sha256` 请求转给 Gradle 的主机（见下文 SJTUG 和 CERNET 两行）。请使用你信任的镜像。没有 `.sha256` 的镜像则改用 services.gradle.org 的摘要来约束，见下文。
- 没有 `.sha256` 文件的镜像（回应 404）仍然能装，zip 也仍然会被校验：插件改从 `https://services.gradle.org/distributions/gradle-8.7-bin.zip.sha256` 读取摘要，vfox 把它和镜像上那个 zip 的哈希比较。不是 Gradle 发布的那个 zip，会以 `Checksum error` 结束。先问的是镜像，镜像回应 404 之后才问 services.gradle.org，所以从有 `.sha256` 的镜像按确切版本号安装时，完全不需要 services.gradle.org。如果 services.gradle.org 也给不出摘要，比如网络挡住了它，或者回应不是带着摘要的 200，插件就不给 vfox 摘要：vfox 会打印 `Verifying checksum ...` 和 `WARNING: Checksum is not provided, skip verify...`，然后信任下载的内容。网络若是丢弃发往 services.gradle.org 的流量，安装会先等一会儿，见 [troubleshooting.md](troubleshooting.md#warning-checksum-is-not-provided-skip-verify)。
- 校验和请求的其他回应，比如网关或防火墙给出的 403、500、567，会让安装停下来，并指出地址，例如 `checksum request failed: HTTP 567 from https://mirror.example/gradle/gradle-8.7-bin.zip.sha256`。不会改去问 services.gradle.org。
- 下载时的 User-Agent 是 `vfox/<vfox 版本> vfox-gradle/<插件版本>`。
- 会跟随重定向。
- 版本列表来自 Gradle，而不是镜像：`vfox search gradle` 和 `gradle@latest` 读取的是 [services.gradle.org/versions/all](https://services.gradle.org/versions/all)，所以设置了镜像也需要访问 services.gradle.org。访问不到时，请写出确切的版本号，比如 `gradle@8.7`。镜像没有的版本，下载时会以 `source file not found` 失败。

## 检查过的镜像

下面按日期记录检查结果：有的用 `vfox install gradle@…` 实际安装，有的只发了 HTTP 请求。2026-11-03 的行从同一个网络检查；2026-12-26 的结果来自 GitHub 托管的 `ubuntu-latest` 和 `windows-latest` 运行器（vfox 1.1.1、vfox-gradle 0.1.5）。这份列表只是记录检查结果，不为任何镜像背书。镜像随时可能变化或消失，插件无从得知，换一个网络也可能得到不同的回应。

| 镜像 | `VFOX_GRADLE_MIRRORS` | 结果 |
| --- | --- | --- |
| 华为云 | `https://repo.huaweicloud.com/gradle`，或 `https://mirrors.huaweicloud.com/gradle` | 2026-11-03：两个地址都装上了 8.7，校验通过。用 0.1.1 版会得到 `Checksum error`，见[变更记录](changes.md) |
| 南京大学 | `https://mirror.nju.edu.cn/gradle` | 2026-11-03：装上了 8.7 和 9.0.0，校验通过 |
| 校园网联合镜像站（CERNET） | `https://mirrors.cernet.edu.cn/gradle` | 它是各高校镜像的联合站点：它把每个请求重定向到其中某一所，具体是哪一所取决于从哪里访问。2026-11-03 从同一个网络检查时重定向到南京大学，装上了 8.7，校验通过；2026-12-26 在 `ubuntu-latest` 和 `windows-latest` 上，`.sha256` 经三次重定向到 downloads.gradle.org，zip 则重定向到 `s3.jcloud.sjtu.edu.cn` |
| 上海交通大学（SJTUG） | `https://mirror.sjtu.edu.cn/gradle/distributions` | 2026-12-26：`.sha256` 重定向到 downloads.gradle.org，返回 Gradle 的摘要；用 vfox 的 User-Agent 请求 zip 的 0–199 字节，回应 206（Go 默认 User-Agent 得到的是 HTML 页面）。在 `ubuntu-latest` 和一个第二网络的容器里装上了 8.7 并校验通过；在 `windows-latest` 上，[#24](https://github.com/version-fox/vfox-gradle/issues/24) 记录了七次安装：三次成功（每次约 11.5 分钟），两次以 `unexpected EOF` 结束，两次在 7 分钟后被停止；后来再装一次在 717 秒后成功。结果取决于所在的网络 |

华为云的两个地址和南京大学自己提供 `.sha256`，没有重定向；SJTUG 和 CERNET 的 `.sha256` 经过三次重定向到 downloads.gradle.org 后返回 200，所以这两个镜像把请求转给了 Gradle 的主机，摘要来自 Gradle。

腾讯云的镜像（`https://mirrors.cloud.tencent.com/gradle`）有 zip，没有校验和。2026-11-04 读取它的文件列表，共有 536 个 `-bin.zip`：列表日期在 2023-02-22 或之前的 342 个有 `.sha256`，之后的 194 个都没有，其中 53 个是正式版，8.7 和 9.8.2 也在内。`gradle-9.8.2-bin.zip` 在列表里（151,620,138 字节，和 Gradle 自己的一样大），它的 `.sha256` 回应 404。它符合目录布局，校验和从 services.gradle.org 取。2026-12-26 在 GitHub 的 `ubuntu-latest` 和 `windows-latest` 运行器上用 vfox 的 User-Agent 检查，`gradle-8.7-bin.zip.sha256` 仍然回应 404，请求 `gradle-8.7-bin.zip` 的 0–199 字节则回应 206 `application/zip`；通过这个镜像安装 8.7 也用 Gradle 的摘要校验通过（`ubuntu-latest` 9 秒，`windows-latest` 6 秒）。2026-11-03 从一个网络访问时得到 567 的观察，还没有从那个网络重新检查过。E2E 测试用一个行为与它相同的替身，见 [e2e.md](e2e.md#套件验证什么)。

有几个常被提到的镜像用不了：

- 阿里云（`https://mirrors.aliyun.com/gradle/distributions`）把每个 zip 放在以版本命名的目录里（8.7 是 `v8.7.0/gradle-8.7-bin.zip`），也没有 `.sha256`。`VFOX_GRADLE_MIRRORS` 指向的是存放 zip 的那个目录，这里没有可指的目录，`gradle@8.7` 会以 `source file not found` 结束。
- 上海交通大学镜像背后的对象存储（`s3.jcloud.sjtu.edu.cn`，地址形如 `.../oss01/gradle/distributions`；`mirror.sjtu.edu.cn` 和 CERNET 的 zip 都会重定向到这里）对它没有的 `.sha256` 回应 403 而不是 404，所以安装会以 `checksum request failed: HTTP 403` 停止。
- 清华大学（`https://mirrors.tuna.tsinghua.edu.cn/gradle`）、北京外国语大学（`https://mirrors.bfsu.edu.cn/gradle`）和中国科学技术大学（`https://mirrors.ustc.edu.cn/gradle`）回应 404：这个地址下什么也没有。

## 确认它生效了

不可达的镜像会直接失败，而不会回退到 services.gradle.org，由此可以确认变量被读取了。错误信息里会指出请求的地址：

```bash
VFOX_GRADLE_MIRRORS=https://example.invalid/gradle vfox install gradle@8.7
```

```text
plugin [PreInstall] method error: …/hooks/pre_install.lua:…: HTTP request error: Get "https://example.invalid/gradle/gradle-8.7-bin.zip.sha256": EOF
…
failed to install gradle
```

冒号后面是什么取决于网络（`EOF`、`no such host`）。搜索不经过镜像，vfox 会把搜索结果缓存 12 小时。

代理是另一项设置，对镜像同样有效，见 [troubleshooting.md](troubleshooting.md#网络)。
