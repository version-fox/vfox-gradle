# 版本与命名

[中文](versions.md) | [English](../versions.md)

## 怎样写版本

版本就是 `vfox search gradle` 里列出的 Gradle 版本名。插件把它原样放进文件名 `gradle-<版本>-bin.zip` 去下载，所以不是版本的名字，下载时会得到 404：

| 你写的 | 结果 |
| --- | --- |
| `gradle@8.7` | 安装 8.7 |
| `gradle@8.14.3` | 安装 8.14.3 |
| `gradle@9.0.0` | 安装 9.0.0 |
| `gradle@v8.7` | vfox 去掉 `v`，安装 8.7 |
| `gradle@latest` | vfox 取 `vfox search gradle` 列出的第一个版本，也就是最新的：2026-12-01 是 9.9.3 |
| `gradle@8` | `source file not found`：没有叫 8 的版本 |
| `gradle@8.7.0` | `source file not found`：这个版本叫 8.7 |
| `gradle@` | `install requires specifying a version for gradle` |

Gradle 在 8.x 之前把每个系列的第一个版本写成没有第三位的形式（`8.14`、`8.7`、`7.6`），从 9.0.0 起才带上（`9.0.0`、`9.1.0`）。`8.14` 和 `8.14.3` 都是版本，`8.14.0` 却不是。请从列表里抄版本名。

## 搜索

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

插件读取的是 Gradle 的版本服务 [services.gradle.org/versions/all](https://services.gradle.org/versions/all)，只保留标记为 `final` 的条目：540 条里有 180 条，从 0.7 到 9.9.3（2026-12-01）。服务按日期排列，所以 8.14.8 和 8.14.7 排在 9.9.2 和 9.9.1 之间，插件会按版本号把它们从新到旧重新排序。缺少的位数按 0 算：8.14 和 8.14.0 视为相等。第一项就是 `latest` 的含义。

已安装的版本会标上 `(installed)`。在交互式终端里，搜索结果可以直接选一个并安装。vfox 会把结果缓存 12 小时，所以 Gradle 一分钟前才发布的版本可能还看不到：`vfox config cache.availableHookDuration 0` 可以关闭缓存。失败的搜索不会被缓存。搜索不经过[镜像](mirror.md)：版本列表永远来自 services.gradle.org。

## 候选版本

搜索只列正式版本。版本服务里还有候选版本、里程碑版和每夜构建，插件会把它们去掉。候选版本（RC）不会出现在搜索里，也永远不是 `latest`，但只要 Gradle 还提供下载，就可以按名字安装：

```bash
vfox install gradle@9.0.0-rc-1
```

这个版本在 2026-11-03 装上了，并且和其他版本一样通过了校验和检查。快照和每夜构建装不上：Gradle 把它们放在 `distributions-snapshots` 下，而插件只认 `distributions`。

## 只有二进制发行包

插件安装的是 `gradle-<版本>-bin.zip`，也就是只含二进制文件（binary-only）的发行包。Gradle 还发布带源码和文档的完整版（complete）`gradle-<版本>-all.zip`，插件不提供。

## 安装后的名字

安装后的名字就是版本号：`vfox install gradle@latest` 装出来的是 9.9.3，名字是 `9.9.3`，不是 `latest`。`vfox list gradle` 列出这些名字，每个版本一行 `->`，自 vfox 1.1.1 起按版本号降序排列（`8.14` 排在 `8.7` 前面）。1.1.0 及更早版本按文本降序排列（`8.7` 排在 `8.14` 前面）。

`vfox uninstall` 必须写全名字。和 `vfox use` 不同，它不接受版本的开头：装着 8.7 时，`vfox uninstall gradle@8` 得到的是 `gradle@8 is not installed`。

## `vfox use` 会选中什么

```bash
vfox use gradle@8.7              # 当前 Shell
vfox use --project gradle@8.7    # 当前目录
vfox use --global gradle@8.7     # 之后新开的所有 Shell
```

和安装不同，`vfox use` 接受版本的开头，并在已安装的版本里查找。装着 8.7、8.14、8.14.3 和 9.0.0 时（用 vfox 1.0.13 检查过），`vfox use gradle@8` 选中 8.14.3，也就是最新的 8.x；`gradle@8.14` 选中 8.14 而不是 8.14.3；`gradle@8.1` 什么也找不到，因为它不是它们任何一个版本号的开头。这是 vfox 自己的匹配规则，插件的 `PreUse` 钩子什么也不做。

## Wrapper 项目

Gradle wrapper 把版本固定在 `gradle/wrapper/gradle-wrapper.properties`（`distributionUrl`）里。在有这个文件的项目目录里，`gradle` 会跟随这个版本：装着 8.7 和 9.8.2 时，固定 8.7 的 wrapper 会选中 8.7，不需要任何 `vfox use`。`.vfox.toml` 里写的版本优先于 wrapper 文件；文件只从当前目录读取。`-all` 发行包取同样的版本号（插件装的是 `-bin`）；候选版或快照的地址会原样返回，安装它可能像手动装一个不存在的版本名一样失败。`./gradlew` 不受影响：它仍然下载并运行自己的 Gradle。

Shell 钩子从 vfox 1.1.0 起支持跟随 wrapper。自 1.1.1 起，`vfox current gradle` 也会跟随 wrapper，并报告项目指定但尚未安装的版本。1.1.0 及更早版本的 `vfox current gradle` 会忽略 wrapper。固定的版本没有安装时，`gradle` 仍然运行 `vfox use` 选中的版本，`vfox doctor` 也不会报告缺少的版本。

## SDKMAN! 项目

`.sdkmanrc`（由 `sdk env init` 生成）用 `gradle=8.10.2` 这样的一行指定 Gradle。当没有 wrapper 文件给出版本时，`gradle` 会跟随它：两个文件都有时 wrapper 文件优先，`.vfox.toml` 里写的版本又优先于这两个文件。文件只从当前目录读取，读法和 SDKMAN! 一样：`#` 之后是注释，空格会被去掉，以最后一个带值的 `gradle=` 行为准。值原样返回，所以要写 `vfox search gradle` 里列出的版本名。上面说的 vfox 版本要求同样适用：Shell 钩子需要 1.1.0 或更高版本，`vfox current gradle` 需要 1.1.1 或更高版本。
