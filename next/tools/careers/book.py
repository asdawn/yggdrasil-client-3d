"""Publish the career reference and UTF-8 tables from the Go projections."""
from pathlib import Path
import csv
import json
import sys
import re
import struct
import zipfile

ROOT=Path(__file__).resolve().parents[2]
BOOK=ROOT/'doc/careers'
MODELS=ROOT/'models/careers'
data=json.loads((BOOK/'atlas.json').read_text(encoding='utf8'))
models={m['Key']:m for m in data['Models']}
cards=data['Cards']
sex={1:'男',2:'女'}


def four(a):
    return ' / '.join(map(str,a))


def label(key):
    return models[key]['Name']


def trait(c):
    o=c['Origin']
    name=next(s['Name'] for s in c['Skills'] if s['ID']==o['Skill'])
    return name+(' 伤害 +8%' if o['Bonus']>0 else ' 冷却 −12%')


def boost(m):
    return m['Passive']+' '+'、'.join(f'{k} +{v}%' for k,v in
        zip(['攻击','生命','法力','护甲'],m['Bonus']) if v)


def table(headers, rows):
    return '\n'.join(['| '+' | '.join(map(str,line))+' |' for line in
        [headers,['---']*len(headers),*rows]])+'\n'


def save_csv(file,headers,rows):
    with (BOOK/file).open('w',encoding='utf-8-sig',newline='') as f:
        writer=csv.writer(f,lineterminator='\n')
        writer.writerow(headers)
        writer.writerows(rows)


def area(s):
    if s['Kind']==0:return '单体'
    if s['Kind']==1:return '半径 %g 格'%(s['R1']/1000)
    return '%g × %g 格'%(s['R1']/1000,s['R2']/500)


