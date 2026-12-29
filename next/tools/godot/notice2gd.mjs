// tools/godot/notice2gd.mjs — 把仓库根《玩家须知与用户协议.txt》烘进 godot/notice_text.gd。
// 为什么烘而不运行时读文件：导出包里的路径不可靠（zip 分发后 cwd 各异），而判据要求
// "客户端首屏可看"——首屏那一刻连服都没有，文本必须自带在字节码里。
// 口径：txt 是唯一真源；改文案改 txt 后重跑本脚本（同 uidata2gd 的规矩），禁止手改 gd。
// 用法：node tools/godot/notice2gd.mjs <repo-root>
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const root = process.argv[2];
if (!root) {
  console.error("usage: node tools/godot/notice2gd.mjs <repo-root>");
  process.exit(2);
}
const src = join(root, "docs", "玩家须知与用户协议.txt");
const dst = join(root, "src", "godot", "notice_text.gd");
const raw = readFileSync(src, "utf8").replace(/\r\n/g, "\n").replace(/\n+$/, "");
if (raw.length < 200) {
  console.error("notice txt too short, refuse to bake: %d bytes", raw.length);
  process.exit(1);
}
// GDScript 双引号字符串转义：反斜杠与双引号；换行走 \n 字面量保持单行 const 好 diff。
const esc = raw.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n");
const gd = `# notice_text.gd — 自动生成（tools/godot/notice2gd.mjs），勿手改。
# 真源：docs/玩家须知与用户协议.txt（随 zip 分发的那一份）；改文案改 txt 后重跑本脚本。
# 判据：C4「随包发布且客户端首屏可看」——首屏未连服，文本必须自带在字节码里。
# 不用 class_name：非编辑器运行靠 global_script_class_cache，新类名缓存不刷新会解析不到；
# 调用侧一律 preload("res://notice_text.gd")。
const TEXT := "${esc}"
`;
writeFileSync(dst, gd, "utf8");
console.log("notice2gd: %d chars -> %s", raw.length, dst);
