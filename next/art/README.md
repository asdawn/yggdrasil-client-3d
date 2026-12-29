# 首夜美术

## 编码代理接入入口

当前 Godot 4.4 客户端在 `next/src/client`，素材根在 `next/art`。下文路径相对 `next/`。在源码树中运行时，PNG 由 [plates.gd](../src/client/plates.gd) 的 `get_tex("art/…")` 读取并缓存。新图自带透明通道，勿再次抠白（会损坏剑刃、白裙与眼睛高光）。独立导出时要另行打包外部目录、处理路径并实测；当前验证范围为源码启动。

### 人物与动作

- [field_art.gd](../src/client/field_art.gd) 的 `identity(job)` 将 1、2、3、90 映射到战士、法师、弓手和拉丝媞雅拉。附近实体的职业取 508C 第 9 字段。
- 地图与副本通过 [journey_art.gd](../src/client/view/journey_art.gd) 的 `adventurer` 绘制角色。[traveler.gd](../src/client/view/traveler.gd) 从 `art/journey/{torso,limbs,kit}.png` 取各部件，按八个朝向分层。倒地及未接入的外观保留原有静帧。南为负 Y。
- [gait.gd](../src/client/view/gait.gd) 按插值后的移动距离推进左右脚步态。服务端每秒 20 拍，走一格用 8 拍，跑一格用 5 拍，蛛网减速时用时加倍。远距离切图会重置步态。动作计时只用于表现，伤害和位置由服务端决定。
- [locomotion.gd](../src/client/tests/locomotion.gd) 检查支撑脚、周期衔接、转向与收步。通过 Godot 的 `--script res://tests/locomotion.gd -- --out=绝对目录` 输出朝向、行走和跑步分解图。
- `art/fauna/<族名>.png` 是以项目原图为参考生成的 13 张透明怪物图集，族名由 `Art.FAMILIES` 提供。每张图五行从朝南到朝北，经东侧转向，西侧镜像。六列分别为待机、迈步、收拢、换脚、蓄力、出击。各帧实际边界保存在 [fauna_frames.gd](../src/client/view/fauna_frames.gd)。换图后请校准脚点，并用 [field_motion.gd](../src/client/tests/field_motion.gd) 查看分解图。
- [fauna.gd](../src/client/view/fauna.gd) 为每个实体保留连续的移动和攻击进度。旧的 `art/actor` 静帧仍供居民、商人及独立实验使用。
- `art/scene/terrain.png` 为 768×768，左上石板、右上草地、左下岩地、右下障碍，每象限覆盖 4×4 格，由 `Art.ground` 按世界坐标取样。碰撞、通行与点选仍以 maps 和 view_math 为准。256×128 地标图用于缩略展示。

独立实验 [狮门之路](../src/client/lab/lion_road_view.gd) 也复用 `Art.pose`、`art/actor/bull.png` 与草地配乐。换道、蓄力、受撞动画及音效从本地模拟读状态；不要把声音或动画写进确定性模拟 `lion_road.gd`。

### 音乐与音效

[soundscape.gd](../src/client/soundscape.gd) 随地图节点创建。切图调用 `select(map_key)`，同一曲目保持进度，换曲先淡出再淡入。F10 切换本次会话声音。短音用 `cue("step")` 与 `cue("hit")`；在线命中音须有同场 5186 成功标记且伤害大于零，本地演示取实际扣血。其余三种短音留给对应事件。

三曲均为原创合成、4/4、16 小节、48 kHz 双声道 Ogg Vorbis，循环区间 [0, 每声道帧数)。里拉琴拨弦、低弦、气鸣管与陶鼓由 [art_music.mjs](../tools/art_music.mjs) 合成，无外部采样。电平取 FFmpeg `ebur128=peak=true` 文件测量，尚需实机听审及混音验收。

| 文件（art/audio/） | 主地图与暂用地图 | BPM | 每声道帧数 | LUFS-I | dBTP |
| --- | --- | ---: | ---: | ---: | ---: |
| royalia.ogg | 迈锡尼、名册初始 | 88 | 2094545 | −18.5 | −5.4 |
| grassland.ogg | 阿尔戈斯；雪山、森林暂用 | 96 | 1920000 | −19.0 | −6.9 |
| cave.ogg | 克诺索斯；高塔、海底、前线暂用 | 80 | 2304000 | −20.8 | −6.5 |

### 验证与再生成

从仓库根目录执行。第一行检查图像、映射、动作、音频加载、播放和静音。第二行用于本机 Vulkan 报 uniform sets 错误时目检。最后一行会覆盖三首运行曲，需要 Node 和带 libvorbis 的 FFmpeg。

```sh
godot --headless --path next/src/client --script res://tests/art_verify.gd
godot --path next/src/client --rendering-method gl_compatibility
node next/tools/art_music.mjs
```

