# gen/build_info.gd — 客户端构建标识（P6 B0 版本注入 / P6 B5 版本闸门）
# 本文件由 tools/godot/vergen.mjs 生成（导出脚本在打包前调用）；仓库里的默认值是 "dev"（手改无意义，会被覆盖）。
# ASSET_VER / SPEC_DIGEST 留空 = 开发包：服务端与本地都不做版本比对，
# 免得改一张表就把冒烟、robot、掌机固件一起锁在门外（判据见 session.version_block）。
# 生成时间 -
extends RefCounted

const CLIENT_VER := "dev"
const EXPECT_PROTO_VER := 1 # 与 proto/proto.toml [meta].proto_ver 对齐，不符即弹更新提示（B5）
const ASSET_VER := ""   # 资源目录内容指纹（换贴图即变）
const SPEC_DIGEST := "" # 烘焙时的 dataspec 摘要（服务端 -print-digest 唯一实现）
const BUILT_AT := ""
