"""Update equipment artwork briefs from the sibling server's checked-in item data."""
import csv
from pathlib import Path
import tomllib

root=Path(__file__).resolve().parents[1]
server=root.parents[1]/'yggdrasil/next'
source=root/'doc/art/item_art.csv'
with source.open(encoding="utf-8-sig",newline="") as f:
    rows=list(csv.reader(f))
briefs={row[0]:row[2:] for row in rows[1:]}
briefs['item.1090001']=['D5C7A0','薄银直刃与金星护手，亮刃沿长槽聚光','斜向剑尖，亡灵一闪留紫银弧光']
briefs['item.2100030']=['DCA359','羊皮纸卷配双端木轴与朱砂封蜡','卷起的两头围出内页地图，保留红蜡圆印']
briefs['item.2000060']=['AF71DB','镂空银托包紫晶，内部三瓣生命纹','紫色菱面与亮心光点']
for i,hue in enumerate(('D44654','419BFF','45D495','F0C548','CDE7FA')):
    for grade,cut in enumerate(('不规则断口','双棱缺角','四边切面','六角包边','八面亮心'),1):
        briefs['item.'+str(2010000+10*i+grade)]=[hue,cut+'，暗底与单侧高光','底色区分类别，刻面标识品级']
crests=['狮鹫翼','蔷薇枝','星盘','藤蔓','金穗','鸦羽','羽箭','宫灯','天轨','雷羽','冰晶','莲瓣','灰焰','八芒星','潮汐','日冕']
trims=['亚麻包边','缝线','铜扣','银线','鎏金','蚀刻','乌银','切面晶石','珐琅','浮雕','冠纹']
def design(item):
    tpl=item['id']
    if 'family' not in item or tpl<1101000:
        return
    _,material,mark=briefs['gear.'+str(item['family']-1000)]
    if item.get('outfit'):
        icon=crests[item['outfit']//1000-1]
        effect=icon+'纹配'+trims[item['req_lv']//20]
    else:
        effect=item['source']+'同款，攻击表现为'+item['effect']
    briefs['item.'+str(tpl)]=[f"{item['tint']:06X}",material+'，'+effect,mark]
for item in tomllib.loads((server/'settings/dataspec_next/items/items.toml').read_text('utf-8'))['item']:
    design(item)
with (server/'doc/world/item_art.csv').open(encoding='utf-8-sig',newline='') as f:
    updated=[[r['美术键'],r['名称'],*briefs[r['美术键']]] for r in csv.DictReader(f)]
with source.open('w',encoding='utf-8',newline='') as f:
    csv.writer(f,lineterminator=chr(10)).writerows([rows[0],*updated])
