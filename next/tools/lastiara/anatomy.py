"""Sculpted proportions and smooth, continuous skin adapted from the HM08 template."""
import gzip
import json
from collections import defaultdict
from math import exp
from pathlib import Path

from mesh import O, add, sub, unit, cross, mix, mul, dot, clamp
from rig import between, wrist
from grip import closed_hand, relaxed_hand, firm_hand

BASE = json.loads(gzip.decompress(Path(__file__).with_name("hm08.json.gz").read_bytes()))


def average(items):
    return tuple(sum(c)/len(c) for c in zip(*items))


def subdivide(points, faces):
    """One Catmull-Clark refinement pass, interpolating pigmentation across the same cage."""
    edges, incident, neighbors = defaultdict(list), defaultdict(list), defaultdict(list)
    centers = []
    for i, face in enumerate(faces):
        centers.append(average([points[j] for j in face]))
        for a, b in zip(face, face[1:]+face[:1]):
            edges[min(a,b), max(a,b)].append(i)
            incident[a].append(i)
    out = points[:] + centers
    mid = {}
    for (a,b), pair in edges.items():
        edge = average([points[a],points[b]])
        neighbors[a].append(edge)
        neighbors[b].append(edge)
        mid[a,b] = mid[b,a] = len(out)
        out.append(average([points[a],points[b],*(centers[j] for j in pair)]) if len(pair)==2 else edge)
    for v, indices in incident.items():
        n = len(indices)
        if n == len(neighbors[v]) and n > 2:
            centroid = average([centers[j] for j in indices])
            edges_center = average(neighbors[v])
            out[v] = mix(points[v],mix(centroid,edges_center,2/3),3/n)
    quads = []
    for i, face in enumerate(faces):
        for j, a in enumerate(face):
            quads.append((a,mid[a,face[(j+1)%4]],len(points)+i,mid[face[j-1],a]))
    return out, quads


def bell(x,y,cx,cy,rx,ry):
    return exp(-((x-cx)/rx)**2-((y-cy)/ry)**2)


def sculpt(x,y,z,festival=False,mature=False):
    # The same deformation is applied to lid anchors and the eye inserts.
    u = abs(x)
    s = (-1 if x < 0 else 1) * clamp(u/.119)
    rest = (x,y,z)
    if y > 5.51 and z > .55:
        orbit = bell(u,y,.289,6.603,.26,.179) * clamp((z-.77)*4)
        jaw = bell(u,y,.38,5.88,.28,.315)
        nose = bell(u,y,.0,6.315,.173,.19)*clamp((z-1.13)*5.)
        mouth = bell(u,y,.0,6.016,.265,.105)*clamp((z-1.1)*5.)
        x += s*(.198*(u-.286)*orbit-.067*jaw-.174*u*nose+.055*u*mouth)
        y += (.23*(y-6.603)+.036*(u-.29))*orbit+.005*nose-.092*(y-6.02)*mouth
        y += .035*bell(u,y,.221,6.015,.161,.112)
        z += .028*orbit-.056*nose-.034*mouth+.021*bell(u,y,.4,6.35,.23,.18)
        if festival:
            # A softer jaw, fuller eyes and a less prominent nasal bridge for the second costume.
            x+=s*(.27*(u-.285)*orbit-.024*jaw-.06*u*mouth)
            y+=.47*(y-6.603)*orbit+.073*bell(u,y,0,5.68,.68,.43)
            z-=.049*nose+.034*bell(u,y,0,6.54,.132,.28)
            z+=.048*bell(u,y,.47,6.289,.245,.231)
        else:
            # Shorten the lower face without moving the pupil centres or the crown.
            cheek = bell(u,y,.42,6.26,.33,.28)
            x += s*(.208*(u-.286)*orbit-.008*jaw-.137*u*mouth)
            y += .32*(y-6.603)*orbit-.028*bell(u,y,.215,6.022,.155,.10)
            y -= .21*(y-6.015)*mouth
            z += .048*cheek-.059*nose-.046*mouth-.029*bell(u,y,.0,6.49,.20,.27)
            y += .142*clamp((6.51-y)/.895)*clamp((z-.55)*2.)
            if mature:
                x += s*(-.188*(u-.286)*orbit+.015*jaw+.16*u*mouth)
                y -= .25*(y-6.603)*orbit+.082*clamp((6.51-y)/.895)
                z += .065*nose+.032*mouth-.046*cheek+.018*bell(u,y,.0,6.49,.2,.27)
            weight = clamp((rest[1]-5.51)*4.5)*clamp((rest[2]-.55)*2.8)
            x,y,z = mix(rest,(x,y,z),weight*weight*(3.-2.*weight))
    # Blend shoulder and head scales through the neck.
    h = clamp((y-5.06)*2)
    w = (.093+.022*h)*(1-.134*bell(u,y,.0,5.42,.58,.5))
    x *= w
    yy = 1.603+.111*(y-6.61)
    zz = (z-.14)*.096 + h*(z*.015-.022)
    if y < 4.7:
        x *= 1-.13*clamp((4.70-y)/.62)
    return x, yy, zz


