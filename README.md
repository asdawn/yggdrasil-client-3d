# 遗迹传说 · 3D 客户端与素材

[主仓库与开发索引](https://github.com/asdawn/yggdrasil-next/blob/master/REPOSITORIES.md) · [操作与存档](next/client/3d/README.md) · [Windows 版说明](next/doc/Windows_Beta.md)

## 美术协作

[美术仓库](https://github.com/asdawn/yggdrasil-art) 收录原画、模型与制作资料。日常运行与打包仍使用本仓库的资源，克隆本仓库即可离线预览。新增母版先在美术仓库维护，选定游戏版后再按相同路径同步到本仓库。

## 目录

| 内容 | 路径 |
| --- | --- |
| Godot 4.4.1 主工程 | [next/client/3d](next/client/3d/) |
| 共用登录、UI 和战斗 | [next/src/client](next/src/client/) |
| 美术、音频和模型 | [next/art](next/art/) · [next/models](next/models/) · [风格说明](模型风格.md) |
| 图鉴与制作 | [美术](next/doc/art/README.md) · [模型](next/doc/models/README.md) · [职业设定](https://github.com/asdawn/yggdrasil-next/blob/master/next/doc/careers/README.md) |
| 早期客户端和工具 | [next/src/godot](next/src/godot/) · [next/tools](next/tools/) |

## 本地运行

离线预览广场可直接执行 `godot --path next/client/3d`。联机开发和打包需要 Python 3、Go 1.26.1、Godot 4.4.1，并在同级目录放置 `yggdrasil`。如果缺少主仓库，在当前目录执行 `git clone --branch master https://github.com/asdawn/yggdrasil-next.git ../yggdrasil`。

```sh
python3 -B next/tools/sync_data.py --check
python3 -B next/tools/play_3d.py --verify
python3 -B next/tools/play_3d.py --save
```

验证使用临时世界。启动器从同级主仓库编译服务器，发布包包含打包时选定的运行数据。连接已有测试服可用 `python3 -B next/tools/play_3d.py --server 127.0.0.1:54321`。

## 同步设定

在主仓库修改地形、地图、职业图鉴或物品数据后，在本仓库运行 `python3 -B next/tools/sync_data.py`，核对 `git diff` 后提交更新。离线预览使用这些客户端副本。校验命令加 `--check` 时只读。服务端协议和规则以主仓库为准。

- 运行 `python3 -B next/tools/check_art_release.py --tree-only` 检查已提交的素材。
- 运行 `python3 -B next/tools/art_catalog.py --check` 核对美术清单和主仓库的世界索引。
