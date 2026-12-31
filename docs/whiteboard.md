# 用 Excalidraw 画图

[返回首页](../README.md) · [更新画板](customization.md#更新-dark-reader-和本地画板)

按 **Win + D** 输入 `board` 或 `excalidraw-web`，也可以直接在终端运行。两者都用 Chromium 的独立应用窗口打开。

| 要做的事 | 打开方式 | 内容保存在哪里 |
| --- | --- | --- |
| 与 Codex 或 OMP 一起改图 | `board` | 本地服务自动保存，运行 `board-cli export` 写入项目文件 |
| 在 Excalidraw 官网画图 | `excalidraw-web` | 通过画板菜单将文件保存到本机 |

**两个窗口的画布互相独立。** 用 `.excalidraw` 文件在两者之间传递图形。Agent 通过 `board-cli` 访问本地画板，无需配置 MCP 或安装 Skill。

## 同时打开多张画板

在两个终端里各运行一条命令。每条命令都会打开对应的 Chromium 窗口，并在当前终端启动 Agent。

```sh
board codex api
board omp db
```

每个名字对应一张独立的画布，分别保存图形、选区和快照。窗口标题显示画板名。**切换焦点不改变 Agent 的目标**。同名窗口连接同一张画布，选区取自最近报告选区的窗口。修改同一张图时请轮流操作，避免互相覆盖。

只想打开窗口时用 `board api`。已有 Agent 会话可以直接指定目标，例如让它运行 `board-cli -b api selection`。只启动 Agent 时可用 `BOARD=api codex` 或 `BOARD=db omp`。在已运行的共享服务中，请用 `-b` 明确指定画板。

## 让项目自动选板

在项目根目录运行一次 `board link api`。以后在该目录及其子目录执行 `board`、`board codex`、`board omp` 或 `board-cli` 都会使用这张画板。绑定只写入本机的 `~/.local/share/whiteboard/projects.json`，不会修改项目。运行 `board unlink` 解除当前目录的绑定，保留画布和快照。

选板优先级从高到低依次为**命令里指定的名字、环境变量 `BOARD`、最近的已绑定目录、`default`**。已有 direnv 配置的项目也可在可信的 `.envrc` 中写入 `export BOARD=api` 并执行 `direnv allow`。任选一种绑定方式即可。

| 命令 | 用途 |
| --- | --- |
| `board current` | 查看此终端当前选中的画板 |
| `board ls` | 查看画板、运行状态和端口，星号标出当前画板 |
| `board ls -q` | 只打印名字，方便传给其他命令 |
| `board open api` | 打开或创建画板，与 `board api` 等效 |
| `board status api` | 查看连接数、图形数量和服务地址 |
| `board start api` / `board stop api` | 启动或停止单张画板的服务，保留数据 |
| `board help` / `board-cli help` | 查看画板管理命令或绘图命令 |

名字区分大小写，长度为 1–64 个字符，可用英文字母、数字、下划线和连字符，以字母或数字开头。与子命令同名时用 `board open`，例如 `board open codex`。Zsh 中按 Tab 可补全画板名。

## 与 Agent 共用本地画板

1. 在项目目录运行 `board codex` 或 `board omp`，画几个矩形，选中想调整的图形。等一两秒让浏览器同步选区。
2. 让 Agent 执行下面的操作。它需要能运行本机命令、访问用户服务和回环地址。

   > 用 `board-cli selection` 和 `board-cli describe` 核对选区。若选中的矩形不足两个就停下告诉我。先用 `board-cli snapshot save before-align` 保存快照，再用 `board-cli arrange align` 将选中的矩形左对齐，保留其他图形。

3. 在窗口里查看结果。需要撤销本次调整时，运行 `board-cli snapshot restore before-align` 恢复整张画板。满意后，在项目目录导出可编辑文件和预览图。

```sh
board-cli export --out architecture.excalidraw
board-cli screenshot --out architecture.png
```

浏览器与服务自动同步。选中图形不会自动向 Agent 发送请求，项目文件也只在导出时更新。若只在 Agent 启动时指定了画板名，另一个终端导出时也要带上名字，例如 `board-cli -b api export --out api.excalidraw`。

## 导入与排查问题

`board-cli import architecture.excalidraw` 默认把文件合并到当前画板。加上 `--replace` 会**替换整张画板**，操作前请核对 `board current` 并保存快照。

| 命令 | 用途 |
| --- | --- |
| `board-cli snapshot list` | 列出可恢复的快照 |
| `board-cli help arrange` | 查看对齐、分布和分组参数 |
| `journalctl --user -u whiteboard.service -n 50` | 查看默认画板日志 |
| `journalctl --user -u whiteboard@api.service -n 50` | 查看 api 画板日志 |

[本地画板](../home/board.nix) 基于 [yctimlin/mcp_excalidraw](https://github.com/yctimlin/mcp_excalidraw)。[命令行工具](../home/board.py)按需启动用户服务，关闭窗口后服务继续运行。原有画板保留为 `default`，沿用端口 `13777` 和 `~/.local/share/whiteboard/`。命名画板使用 `boards/<名字>/` 子目录，首次启动时分配端口，重启后沿用。

服务只监听 `127.0.0.1`。[打包时限制了浏览器来源](../home/board-package.nix)，本机进程仍可免认证访问任一画板。请勿转发端口。`board-cli share` 会向外部服务上传加密画板。只需本地文件时用 `export`。

## 官网绘图与本地渲染

运行 `excalidraw-web` 打开 [Excalidraw 免费版](https://excalidraw.com/)，用菜单打开或保存 `.excalidraw` 文件。在文件所在目录运行[官方 CLI](https://github.com/excalidraw/cli)，即可用本机浏览器渲染 PNG，无需登录或提供 API 密钥。

```sh
excalidraw render architecture.excalidraw --out architecture.png
```