def color(p, hand=False, festival=False):
    x,y,z,r,g,b = p
    u=abs(x)
    # Match the warm key light. Soft occlusion at the hairline, neck and under the jaw.
    tint=(r/247.,g/253.,b/249.)
    if not hand:
        cheek=bell(u,y,.434,6.365,.229,.154)
        socket=bell(u,y,.32,6.664,.192,.093)
        rim=bell(u,y,.0,6.008,.23,.084)*clamp((r-g-26)/52)*clamp((z-1.15)*6)
        tint=mix(tint,(.96,.601,.535),cheek*.32)
        tint=mix(tint,(.31,.14,.17),socket*(.18 if festival else .062))
        tint=mix(tint,(.787,.242,.26),rim*(.63 if festival else .23))
        if not festival:
            tint=mix(tint,(1.,.76,.64),rim*.21+.08)
        shade=1-.19*bell(u,y,.0,5.535,.47,.29)-.28*clamp((y-6.86)*2.3)
        if z < .85 and y>5.72:
            shade*=.89
        tint=mul(tint,shade)
    if festival:
        tint=mix(tint,(1.,.854,.804),.19 if not hand else .17)
    return tuple(clamp(t*1.079)**1.045 for t in tint)


def palm(x,y,z):
    # Change the direction of the wrist from the source A-pose to a relaxed hand at the hip.
    d=(x-4.187,y-1.499,z-1.586)
    along=unit((.398,-1.01,1.11))
    side=unit(cross(along,(-.24,.24,.5)))
    thumb=cross(side,along)
    a=dot(d,along)
    w=dot(d,side)
    t=dot(d,thumb)
    # Once the hand runs into the bracer, draw the concealed forearm into its axis.
    if a < 0:
        return add(wrist(1),(.081*w+.019*a-.024*t,-.087*a+.01*t,.084*t+.046*a+.009*w))
    return add(wrist(1), (.093*w-.021*t-.026*max(0,a-.87)**2+.009*a,
                          -.09*a+.021*t,.09*t+.025*a+.019*w))


def bust_weights(p):
    if p[1]>1.45:
        return between('Head','Neck',1.505,1.45)(p)
    if abs(p[0])>.127:
        w=clamp((abs(p[0])-.127)*14)*clamp((1.422-p[1])*12)
        return [('Chest',1-w),('Arm_R' if p[0]<0 else 'Arm_L',w)]
    return between('Neck','Chest',1.45,1.397)(p)


def anatomy(m, hand=False, gripping=False, part=None):
    mature = getattr(m,'mature',False)
    verts, faces = BASE['hand' if hand else 'bust']
    if gripping:
        # Mirror before subdivision so each knuckle bends as a continuous surface.
        bend = (lambda p,i: firm_hand(p,i,getattr(m,"carry",False))) if mature else closed_hand
        verts = [(*bend(p, i),*p) for i,p in enumerate(verts)]
        faces = [q[::-1] for q in faces]
    if not m.field:
        verts, faces = subdivide(verts,faces)
        if getattr(m, "couture", False):
            verts, faces = subdivide(verts,faces)
    if gripping:
        points = [p[:3] for p in verts]
        verts = [p[3:] for p in verts]
    else:
        deform = (relaxed_hand if mature else palm) if hand else lambda x,y,z:sculpt(x,y,z,m.festival,mature)
        points = [deform(*p[:3]) for p in verts]
    normals = [O]*len(points)
    surface, tris = [], []
    for a,b,c,d in faces:
        n = cross(sub(points[c],points[a]),sub(points[d],points[b]))
        for v in (a,b,c,d):
            normals[v] = add(normals[v],n)
        tris += [a,b,c,a,c,d]
        if not hand and points[a][1] > 1.57 and points[a][2]>.05:
            surface.extend([(points[a],points[b],points[c]),(points[a],points[c],points[d])])
    mesh, indices = m.groups[part or ('Costume' if m.field else ('Hands' if hand else 'Portrait')), 'Complexion']
    first=len(mesh)
    for i,p in enumerate(points):
        weights=[('Hand_R' if gripping else 'Hand_L',1.)] if hand else bust_weights(p)
        joints = [m.bones[b] if w>0 else 0 for b,w in weights]+[0]*4
        factors = [w for b,w in weights]+[0.]*4
        n=unit(normals[i])
        if not hand and p[1]>1.485 and p[2]>.059:
            # Wrap the cheek light like porcelain, without flattening the silhouette.
            soft=unit((p[0]*12.7,(p[1]-1.597)*9.1,(p[2]-.025)*9.3))
            blend=(.35 if mature else .49 if m.festival else .53)*clamp((p[2]-.061)*28)*clamp((p[1]-1.485)*34)
            n=unit(mix(n,soft,blend))
        mesh.append((p,n,(0.,0.),color(verts[i],hand,m.festival),joints[:4],factors[:4]))
    indices.extend(first+i for i in tris)
    return surface