新增人物、怪物、商人和地面由图像生成工具原创绘制，经裁切和预乘透明度重采样导出。继续制作时参照 [A01](https://github.com/asdawn/yggdrasil-next/blob/master/next/开发指导/详设/A01_美术生产规范.md)、[A02](https://github.com/asdawn/yggdrasil-next/blob/master/next/开发指导/详设/A02_逐项素材提示词.md)、[A03](https://github.com/asdawn/yggdrasil-next/blob/master/next/开发指导/详设/A03_音频与交付.md)。尚缺全职业八向、多数敌人的专属动作和分区独立音景，以上接入不代表 V13/V14 验收通过。

色票沿用实施规范：轮廓 `#191D28`，石灰 `#ADA58C`，铜亮 `#CB9250`，茜红 `#B14340`，海蓝 `#3676AF`，金发 `#F5CB62`。

## 已经铺上的初稿

| 保存路径 | 尺寸 | 主体 |
| --- | --- | --- |
| `art/ui/hud_bar.png` | 1280×112 | 青铜回纹底栏，不要画数字和键名 |
| `art/ui/orb_hp.png` | 96×96 | 血球空壳 |
| `art/ui/orb_mp.png` | 96×96 | 蓝球空壳 |
| `art/ui/slot.png` | 48×48 | 技能格空槽 |
| `art/ui/menu.png` | 36×36 | 菜单方钮空态 |
| `art/portrait/warrior_m.png` | 96×128 | 男战士南向站立，深青金绣披袖，直剑，常人耳 |
| `art/portrait/warrior_f.png` | 96×128 | 女战士，同上，另一套外形 |
| `art/portrait/mage_m.png` | 96×128 | 男法师南向站立 |
| `art/portrait/mage_f.png` | 96×128 | 女法师 |
| `art/portrait/archer_f.png` | 96×128 | 女弓手，金发，精灵耳尖和侧发露出，弓袋不被盔遮住 |
| `art/portrait/archer_f_b.png` | 96×128 | 女弓手第二种外形 |
| `art/portrait/hero.png` | 96×128 | 拉丝媞雅拉：人类女性，金发赤瞳，常人耳，金冠直剑，银灰战斗礼服，深青披袖 |
| `art/scene/lion_gate.png` | 256×128 | 迈锡尼狮子门 |
| `art/scene/farm.png` | 256×128 | 阿尔戈斯农田 |
| `art/scene/wolf_valley.png` | 256×128 | 狼谷 |
| `art/scene/quarry.png` | 256×128 | 废矿场 |
| `art/scene/well.png` | 256×128 | 西井入口与蛛巢地标 |
| `art/icon/potion_hp.png` | 64×64 | 小瓶生命药 |
| `art/icon/potion_mp.png` | 64×64 | 小瓶法力药 |
| `art/icon/book.png` | 64×64 | 技能书 |
| `art/icon/boot.png` | 64×64 | 金·回程短靴 |
| `art/icon/rune.png` | 64×64 | 风痕纹片，上窄下宽 |
| `art/mark/telegraph.png` | 64×64 | 敌招预警：实线、方向齿，范围不要画大 |

## 第二轮补上的初稿

动作每向一张，先交南向。脚点在下边中点（48,126），站姿墨高 110，倒地按宽上限 92 取小比例。不要连成雪碧表。

| 保存路径 | 尺寸 | 主体 |
| --- | --- | --- |
| `art/pose/<身份>_idle_s.png` | 96×128 | 站立。七个身份齐 |
| `art/pose/<身份>_walk_s.png` | 96×128 | 行走 |
| `art/pose/<身份>_cast_s.png` | 96×128 | 施放 |
| `art/pose/<身份>_hit_s.png` | 96×128 | 受击 |
| `art/pose/<身份>_down_s.png` | 96×128 | 倒地 |
| `art/paperdoll/<身份>_body.png` | 96×128 | 纸娃娃素体，脚点 (48,126)，衬衣短裤无装备 |
| `art/paperdoll/<身份>_weapon.png` | 96×128 | 主手层，品红底抠图，中心 (60,84) 剑杖 / (62,80) 弓 |
| `art/audio/step.wav` 等五件 | 48kHz mono16 | 程序合成成品音（12-17 换掉静音占位），驱动 `tools/art_sfx.mjs` |

第一轮初稿已抠透明：七张立绘、五张图标、预警图原地去近白底，尺寸未变；场景五张与底栏、技能格、菜单钮保持不透明。

以下为旧版分层图记录。旧版八向只铺了 warrior_m 的站/走两姿全八向（北/东/东南/东北母稿、西/西南/西北镜像，[V13/03](https://github.com/asdawn/yggdrasil-next/blob/master/next/执行记录/V13/03/报告.md)），其余六身份八向未画。武器层与素体的握点已于 12-17 按三倍叠图目检逐身份校准：warrior_m/warrior_f/hero 用 (60,84)，mage_m (64,82)、mage_f (63,86)、archer_f (65,82)、archer_f_b (58,80)——成因是 keyc 按 bbox 中心落位，非对称弓/杖形的 bbox 中心不等于握把。`mage_m_weapon` 杖首品红描边已于 12-17 用品红底重抠（keyc tol=140 + 连通块去噪 mincc=200，顺带去掉角标水印残块）修掉；音效同日换成程序合成成品（`tools/art_sfx.mjs`），音色待人耳验收。

## PC Beta H

在线三职使用 [journey](journey/PROMPTS.md) 下的四张透明图集。角色各四列（北、东北、东、东南），四行（待机、两步、出手）。西向镜像，南向和受击倒地复用旧稿。landmarks 含十六件景物。scene/arenas.png 上半狮门，下半西井。取样、特效和饰物由 src/client/view/journey_art.gd 负责。新图与旧素材并存，尚需真人检查切向时的比例和脚点。
程序音由仓库根的 `node next/tools/art_sfx.mjs` 重建。rush、depth 分别是 96 和 80 BPM 的两小节鼓组，breeze、drops 是独立环境音。F10 统一静音。
