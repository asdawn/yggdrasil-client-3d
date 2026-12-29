"""Two well spiders. Their distinct attacks share the eight-leg gait."""
from math import sin, cos, pi
from rig_mesh import Rig, add, sub, mul

IVORY = 'f3e5bd'


def striped(m, bone, rows, tones, n=7, axis=None, deform=None):
    """Pigment changes follow the rings of one mesh, including bent knees."""
    start = len(m.verts)
    assert len(rows)==len(tones)
    m.sweep(bone,tones[0],rows,n,axis,deform=deform)
    for i,tone in enumerate(tones):
        color = tuple((x/255)**2.2 for x in bytes.fromhex(tone))
        for j in range(n):
            k = start+i*n+j
            m.rgb[k] = mul(color,.83+.17*m.norms[k][1])


def carapace(m, small):
    if small:
        # A pale honey rim around a darker core suggests a thin shell
        # without alpha sorting in a pack or extra passes over a web.
        striped(m,'Abdomen',[(0,y,z,r,h) for y,z,r,h in [
                (.441,-.657,.089,.076),(.461,-.58,.233,.197),
                (.487,-.447,.342,.263),(.486,-.294,.343,.275),
                (.44,-.146,.267,.205),(.418,-.031,.107,.138)]],
                ['ffe2a2','d09157','96512c','b87841','dca45c','7b4935'],14,(0,0,1))
        for i in range(3):
            z = -.248-i*.117
            y = .721+.037*sin(i*2.7)
            for s in (-1,1):
                m.sweep('Abdomen','f1cd89',[(s*.088,y-.107,z,.042,.061),
                    (s*.121,y-.006,z-.052,.034,.035),
                    (s*.155,y+.12,z-.124,.005,.004)],5)
    else:
        # Wrap the bands into the silhouette itself. Detached ribs can clip
        # through this narrow shell as it arches under the overhead camera.
        stations = [(.56,-.986,.077,.054),(.573,-.878,.184,.133),
                    (.568,-.744,.259,.189),(.548,-.608,.316,.233),
                    (.526,-.464,.338,.261),(.465,-.302,.287,.233),
                    (.416,-.184,.172,.153)]
        rows,tones = [],[]
        for a,b in zip(stations,stations[1:]):
            for t,tone in [(0.,'42506d'),(.23,'8a9ebb'),(.59,'96a9c0'),(.77,'d7e4dc')]:
                y,z,r,h = add(mul(a,1.-t),mul(b,t))
                rows.append((0,y,z,r,h))
                tones.append(tone)
        rows.append((0,.407,-.04,.163,.109))
        def chevron(i,a,p):
            return add(p,(0,0,.066*abs(cos(a))))
        striped(m,'Abdomen',rows,tones+['32384a'],16,(0,0,1),chevron)
        for s,side in [(-1,'R'),(1,'L')]:
            tip = 'Spinner'+side
            root = (s*.074,.562,-.878)
            m.joint(tip,'Abdomen',root)
            striped(m,tip,[(*root,.071,.065),(s*.122,.629,-1.037,.076,.04),
                    (s*.176,.684,-1.158,.042,.024),(s*.273,.681,-1.272,.008,.007)],
                    ['455672','a4bbc9','dfebd9','718399'])
            # Radiating filaments blend back into the abdomen at their base.
            for j in range(3):
                m.sweep(tip,'e5e7d2',[(s*(.177+.049*j),.713-.038*j,-.636,.014,.012,1.),
                        (s*(.196+.032*j),.672-.023*j,-.84,.014,.013,.63),
                        (s*.195,.695,-1.18,.007,.006)],5)


def leg(m,small,s,side,i):
    tag = side+str(i)
    hip = (s*.167,.401,.283-i*.154)
    bow = sin(i*pi/3)
    knee = (s*(.54+.135*bow),.656 if small else .53,.496-.331*i)
    ankle = (s*(.721+.084*bow),.324,.639-.427*i)
    toe = (s*(.82+.15*bow),.014,.79-.54*i)
    m.joint('Hip'+tag,'Thorax',hip)
    m.joint('Shin'+tag,'Hip'+tag,knee)
    d = sub(knee,hip)
    shell,brace,tip = ('8b4d27',IVORY,'4b2822') if small else ('566887','97b1c3','272539')
    striped(m,'Hip'+tag,[(*add(hip,mul(d,t)),w,w*.92) for t,w in
            [(0,.084),(.32,.093),(.38,.09),(.65,.079),(.704,.073),(1.,.053)]],
            [tip,shell,brace,brace,shell,shell],6)
    striped(m,'Shin'+tag,[(*add(knee,mul(d,-.092)),.053,.048),(*knee,.072,.071),
            (*ankle,.048,.058),(*add(ankle,mul(sub(toe,ankle),.17)),.052,.047),
            (*toe,.009,.008)],[shell,tip,shell,brace if not small else shell,tip],6)
    m.oval('Shin'+tag,tip,knee,.073,6,3)


def well_spider(small):
    m = Rig()
    m.joint('Root',None,(0,0,0))
    m.joint('Thorax','Root',(0,.364,0))
    m.joint('Skull','Thorax',(0,.401,.244))
    m.joint('Abdomen','Thorax',(0,.424,-.208))
    shell = 'a76632' if small else '4c5b75'
    m.oval('Thorax',shell,(0,.419,.034),(.27,.21,.293),10,6)
    m.oval('Skull',shell,(0,.411,.301),(.228,.184,.193),10,5)
    m.oval('Skull','4d3428' if small else '272333',(0,.432,.391),(.207,.122,.125),9,4)
    carapace(m,small)
    for s,side in [(-1,'R'),(1,'L')]:
        for i in range(4):
            leg(m,small,s,side,i)
        for i,(x,y,z) in enumerate([(.041,.481,.506),(.102,.504,.476),(.154,.512,.427)]):
            m.oval('Skull','amber:e8a75d' if small else 'jade:8ad6eb',
                   (s*x,y,z),.026-.004*i,6,3)
        m.sweep('Skull',IVORY,[(s*.1,.41,.438,.049,.053),(s*.115,.327,.531,.057,.05),
                (s*.047,.235,.54,.004,.007)],7)
    m.save('spiderling' if small else 'silk_weaver',.55 if small else .87)


if __name__=='__main__':
    well_spider(True)
    well_spider(False)
