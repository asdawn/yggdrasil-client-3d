# yggdrasil-client-3d

本仓库的远端为 `https://github.com/asdawn/yggdrasil-client-3d.git`，默认分支为 `master`。
同级目录 `../yggdrasil` 中的主仓库提供当前设定、协议和服务器。
请先读[本地说明](README.md)和[跨仓库开发索引](https://github.com/asdawn/yggdrasil-next/blob/master/REPOSITORIES.md)。
机器可读清单位于 [repositories.json](https://raw.githubusercontent.com/asdawn/yggdrasil-next/master/repositories.json)。
每个仓库独立提交。修改共享数据后，请在相关仓库执行说明中的校验命令。

客户端改动前查看[客户端发版核查](next/doc/客户端发版核查.md)，按改动范围复查对应条目。启动、入口、加载、共享界面或打包改动应覆盖 A01–A06，分别核对启动图、登录页、选角后的等待帧与 3D 首帧。交付说明区分已测、失败和未测，保留实际入口与验证结果。
