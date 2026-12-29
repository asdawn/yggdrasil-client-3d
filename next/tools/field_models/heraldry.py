"""Small, seamless-at-the-hem heraldic colour plates for the skinned garments."""
from math import atan2, cos, hypot, sin, tau
from struct import pack
from zlib import compress, crc32

# Cloth, illuminated thread, aged edging. Motifs occupy the middle third of
# the unwrapped mantle, visible on the back in the follow camera.
DYES = {
    'ice_queen': ('123778', 'c8ffff', '5dcdf4'),
    'paladin': ('214b91', 'ffe39a', 'c98a39'),
    'shield': ('153c76', 'ffe8a4', 'c58c46'),
    'swordswoman': ('98263c', 'ffe5a9', 'd19a54'),
    'wizard': ('222552', 'f7cb71', '9774b6'),
    'moon': ('667cc0', 'fff9de', 'c6e6ff'),
    'assassin': ('a72c30', 'ffe29c', 'd28742'),
}


def insignia(key, x, y):
    """Embroidered crests, in local coordinates with Y pointing up."""
    r, a = hypot(x,y), atan2(x,y)
    if key == 'ice_queen':
        angle=(a+tau/12)%(tau/6)-tau/12
        branch=r*cos(angle)
        return (abs(sin(angle))*r<.048 and r<1.09 or
                abs(branch-.62-abs(sin(angle))*r)<.062 and .52<r<.98 or
                abs(branch-.32-abs(sin(angle))*r)<.041 and .24<r<.68 or .17<r<.24)
    if key == 'moon':
        if hypot(x,y-.48) < .15 or (r < .82 and hypot(x,y-.32) > .67):
            return True
        return abs(x)+abs(y-.06)*.55 < .13 or .92 < r < .96
    if key == 'wizard':
        return (.70 < r < .79 or .92 < r < .957 or r < .255 or
                abs(sin(3*a))*r < .053 and r < 1.05 or
                abs(sin(3*a+1.57))*r < .033 and .36 < r < .92)
    if key == 'swordswoman':
        return (.48 < r < .6 or r < .33 or .43 < r < .64+.38*cos(8*a)**6)
    if key == 'assassin':
        return .41 < abs(x)+.61*abs(y) < .54 or abs(x)+.45*abs(y) < .16
    # Winged blade and swept guard. The negative space separates each quill.
    u=abs(x)
    if u < .13*(1-abs(y-.19))+.035 and -.87 < y < 1.08:
        return True
    if abs(y+.19-.38*u) < .059 and u < .55:
        return True
    return any(.15 < u < .95-i*.144 and
               abs(y-(.26+.43*u-.191*i)) < .096*(1.23-u) for i in range(3))


def embroidery(key, dye=None):
    """Generate an embedded 256² RGB PNG using only the standard library."""
    ground, thread, braid = [bytes.fromhex(c) for c in DYES[dye or key]]
    out=bytearray()
    for j in range(256):
        out.append(0)
        v=(j+.5)/256
        for i in range(256):
            u=(i+.5)/256
            x=(u-.5)*(2.58 if key=='shield' else 5.2)
            y=(.43-v)*(3.1 if key=='shield' else 4.35)
            if key=='assassin':
                x*=1.45
            edge=min(u,1-u,v,1-v)
            band=.036-abs(.036-edge)
            color=ground
            k=.84+.10*cos(19*x+2*sin(4*y))+.045*cos(45*x+y)
            k+=.055*sin((i+j)*1.93)+.036*cos((i-j)*.68)
            if key=='shield':
                # An embossed metal charge now sits over the dyed face.
                r=hypot(x,y+.1)
                a=atan2(x,y+.1)
                k*=.92+.09*cos(14*a)+.054*cos(35*r)
                if .708<r<.729 or (.645<r<.674 and sin(36*a)>.09):
                    color=braid
                    k*=.88
            elif edge<.012 or .043<edge<.055 or .068<edge<.075:
                color=braid
            elif band>.018 and (i+j)%13<6:
                color=thread
            elif insignia(key,x,y):
                color=thread
                k=1+.095*cos(13*x+7*y)+.032*sin(i*2)
            elif abs(abs(x)-1.02)<.065 and abs(y)<.9 and cos(19*y)>.19:
                color=braid
            elif abs(.84-v-.089*abs(sin(tau*4*u)))<.012:
                color=thread
            elif abs(sin(12*x+8*y))+abs(sin(12*x-8*y))<.52:
                k*=1.24
            k*=min(1,.6+v*2.5)
            out.extend(min(255,round(c*k)) for c in color)
    def chunk(tag,data):
        return pack('>I',len(data))+tag+data+pack('>I',crc32(tag+data))
    return (b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',pack('>IIBBBBB',256,256,8,2,0,0,0))+
            chunk(b'IDAT',compress(out,9))+chunk(b'IEND',b''))
