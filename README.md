# 遗迹传说 · 3D 客户端与素材

[主仓库与开发索引](https://github.com/asdawn/yggdrasil-next/blob/master/REPOSITORIES.md) · [操作与存档](next/client/3d/README.md) · [Windows 版说明](next/doc/Windows_Beta.md)

## Windows 预览与回归

[客户端发版核查](next/doc/客户端发版核查.md)覆盖启动、登录、选角到 3D、战斗、背包、英灵和平台差异。Windows 打包会验证古地图资源，并模拟延迟、断线与返回登录。当前独立预览入口见 [Windows 预览说明](next/doc/Windows_Preview.txt)。

## 0.1.0-beta.3-motion

Esc 配置常驻小地图，Tab 开关区域地图。新版 3D 客户端默认多格行囊，支持从人物装备槽卸到指定格、拖回人物穿戴和加点前预览。旧角色转换行囊与暴击率显示需要配套服务端。星辉拉丝媞雅拉新增原骨架步态和出剑过渡，详见[动作交接与验收](next/doc/人物动作优化与验收.md)。

## 0.1.0-beta.2-town

三城商店、回城卷轴、英灵普通装备与掉落、四格快捷物品、单选技能和 C / V / Z 面板。请使用配套服务端，详见 [Windows 试玩说明](next/doc/Windows_Beta.md)。

## 0.1.0-beta.1-r99

设置 `GODOT_BIN` 指向 Godot 4.4.1 控制台程序后，运行 `python -B next/tools/verify_lastiara.py`。该检查从正式资源清单创建两个角色，逐帧检查握剑、攻击事件、倒地、起身和脚底接地，并检查两人之间的装备效果是否相互影响。

拉丝媞雅拉默认使用星辉 R99，保留礼装与原版。兼容 v0.1.0-beta.1 服务端。Windows 包内含三种外观。可从客户端仓库根目录执行 `python -B next/tools/play_3d.py --verify --job 90` 和 `python -B next/tools/play_3d.py --verify --job 90 --satchel`，在临时世界验证英灵、武器和装备栏。

## 0.1.0-beta.1

本轮 [客户端](https://github.com/asdawn/yggdrasil-client-3d/tree/v0.1.0-beta.1) 和 [服务端](https://github.com/asdawn/yggdrasil-next/tree/v0.1.0-beta.1) 使用相同标签。联机时进入主城，按 Esc 查找系统菜单。草原农田第三只乳狼现在位于 (28,36)。

Windows x64 可将环境变量 GODOT_WINDOWS_BIN 指向 Godot 4.4.1 的 Windows 图形版可执行文件，然后运行 python -B next/tools/package_windows.py。脚本从压缩包解压后检查角色、入口、鼠标操作、组队、副本和仓库。默认逐项执行。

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

## PostgreSQL 联机回归

每次验证前，将环境变量 `YGG_TEST_POSTGRES` 指向可丢弃的独立空库，使用有权在该库创建模式和表的测试账号。脚本忽略正式服的 `YGG_POSTGRES_DSN`，仅将测试连接串传给本地服务端。服务端拒绝覆盖已有的 `yggdrasil_next` 模式，脚本不会自动清库。

```sh
python3 -B next/tools/play_3d.py --verify --postgres
```

客户端注册、创建角色并完成战斗后，脚本重启服务端，重新登录并比对角色、等级、经验、余额、地图位置、装备及背包。成功时输出 `3D POSTGRES RESTART PASS`。加 `--satchel` 检查多格背包，或加 `--runes` 检查刻纹。组队、营救和寻宝场景仅验证本次联机，不做重启比对。

普通 `--verify` 继续检查 SQLite 文件备份的解压恢复。`--save` 使用本地文件存档。连接已部署的 PostgreSQL 游戏服只需 `--server` 和游戏端口。

## 同步设定

在主仓库修改地形、地图、职业图鉴或物品数据后，在本仓库运行 `python3 -B next/tools/sync_data.py`，核对 `git diff` 后提交更新。离线预览使用这些客户端副本。校验命令加 `--check` 时只读。服务端协议和规则以主仓库为准。

- 运行 `python3 -B next/tools/check_art_release.py --tree-only` 检查已提交的素材。
- 运行 `python3 -B next/tools/art_catalog.py --check` 核对美术清单和主仓库的世界索引。
