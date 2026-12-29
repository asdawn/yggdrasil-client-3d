"""Field portraits, reusing the CC0 anatomical cage and lids in tools/lastiara."""
from math import exp, sin
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'lastiara'))
from mesh import Model, O, clamp, unit, rgb, mix
from portrait import head
from complexion import complexion, portrait_uv
from cast import HEAD, NECK, GOLD, SIDE

# Skin tone, brow and iris. Pigmentation is shared across all mesh densities.
PALETTE = {
    "paladin": ("e3bda9", "2b1e1c", ("150f13","76492a","dda953")),
    "swordswoman": ("fbd8c6", "592b28", ("0e1826","186e72","7be1ce")),
    "wizard": ("e5c8be", "75737c", ("130c25","5b52ad","b9dfff")),
    "moon": ("ffdfd3", "644f5a", ("190f25","134d99","88ecff")),
    "assassin": ("cf997f", "2b1a20", ("100e12","965121","ffca57")),
}


def face(actor):
    """Keep the two field head joints and the existing jacket/collar seam."""
    source=Model(field=True)
    source.mature=True
    for name in ("Head","Neck","Chest","Arm_R","Arm_L"):
        source.bone(name,None,O)
    tone,brow,iris=PALETTE[actor.output]
    head(source,iris)
    wizard=actor.output=="wizard"
    actor.textures["skin"]=complexion(actor.output,brow)
    w=actor.woman
    veil=actor.output=="assassin"
    moon=actor.output=="moon"
    head_id=actor.joints[HEAD][0]
    neck_id=actor.joints[NECK][0]
    scale={"paladin":(1.08,1.026,1.),"wizard":(1.052,1.014,1.),"assassin":(.988,1.02,.972),
           "moon":(.967,.944,.938),"swordswoman":(.972,.971,.96)}[actor.output]
    jaw_width=-.017 if moon else -.028 if w else .051 if veil else .116
    pigment=rgb(tone)
    for (_,material),(vertices,indices) in source.groups.items():
        if material=="Brows":
            continue
        finish="iris" if material=="Ivory" else "skin"
        faces=actor.parts.setdefault(finish,[])
        remap={}
        for i,(p,normal,_,tint,*_) in enumerate(vertices):
            x,y,z=p
            # The tunic already has the upper chest. End the neck below its collar.
            if y<1.443:
                continue
            cheek=exp(-((abs(x)-.037)/.027)**2-((y-1.574)/.022)**2)
            jaw=exp(-((y-1.528)/.033)**2)*clamp((z+.03)*18)
            weight=clamp((1.513-y)/.066)*clamp((.082-z)/.035)
            depth=z*scale[2]-.012*(1.-weight)
            front=clamp((z-.04)*13.)
            mouth=exp(-((y-1.538)/.014)**2-(x/.027)**4)*front
            bridge=exp(-((y-1.579)/.034)**2-(x/.012)**2)*front
            px=x*(scale[0]+jaw_width*jaw+(.02 if w else .19)*mouth+(.04 if w else .17)*bridge)
            py=1.683+(y-1.603)*scale[1]
            socket=exp(-((abs(x)-.032)/.028)**2-((y-1.603)/.017)**2)*front
            py-=(.03 if moon else .1 if w else .155)*(y-1.603)*socket
            if not w:
                brow_bone=exp(-((abs(x)-.036)/.027)**2-((y-1.62)/.011)**2)*front
                depth+=.0062*bridge+.0038*brow_bone
                py-=.38*(y-1.538)*mouth+.0052*jaw*front
                py-=.0035*exp(-((abs(x)-.05)/.019)**2-((y-1.621)/.013)**2)*front
            if w:
                depth-=.0015*cheek*front
                py+=jaw*.0024*front+(.002 if moon else -.001)*mouth*(x/.019)**2
            elif wizard:
                depth-=.0029*cheek*front
                py-=jaw*.003*front
            else:
                depth+=.002*jaw*front
            if material=="Complexion":
                color=tuple(min(1.,v*c*k) for v,c,k in zip(pigment,tint,(1.10,1.32,1.45)))
                color=mix(color,rgb("b14041" if w else "993f35"),
                          .55*clamp((z-.098)*80)*exp(-((y-1.538)/.009)**2-(x/.023)**4))
                if not w and z>.006:
                    color=mix(color,tuple(v*.76 for v in pigment),.66*mouth)
                    if veil:
                        cheek_line=1.512+.166*abs(x)+10.7*x*x
                        beard=clamp((cheek_line-y)*82.)*clamp((y-1.483)*60.)
                        moustache=exp(-((y-1.55+7.*x*x)/.0054)**2-(x/.033)**4)
                        beard=max(beard,moustache)*clamp((.092-abs(x))/.014)
                        if abs(x)<.024 and 1.528<y<1.545:
                            beard=0.
                        beard*=clamp((z-.016)*32.)*.14
                        color=mix(color,rgb("382825"),beard*(.83+.15*sin(i*31)))
                    else:
                        # Diffuse roots along the jaw. Avoid isolated speckles
                        # on the low-resolution lower cheek and exposed lip.
                        edge=1.533-.019*exp(-((abs(x)-.019)/.022)**2)+.054*(x/.075)**4
                        beard=clamp((edge-y)*46.)*clamp((y-1.474)*37.)
                        beard*=clamp((z-.006)*24.)*clamp((.091-abs(x))/.018)
                        upper=exp(-((y-1.551+6*x*x)/.008)**2-(x/.028)**4)
                        root=.27*beard+.11*upper
                        color=mix(color,rgb("79757c" if wizard else "4e4442"),root)
                    if wizard:
                        fold=exp(-((abs(x)-.039)/.022)**2-((y-1.591)/.0038)**2)
                        color=tuple(v*(1.-.27*fold) for v in color)
            elif material=="Ivory":
                radius=((abs(x)-.0331)**2+(y-1.60372)**2)**.5
                if radius<.0071 and tint!=(1.,1.,1.):
                    color=mix(rgb("120f15"),tint,.64*clamp((radius-.0029)/.0021))
                else:
                    color=tint
            else:
                color=rgb({"Lips":"b0635a","Lashes":"281419" if w else "6b4947"}[material])
            remap[i]=len(actor.verts)
            if material=="Complexion":
                actor.uv[len(actor.verts)]=portrait_uv(px,py,depth)
            actor.verts.append((px,py,depth))
            actor.rgb.append(color)
            actor.norms.append(unit(tuple(n/s for n,s in zip(normal,scale))))
            actor.bones.append((head_id,neck_id,0,0))
            actor.weights.append((1.-weight,weight,0.,0.))
        for start in range(0,len(indices),3):
            tri=indices[start:start+3]
            if all(i in remap for i in tri):
                faces.append(tuple(remap[i] for i in tri))

    if w:
        for s in SIDE:
            actor.oval(HEAD,GOLD,(s*.084,1.641,.005),.006,8,4)
            actor.oval(HEAD,"gem:699bd5" if moon else "gem:24b58a",
                       (s*.084,1.626,.005),(.004,.012,.004),7,4)
    actor.oval(HEAD,"skin:421f27",(0,1.621 if w else 1.614,.076),(.015,.004,.005),10,4)