def publish():
    text=['''# 遗迹传说 · 职业与转职图鉴

[启动 Windows 3D 图鉴](../../client/3d/Careers.cmd)　·　[逐级属性表](growth.csv)　·　[技能参数与伤害估算](skills.csv)　·　[模型清单](models.csv)　·　[原始数据](atlas.json)

五个基础职业各有男女两套造型。每个角色沿一条路线保留四个基础技能，一转、二转各增加一招和一个常驻被动。战士、魔法师、弓手、刺客在 80 级分流。修士在 80 级统一成为神官，140 级选择日耀或月辉。性别不限制转职。拉丝媞雅拉仍走独立英灵路线。

这是下一版的离线设计与试算。运行图鉴不会启动服务器、读取账号或改写存档。现行封测服仍使用原有的创角和战斗规则。

![男女基础职业](base.png)

[一转男性](first_m.png)　·　[一转女性](first_f.png)　·　[二转男性](final_m.png)　·　[二转女性](final_f.png)

## 查看角色

双击 `next/client/3d/Careers.cmd`，选择职业、性别和路线。按 **1 / 2 / 3** 查看初始、一转、二转外观，**Tab** 切换性别，**← →** 切换路线。拖动模型旋转，滚轮缩放，Home 复位。点技能名查看前摇、后摇、命中时间和目标上限。空格播放普攻，Esc 关闭。动作按钮调用已有的通用骨架动作，模型文件本身只包含绑定姿势。

![风行者图鉴](gallery.png)

## 初始属性与成长

四项按 **力量 / 敏捷 / 体力 / 精神** 排列。每人初始合计 40 点。每次升级自动增加 5 点，另给 5 点自由分配。性别影响四维分布、起装、幸运和一项技能专长。表内攻击、生命、法力和护甲均未计入装备、符文、宝石和临时状态。
''']
    base=[]
    for c in cards:
        keys=c['Path']['Stages']
        if keys[0] in [r[0] for r in base if r[1]==c['Sex']]:continue
        base.append((keys[0],c['Sex'],c))
    text.append(table(['职业','性别','出生城','初始四维','每级成长','幸运','生命 / 法力','攻击 / 甲','绑定装备','专长'],
        [[label(k),sex[s],c['City'],four(c['Origin']['Base']),four(c['Growth']),r['Luck'],
          four([r['HP'],r['MP']]),four([r['Attack'],r['Armor']]),c['Weapon']+'、'+c['Extra'],trait(c)]
          for k,s,c in base for r in c['Rows'][:1]]))
    text.append('''### 计算方式

- 战士以力量为主，弓手和刺客以敏捷为主，魔法师和修士以精神为主。基础攻击为 14 加主属性的 1.2 倍向下取整。魔法师和修士另沿用现有施法职业补偿，75 级后每两级加 1%，上限 23%。
- 生命上限为 184 + 36 × 等级 + 2 × 体力。法力上限为 92 + 6 × 等级 + 精神。护甲为体力除以 2 向下取整。幸运每升两级加 1。
- 转职被动的同类百分比相加后，乘相应的面板数值并向下取整。新阶段从转职当级开始使用新的五点分配，保留之前的投入。图鉴按满足条件即转职计算，满级 200 时累计 995 点自由点，四维合计 2,030。
- 技能等级依次为 1、10、20、30、80、140。第二至第四招分别要求猎证、狼谷路口书和西井书。55 级可试用专精。第五招要求哨所解围及相应一转，第六招要求深海守卫凭证及同一路线二转。

## 十条成长路线

推荐加点表示每次升级时五点自由点的分配。下表中的 140 级面板含两阶常驻被动。路线内的每级明细见逐级属性表。
''')
    grid=[]
    for c in cards[::2]:
        a,b,d=c['Path']['Stages']
        grid.append([' → '.join(map(label,[a,b,d])),four(c['Plans'][1]),four(c['Plans'][2]),
                      boost(models[b]),boost(models[d]),c['Path']['Tactic']])
    text.append(table(['路线','80–139 级','140–200 级','一转被动','二转被动','战斗思路'],grid))
    text.append('### 140 级面板对照\n')
    text.append(table(['二转','性别','四维','幸运','生命','法力','攻击','护甲','第六招','全段伤害'],
        [[label(c['Path']['Stages'][2]),sex[c['Sex']],four(r['Axes']),r['Luck'],r['HP'],r['MP'],r['Attack'],r['Armor'],
          c['Skills'][5]['Name'],c['Trial140'][5]['Total']] for c in cards for r in [c['Rows'][139]]]))
    text.append('''伤害列使用服务端的同级普通怪参考护甲 148，假设所有段数命中一个静止目标，伤害浮动为 100%，不暴击、不格挡。只计技能表明确列出的攻击段，不计算条件增伤、附加触发、治疗量或控制收益。此列用于核对倍率，无法直接反映实战效率。

## 技能手册

倍率按每段攻击力计算，蓝耗按最大法力百分比向上取整，距离单位为格。命中时刻从前摇结束算起。男女专长已经计入下表。两行相同的技能参数合并展示。完整形状、宽度、命中上限、命中时刻和前后摇见技能参数表。

基础招式沿用当前野外数值，转职招式及被动是首轮方案。技能说明中的召唤、位移、护盾、控制、扩散和队友增益属于预期战斗行为，尚未接入联机结算。
''')
    growth=[]
    full=[]
    for job in range(1,6):
        builds=[c for c in cards if c['Job']==job]
        a=builds[0]['Path']['Stages'][0]
        text.append('### '+label(a)+'\n\n'+builds[0]['Resource']+'。初期每级建议加点 '+four(builds[0]['Plans'][0])+'。\n')
        unique={}
        for c in builds:
            keys=c['Path']['Stages']
            route=[label(k) for k in keys]
            g=sex[c['Sex']]
            for lv,r in enumerate(c['Rows'],1):
                t=int(lv>=80)+int(lv>=140)
                growth.append([*route,g,lv,route[t],data['TotalXP'][lv-1],5*(lv-1),*r['Axes'],r['Luck'],r['HP'],r['MP'],r['Attack'],r['Armor']])
            for i,s in enumerate(c['Skills']):
                learn=route[max(0,i-3)]
                trial=c['Trial140'][i]
                cd=s['CD']/20
                hits=len(s['Segs'])
                coeff=s['Coeff']/100
                reach=s['Reach']/1000
                cost=s['MP']/100
                dates='/'.join('%g'%(x/20) for x in s['Segs'])
                k=(s['ID'],s['Coeff'],s['CD'])
                if k not in unique:
                    unique[k]=[learn,s['Level'],s['Name'],set(),f'{coeff:g}% × {hits}',f'{cost:g}%',f'{cd:g}s',f'{reach:g}',s['Cap'],s['Effect']]
                unique[k][3].add(g)
                full.append([*route,g,s['No'],s['ID'],s['Name'],learn,s['Level'],coeff,hits,area(s),s['Cap'],reach,cost,cd,
                             s['Wind']/20,s['Rec']/20,dates,trial['Mana'],trial['Total'],s['Effect']])
        lines=sorted(unique.values(),key=lambda row:row[1])
        for row in lines:row[3]='共用' if len(row[3])>1 else next(iter(row[3]))
        text.append(table(['习得职业','等级','招式','性别','倍率 × 段数','蓝耗','冷却','射程','目标','用途'],lines))
    text.append('''## 模型与复现

[模型目录](../../models/careers/)收录 48 个 GLB。基础、一转、二转分别有 10、18、20 个。文件名后缀 `_m` 和 `_f` 表示男女，均使用 24 根 Bip01 骨骼、顶点色和独立武器网格。模型用于检查全身比例、服装形状和职业识别，保留进一步修模、专属动作和穿插处理的空间。

在仓库根目录执行下列命令。需要 Go、Python 3 与 Godot 4.4。导出图片时使用有图形设备的 Godot 进程。

```powershell
Push-Location ../yggdrasil/next/src/server
go test ./internal/next/...
go run ./cmd/career-atlas ../../doc/careers/atlas.json
Pop-Location
python -B next/tools/sync_data.py
python -B next/tools/careers/models.py
$godot = ".\\builds\\toolchain\\godot\\Godot_v4.4.1-stable_win64_console.exe"
& $godot --headless --path next/client/3d --script ../../tools/careers/studio.gd -- --check
& $godot --headless --path next/client/3d --script ../../tools/careers/studio.gd -- --exercise
& $godot --path next/client/3d --script ../../tools/careers/studio.gd -- --sheets
& $godot --path next/client/3d --script ../../tools/careers/studio.gd -- --sample
python -B next/tools/careers/book.py
```
''')
    assert len(growth)==4000 and len(full)==120 and len({r[5] for r in full})==39
    save_csv('growth.csv',['基础','一转','二转','性别','等级','当前职业','累计经验','自由点总额','力量','敏捷','体力','精神','幸运','生命','法力','攻击','护甲'],growth)
    save_csv('skills.csv',['基础','一转','二转','性别','技能槽','技能编号','招式','习得职业','等级','每段倍率%','段数','区域','目标上限','射程格','蓝耗%','冷却秒','前摇秒','后摇秒','命中偏移秒','140级蓝耗','140级参考伤害','设计效果'],full)
    records=[]
    for k,m in models.items():
        for i,suffix in enumerate(('_m','_f'),1):
            file=MODELS/(k+suffix+'.glb')
            buf=file.read_bytes()
            magic,ver,size,js,_=struct.unpack_from('<4sIII4s',buf)
            assert (magic,ver,size)==(b'glTF',2,len(buf))
            doc=json.loads(buf[20:20+js])
            bones=len(doc['skins'][0]['joints'])
            tri=sum(doc['accessors'][p['indices']]['count']//3 for mesh in doc['meshes'] for p in mesh['primitives'])
            assert bones==24 and tri>0
            records.append([label(m['Base']),m['Tier'],m['Name'],sex[i],file.name,bones,tri,size])
    save_csv('models.csv',['基础','转职次数','当前职业','性别','文件','骨骼','三角面','文件字节'],records)
    (BOOK/'README.md').write_text('\n'.join(text),encoding='utf8')
    print(len(growth),'level projections /',len(full),'skill slots /',len(records),'rigs')


if __name__=='__main__':
    publish()
    if len(sys.argv)==2:
        dest=Path(sys.argv[1])
        dest.parent.mkdir(parents=True,exist_ok=True)
        with zipfile.ZipFile(dest,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
            for p in sorted([*MODELS.glob('*.glb'),*BOOK.glob('*.csv'),BOOK/'atlas.json',*BOOK.glob('*.png')]):
                z.write(p,p.relative_to(ROOT))
            md=(BOOK/'README.md').read_text(encoding='utf8')
            md=re.sub(r'\[启动 Windows 3D 图鉴\].*?　·　','',md)
            md=md.replace('双击 `next/client/3d/Careers.cmd`','本压缩包为独立模型与数值资料包。交互预览需要完整工程，在工程里双击 `next/client/3d/Careers.cmd`')
            z.writestr('doc/careers/README.md',md)
        with zipfile.ZipFile(dest) as z:
            assert z.testzip() is None and len([n for n in z.namelist() if n.endswith('.glb')])==48
        print(dest,dest.stat().st_size)
