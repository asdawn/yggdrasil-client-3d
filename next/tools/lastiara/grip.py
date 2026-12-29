"""Bend the mirrored HM08 hand around the hilt. Coordinates are in the sword's rest frame."""
from math import cos, sin
from mesh import Z, add, clamp, cross, dot, mix, mul, sub, unit
RIGHT_WRIST = (-.309, .946, .197)

D = unit((-.391, -.89, .244))
U = unit(cross(D, Z))
N = cross(U, D)


def offset(a, b, c):
    return add(mul(D, a), add(mul(U, b), mul(N, c)))


GRIP = add(RIGHT_WRIST, offset(.026, .025, .065))

# Local coordinates of the open left hand, in the source mesh's decimetres.
LONG = unit((.398, -1.01, 1.11))
INWARD = unit(cross(LONG, (-.24, .24, .5)))
RADIAL = cross(INWARD, LONG)

# Location and length of the curl, lateral and depth centre lines, hilt station.
# Order follows the four connected finger islands of this specific HM08 cage.
FINGERS = [
    (.88, .70, .20, .27, -.105, .018, .028),
    (.87, .80, .00, -.096, -.123, -.038, .011),
    (.82, .72, -.192, -.39, -.151, -.041, -.006),
    (.75, .48, -.35, -.535, -.114, -.002, -.0215),
]


def ease(x):
    x = clamp(x)
    return x*x*(3.-2.*x)


def closed_hand(p, index):
    v = sub(p, (4.187, 1.499, 1.586))
    a, w, t = dot(v, LONG), dot(v, INWARD), dot(v, RADIAL)
    # The wrist stays inside the cuff. The back of the hand fans out above the grip.
    if a < 0:
        taper = .23+.77*ease(1+2*a)
        return add(RIGHT_WRIST, offset(.085*t*taper, .084*w*taper, .023*a))
    palm = (-.026+.041*ease(a/.91)+.084*t,
            -.025+.083*(w+.08*a)-.006*sin(clamp(a)*3.14),
            -.065+.086*a)
    if index < 1108 or (a > .58 and w < .11):
        digit = index//277 if index < 1108 else min(range(4),key=lambda j: abs(t-FINGERS[j][2]))
        start, length, t0, t1, w0, w1, x = FINGERS[digit]
        f = clamp((a-start)/length)
        theta = .25+f*(3.47 if digit != 3 else 2.89)
        radius = .026-.003*f - .087*(w-(w0+(w1-w0)*f))
        bent = (x+.10*(t-(t0+(t1-t0)*f))-.003*f,
                -radius*cos(theta), radius*sin(theta))
        local = mix(palm, bent, ease((a-start+.18)/.25))
    elif w > .03 and t > .18:
        # Oppose the thumb across the index finger, next to the guard.
        q = clamp((a-.43)/.55)
        alpha = 1.85*q
        u = w-(.133+.195*q)
        h = t-(.38+.195*q)
        thumb = (.048-.041*q*q+.092*h, -.019+.054*sin(alpha)+.078*u,
                 -.035+.060*q-.055*u+.038*h)
        local = mix(palm, thumb, ease((t-.18)/.22)*ease((a-.26)/.38)*ease((w-.03)/.16))
    else:
        local = palm
    return add(GRIP,offset(*local))


def relaxed_hand(x,y,z):
    v = sub((x,y,z),(4.187,1.499,1.586))
    a,w,t = (dot(v,b) for b in (LONG,INWARD,RADIAL))
    # Palm faces the thigh. Rotate the back of the hand toward the viewer.
    f = clamp((a-.75)/.9)
    w = .099*w + .017*f*f
    t = .093*t + .008*f*t
    return add((.309,.946,.125),(-.58*w-.815*t+.015*a-.009*f*f,
                                -.098*a+.007*t,.58*t-.815*w+.032*a-.018*f))


def turn_grip(p):
    a,b,c = (dot(sub(p,GRIP),axis) for axis in (D,U,N))
    return add(GRIP,offset(a,b*cos(.36)+c*sin(.36),c*cos(.36)-b*sin(.36)))


def firm_hand(p,index,carry=False):
    v = sub(p,(4.187,1.499,1.586))
    a,w,t = (dot(v,b) for b in (LONG,INWARD,RADIAL))
    if a < 0 and carry:
        # Keep the wrist section continuous and tuck the end of the forearm inside the cuff.
        f = min(-a,.59)
        scale = 1-.49*ease(f/.43)
        radial = (t-.07*f)*.088*scale
        depth = (w-.24*f)*.096*scale
        return turn_grip(add(RIGHT_WRIST,offset(radial-.067*f,depth+.010*f,-.070*f)))
    if a < 0:
        return add(turn_grip(closed_hand(p,index)),mul((.005,.037,-.021),ease(-a*2.3)))
    palm = (-.026+.036*ease(a/.91)+.09*t,
            -.025+.083*(w+.075*a)-.006*sin(clamp(a)*3.14),
            -.065+.084*a)
    if index < 1108 or (a > .58 and w < .11):
        digit = index//277 if index < 1108 else min(range(4),key=lambda j:abs(t-FINGERS[j][2]))
        start,length,t0,t1,w0,w1,_ = FINGERS[digit]
        f = clamp((a-start)/length)
        theta = .23+f*(3.56,3.63,3.48,3.06)[digit]
        radius = .025-.002*f-.09*(w-(w0+(w1-w0)*f))
        station = (.028,.009,-.009,-.026)[digit]
        bent = (station+.093*(t-(t0+(t1-t0)*f))-.003*f,
                -radius*cos(theta),radius*sin(theta))
        local = mix(palm,bent,ease((a-start+.20)/.26))
    elif w>.03 and t>.18:
        # Transport the two cross-section axes around the hilt without flattening the pad.
        axis = unit((.55,.195,.195))
        across = unit(cross((0,0,1),axis))
        depth = cross(axis,across)
        rel = (a-.43,w-.133,t-.38)
        q = dot(rel,axis)/.615
        u,h = dot(rel,across),dot(rel,depth)
        angle = 2.79*q
        thumb = (.048-.033*ease(q)+.114*h,
                 -.010+(.042+.10*u)*sin(angle),
                 .003-(.034+.10*u)*cos(angle))
        local=mix(palm,thumb,ease((t-.18)/.22)*ease((a-.26)/.38)*ease((w-.03)/.16))
    else:
        local=palm
    return turn_grip(add(GRIP,offset(*local)))
