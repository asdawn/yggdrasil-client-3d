"""Low, relaxed carry. Repose the fitted bind mesh, preserving bone lengths."""
from math import sin, cos
from mesh import add, sub, mul, dot, unit, cross, Z
from grip import D, U, N


def swing(source, target):
    a, b = unit(source), unit(target)
    axis = cross(a,b)
    k = 1/(1+dot(a,b))

    def rotate(p):
        v = cross(axis,p)
        return add(add(p,v),mul(cross(axis,v),k))
    return rotate


def low_carry(m):
    arm, elbow, hand, sword = [m.bones[k] for k in ('Arm_R','Elbow_R','Hand_R','Sword')]
    shoulder, e0, w0, g0 = [m.rest[k] for k in (arm, elbow, hand, sword)]
    upper = swing(sub(e0,shoulder),(-.18,-.967,.18))
    lower = swing(sub(w0,e0),(-.50,-.644,.58))
    e = add(shoulder,upper(sub(e0,shoulder)))
    w = add(e,lower(sub(w0,e0)))
    # Index finger toward the guard. The palm faces back and the knuckles face out.
    blade = unit((.42,-.845,.37))
    palm = unit(cross(blade,(-.72,-.64,.38)))
    fingers = cross(palm,blade)
    guard = unit(cross(blade,Z))
    flat = cross(guard,blade)

    def frame(p, across, front):
        return add(mul(blade,dot(p,D)),add(mul(across,dot(p,U)),mul(front,dot(p,N))))

    def grasp(p):
        # Undo the axial roll of the earlier grip before aligning the hand.
        return frame(p,add(mul(palm,cos(.36)),mul(fingers,sin(.36))),
                     sub(mul(fingers,cos(.36)),mul(palm,sin(.36))))

    g = add(w,grasp(sub(g0,w0)))
    for (part,mat),(vertices,_) in m.groups.items():
        for i,(p,n,uv,c,joints,weights) in enumerate(vertices):
            if joints[0] == sword:
                p = add(g,frame(sub(p,g0),guard,flat))
                n = frame(n,guard,flat)
            elif joints[0] == hand:
                p = add(w,grasp(sub(p,w0)))
                n = grasp(n)
            elif arm in joints or elbow in joints:
                a = weights[joints.index(arm)] if arm in joints else 0
                b = weights[joints.index(elbow)] if elbow in joints else 0
                p = add(mul(p,1-a-b),add(mul(add(shoulder,upper(sub(p,shoulder))),a),
                                          mul(add(e,lower(sub(p,e0))),b)))
                n = unit(add(mul(n,1-a-b),add(mul(upper(n),a),mul(lower(n),b))))
            else:
                continue
            vertices[i] = p,n,uv,c,joints,weights
    m.rest[elbow],m.rest[hand],m.rest[sword] = e,w,g
    for parent,node in enumerate(m.nodes):
        for child in node.get('children',[]):
            m.nodes[child]['translation'] = sub(m.rest[child],m.rest[parent])
    print('Shoulder, elbow, wrist, grip, point:',shoulder,e,w,g,add(g,mul(blade,.94)))
