"""Pack only the documented art, offline viewers, indexed GLBs and optional PC captures."""
import argparse
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZIP_DEFLATED
import model_book as book

SCREENS = [
    ('3look/greenmarch', '精灵弓手 · 荆棘林地'),
    ('1look/grassland', '战士 · 农田'),
    ('2look/shadowmoor', '法师 · 暮影荒原'),
    ('90look/grassland', '英灵 · 状态恢复'),
    ('3look/inventory', '随身物品'),
    ('3look/equipment', '装备栏'),
    ('1look/vault', '城镇仓库'),
    ('2look/system', 'Esc 系统菜单')
]


def bundle(screens):
    for name in ['world_catalog','art_catalog','model_book']:
        subprocess.run([sys.executable,'-B',(book.CORE if name == 'world_catalog' else book.ROOT)/'tools'/(name+'.py'),'--check'],check=True)
    models=book.sources()
    paths=[path.relative_to(book.ROOT).as_posix() for path in models.values()]
    paths.extend(f'doc/models/plates/{key}-{kind}.webp' for key in models for kind in book.POSES)
    for section,names in {
        'models':'index.html data.js README.md stamps.json',
        'world':'index.html zones.csv items.csv item_art.csv monsters.csv spawns.csv crossings.csv drops.csv world.json',
        'art':('index.html data.js characters.csv monsters.csv production.csv item_art.csv zones.csv '
               'boards/triad.png boards/myth.png boards/biomes.png boards/beasts.png boards/relics.png '
               'runes/tengwar.png runes/equipment.png runes/README.md')
    }.items():
        paths.extend('doc/'+section+'/'+name for name in names.split())
    target=book.ROOT.parent/'builds'/'Reliquia-Model-Studio.zip'
    target.parent.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=target.parent) as tmp:
        archive=Path(tmp)/target.name
        with ZipFile(archive,'w',compression=ZIP_DEFLATED,compresslevel=6) as z:
            for name in paths:
                source = (book.CORE if name.startswith("doc/world/") else book.ROOT)/name
                if name in ("doc/world/index.html", "doc/models/index.html"):
                    html = source.read_text(encoding="utf8")
                    for repo in ("yggdrasil", "yggdrasil-client-3d"):
                        html = html.replace(f"../../../../{repo}/next/doc/", "../")
                    z.writestr(name, html.encode("utf8"))
                else:
                    z.write(source, name)
            shots=[]
            if screens:
                for i,(file,title) in enumerate(SCREENS):
                    path=f'ui/{i}.png'
                    z.write(screens/('preview'+file+'.png'),path)
                    shots.append(f'<a href="{path}"><img src="{path}" alt="{title}">{title}</a>')
            z.writestr('index.html',f"""<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>遗迹传说 · 美术图册</title>
<style>
body{{font:16px/1.7 system-ui;background:#0c141c;color:#cdd9de;margin:5vh auto;padding:0 4vw;max-width:1250px}}
h1,h2{{font-family:serif;color:#f5cd88;letter-spacing:.08em}}a{{text-decoration:none;color:#abdcd9}}
nav,main{{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,305px),1fr));gap:16px}}
nav a,main a{{background:#15212c;padding:16px;border:1px solid #34444d}}a:hover{{border-color:#d9af71;color:#fff}}
strong{{display:block;font-size:22px;color:#efd59b}}img{{display:block;width:100%;margin-bottom:8px}}
main{{grid-template-columns:repeat(auto-fit,minmax(min(100%,480px),1fr))}}
</style>
<h1>✧　遗迹传说　/　美术图册</h1>
<nav><a href="doc/models/index.html"><strong>模型图册 ↗</strong>{len(models)} 套模型 · 三视图、结构与材质</a>
<a href="doc/art/index.html"><strong>美术设定 ↗</strong>人物、怪物、道具与场景原画</a>
<a href="doc/world/index.html"><strong>世界图册 ↗</strong>地图、怪物分布与掉落清单</a></nav>
<p>按物品编号或名称查找共用模型。标有「设计预览」的造型尚未开放。模型和实机界面为 Beta 阶段效果。</p>
{'<h2>PC 实机画面</h2>' if shots else ''}<main>{''.join(shots)}</main>
<p>请保持目录结构完整。图册与模型可离线打开。本包不含游戏程序及存档。</p></html>""")
        with ZipFile(archive) as z:
            damaged=z.testzip()
            if damaged: raise ValueError(damaged)
            if len(set(z.namelist()))!=len(paths)+len(shots)+1:
                raise ValueError('Duplicate entries in model archive')
        archive.replace(target)
    print(target,round(target.stat().st_size/1048576,2),'MiB')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--shots',type=Path,help='Optional folder containing preview{job}look test capture directories')
    bundle(parser.parse_args().shots)
