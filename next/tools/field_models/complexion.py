"""Angular portrait UVs keep fine detail attached to the cheek and brow."""
from math import atan2, pi, sin
from random import Random
from PIL import Image, ImageDraw, ImageFilter
from textiles import png


def portrait_uv(x,y,z):
    return (.5+atan2(x,max(.001,z))/3.6, min(1.,max(0.,(1.8-y)/.256)))


def complexion(role,brow):
    tone=tuple(bytes.fromhex(brow))
    rng=Random(205)
    older=role=="wizard"
    woman=role in ("moon","swordswoman")
    size=(512,384)
    image=Image.new("RGB",(size[0]*2,size[1]*2),"white")
    ink=ImageDraw.Draw(image,"RGBA")

    def point(angle,y):
        return ((.5+angle/360.)*image.width,(1800-y)*image.height/256.)

    for s in (-1,1):
        # Occlusion below cheekbones and along the nose.
        for i in range(430):
            x,y=rng.gauss(57,17),rng.gauss(1640,14)
            if rng.random()<.36:
                x,y=rng.gauss(12,4),rng.gauss(1652,9)
            a,b=point(s*x,y)
            ink.ellipse((a-9,b-7,a+9,b+7),(247,148,128,6) if woman else (178,137,111,3))
        if older:
            for k in range(3):
                for i in range(49):
                    t=i/48
                    x=54+19*t
                    y=1683+5*(k-1)*t-1.7*t
                    ink.line([point(s*x,y),point(s*(x+.8),y-.15)],(115,76,69,63-i),2)
            for i in range(75):
                t=i/74
                x=18+36*t
                y=1674-3.3*sin(t*pi)+1.5*t
                ink.line([point(s*x,y),point(s*(x+.7),y-.15)],(104,73,71,int(58*sin(pi*t))),2)
            for i in range(1350):
                x=rng.uniform(4,68)
                y=rng.gauss(1646-1.42*x,.79)
                if 17<x<30:
                    ink.line([point(s*x,y),point(s*(x+.27),y-.44)],(104,67,64,16),2)
        elif woman:
            for i in range(64):
                t=i/63
                x=19+38*t
                y=1682.4+6.5*sin(pi*t)+1.46*t
                ink.line([point(s*x,y),point(s*(x+.9),y-.15)],(182,98,112,int(73*sin(pi*t))),4)
        elif role=="paladin":
            # A short, irregular shadow across the jaw with individual
            # strands only readable at portrait distances.
            for i in range(3400):
                x=rng.uniform(0,126)
                y=rng.uniform(1578,1644)
                line=1601+.007*x*x-.000028*x**3
                if y>line+rng.gauss(0,5) or x>rng.gauss(112,6):
                    continue
                depth=min(1.,(y-1578)*.055)
                a=rng.uniform(.45,1.4)
                ink.line([point(s*x,y),point(s*(x-.43),y-a)],(67,53,59,int(depth*rng.uniform(22,79))),2)
            for i in range(310):
                x=rng.uniform(.35,28)
                y=1627-.011*x*x+rng.gauss(0,1.92)
                ink.line([point(s*x,y),point(s*(x+.56),y-.75)],(61,48,56,rng.randint(22,53)),2)

    # Reserve a neutral border for skin without a portrait UV, including hands.
    image=image.filter(ImageFilter.GaussianBlur(.63))
    ink=ImageDraw.Draw(image,"RGBA")
    for s in (-1,1):
        for i in range(545 if not woman else 350):
            t=rng.random()
            x=13+52*t
            y=1697+8*sin(t*2.64)+1.1*t-2.*t**5
            y+=rng.uniform(-2.65,1.7)*(1.-.67*t*t)
            if woman:
                y=1699+.74*(y-1697)+.5*t
            length=rng.uniform(1.3,4.8)
            h=(1.-t*2.)*2+rng.uniform(-.6,.36)
            opacity=min(1.,.24+8*t,5*(1.-t))
            ink.line([point(s*x,y),point(s*(x+.42*length),y+.66*h),
                      point(s*(x+length),y+h)],(*tone,int(opacity*rng.uniform(81,182))),2)
    return png(image.resize(size,Image.Resampling.LANCZOS))
