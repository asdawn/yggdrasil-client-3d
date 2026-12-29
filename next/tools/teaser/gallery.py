"""Export a self-contained character gallery and a bundle of individual JPGs."""
from pathlib import Path
import json, base64, zipfile
from html import escape

HERE=Path(__file__).resolve().parent
OUT=HERE.parents[1]/"doc"/"cast"
groups=json.loads((HERE/"cast.json").read_text(encoding='utf-8'))
text="""<!doctype html><html lang=zh-CN><meta charset=utf-8><meta name=viewport content="width=device-width,initial-scale=1">
<title>遗迹传说　人物图鉴</title>
<style>
*{box-sizing:border-box}body{background:#0d1721;color:#f8ecd5;max-width:1380px;margin:auto;padding:3vw;font-family:"Microsoft YaHei",sans-serif}
h1{font: clamp(28px,4vw,52px) KaiTi;margin:10px 0 15px}h2{font:30px KaiTi;border-bottom:1px solid #746046;padding-bottom:12px}
a{color:#ebcc88;text-underline-offset:6px}p{color:#c4cfd4;line-height:1.9}small{color:#deb571;letter-spacing:.32em}
nav{display:flex;gap:20px;flex-wrap:wrap;align-items:center}input{border:1px solid #816f4b;color:white;padding:12px;background:#152937;font-size:16px}
.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(250px,100%),1fr));gap:18px}
button{padding:0;border:0;cursor:zoom-in;background:none;max-width:445px}img{width:100%;display:block}dialog{padding:0;border:1px solid #b7995c;background:#09151e;color:white;max-width:98vw}
dialog::backdrop{background:#060b11eb}dialog img{max-height:92vh;object-fit:contain;cursor:zoom-out}
button:hover{outline:2px solid #e7bd71}footer{margin:36px 0}section{scroll-margin-top:16px}
</style><main><small>RELIQUIA　 /　PC 3D</small><h1>遗迹传说　人物图鉴</h1>
<p>点图查看大图，按左右方向键切换，按 Esc 返回。精灵主城与魔法城的药商、铁匠各共用一套造型。菲洛以委托看板出现。储备设计和高清造型仅供欣赏。</p>
<nav><input id="find" placeholder="查找姓名、职业或造型" aria-label="查找人物">"""
for key,title,_,rows in groups:
    text+=f'<a href="#{key}">{title}</a>'
text+="</nav>"
seen=set()
for key,title,_,rows in groups:
    text+=f'<section id="{key}"><h2>{title}</h2><div class="cards">'
    for file,name,sub in rows:
        if file in seen or (key=='Studies' and file=='treasure') or (key=='NPC' and file=='board'): continue
        seen.add(file)
        data=base64.b64encode((OUT/"cards"/(file+".jpg")).read_bytes()).decode()
        text+=f'<button><img loading="lazy" src="data:image/jpeg;base64,{data}" alt="{escape(name+" "+sub)}"></button>'
    text+='</div></section>'
text+="""<p id="empty" hidden>没有找到对应的角色，请换个名字。</p></main>
<dialog><img alt="人物大图"></dialog>
<script>
const cards=[...document.querySelectorAll("button")],box=document.querySelector("dialog"),field=document.querySelector("#find")
let on
function show(i){on=i;box.firstChild.src=cards[i].firstChild.src;box.firstChild.alt=cards[i].firstChild.alt;if(!box.open)box.showModal()}
cards.forEach((c,i)=>c.onclick=()=>show(i))
box.onclick=()=>box.close()
box.onkeydown=e=>{if(!["ArrowRight","ArrowLeft"].includes(e.key))return
let i=on;do{i=(i+cards.length+(e.key=="ArrowRight"?1:-1))%cards.length}while(cards[i].hidden);show(i)}
field.oninput=()=>{cards.forEach(c=>c.hidden=!c.firstChild.alt.includes(field.value.trim()))
document.querySelectorAll("section").forEach(s=>s.hidden=!s.querySelector("button:not([hidden])"))
document.querySelector("#empty").hidden=cards.some(c=>!c.hidden)}
</script></html>"""
assert len(seen)==39
(OUT/"index.html").write_text(text,encoding="utf8")
with zipfile.ZipFile(OUT/"Reliquia-Cast.zip","w",compression=zipfile.ZIP_STORED) as bag:
    for key,title,_,rows in groups:
        bag.write(OUT/(key+".jpg"), title+".jpg")
        for file,name,sub in rows:
            if file not in seen:continue
            bag.write(OUT/"cards"/(file+".jpg"),"单张/"+name+"_"+sub+".jpg")
            seen.remove(file)
print("Saved 39 cards and 5 sheets")
