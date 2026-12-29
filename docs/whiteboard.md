# 用 Excalidraw 画图

[返回首页](../README.md) · [更新画板](customization.md#更新-dark-reader-和本地画板)

按 **Win + D** 输入 `board` 或 `excalidraw-web`，也可以直接在终端运行。两者都用 Chromium 的独立应用窗口打开。

| 要做的事 | 打开方式 | 内容保存在哪里 |
| --- | --- | --- |
| 与 Codex 或 OMP 一起改图 | `board` | 本地服务自动保存，运行 `board-cli export` 写入项目文件 |
| 在 Excalidraw 官网画图 | `excalidraw-web` | 通过画板菜单将文件保存到本机 |

**两个窗口的画布互相独立。** 用 `.excalidraw` 文件在两者之间传递图形。Agent 通过 `board-cli` 访问本地画板，无需配置 MCP 或安装 Skill。

## 与 Agent 共用本地画板

1. 运行 `board`，画几个矩形，选中想调整的图形。等一两秒让浏览器同步选区。
2. 在项目目录启动 Codex 或 OMP，让它执行下面的操作。Agent 需要能运行本机命令、访问用户服务和回环地址。

   > 用 `board-cli selection` 和 `board-cli describe` 核对选区。若选中的矩形不足两个就停下告诉我。先用 `board-cli snapshot save before-align` 保存快照，再用 `board-cli arrange align` 将选中的矩形左对齐，保留其他图形。

3. 在窗口里查看结果。需要撤销本次调整时，运行 `board-cli snapshot restore before-align` 恢复整张画板。满意后，在项目目录导出可编辑文件和预览图。

```sh
board-cli export --out architecture.excalidraw
board-cli screenshot --out architecture.png
```

浏览器与服务自动同步。选中图形不会自动向 Agent 发送请求，项目文件也只在导出时更新。同一用户的所有项目和 Agent 共用一张画板。打开多个窗口时，选区取自最近报告选区的窗口。请轮流修改，避免整张画布同步时覆盖其他人的改动。

## 切换项目与排查问题

`board-cli import architecture.excalidraw` 默认把文件合并到当前画板。要切换项目，先导出当前工作，再用 `board-cli import other.excalidraw --replace` **替换整张画板**。

| 命令 | 用途 |
| --- | --- |
| `board-cli status` | 查看服务状态、图形数量和浏览器连接数 |
| `board-cli start` | 手动启动服务并查看状态 |
| `board-cli snapshot list` | 列出可恢复的快照 |
| `board-cli help arrange` | 查看对齐、分布和分组参数 |
| `board-cli stop` | 停止服务，保留数据 |
| `journalctl --user -u whiteboard.service -n 50` | 查看最近的服务日志 |

[本地画板](../home/board.nix) 基于 [yctimlin/mcp_excalidraw](https://github.com/yctimlin/mcp_excalidraw)。`board` 和读写画板的命令按需启动 `whiteboard.service`。关闭窗口后服务继续运行，数据默认保存在 `~/.local/share/whiteboard/`。

服务只监听 `127.0.0.1:13777`。[打包时限制了浏览器来源](../home/board-package.nix)，本机进程仍可免认证访问。请勿转发端口。`board-cli share` 会向外部服务上传加密画板。只需本地文件时用 `export`。

## 官网绘图与本地渲染

运行 `excalidraw-web` 打开 [Excalidraw 免费版](https://excalidraw.com/)，用菜单打开或保存 `.excalidraw` 文件。在文件所在目录运行[官方 CLI](https://github.com/excalidraw/cli)，即可用本机浏览器渲染 PNG，无需登录或提供 API 密钥。

```sh
excalidraw render architecture.excalidraw --out architecture.png
```
