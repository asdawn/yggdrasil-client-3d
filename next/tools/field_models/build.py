"""Original small field meshes. Right-handed metres, +Y up, +Z forward."""
from math import sin,cos,tau,sqrt
from pathlib import Path
import json,struct

OUT=Path(__file__).resolve().parents[2]/'art/3d/field'
OUT.mkdir(exist_ok=True,parents=True)
gold='d59a45'; light='ffda82'; brass='96602d'; bronze='b36a32'
iron='334659'; ink='142131'; black='251d22'; red='962839'; ruby='ef3844'
hide='643b2b'; bark='45262a'; ivory='f7e6bb'; steel='a6cccf'; jade='176963'
mint='57d9bf'; pine='234f44'; moss='598251'; silk='eee6d7'; skin='e5a477'
hair='e7ac47'; shade='97571f'; blue='184d63'
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def mul(a,f):return tuple(x*f for x in a)
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def norm(a):return mul(a,1/max(1e-10,sqrt(dot(a,a))))
def cross(a,b):return tuple(a[i-2]*b[i-1]-a[i-1]*b[i-2] for i in range(3))
def lin(x):return ((x+.055)/1.055)**2.4 if x>.04045 else x/12.92
def color(c,k):
 return tuple(lin(min(1,k*int(c[i:i+2],16)/255)) for i in (0,2,4))
class Mesh:
 def __init__(self):self.v=[];self.n=[];self.c=[]
 def face(self,pts,c,k=1):
  for i in range(1,len(pts)-1):
   a,b,d=pts[0],pts[i],pts[i+1]
   n=norm(cross(sub(b,a),sub(d,a)))
   if dot(n,n)<.1:continue
   for p in (a,b,d):
    self.v.append(p);self.n.append(n)
    # Paint a restrained edge-to-recess value gradient into each facet.
    vertical=(p[1]-min(a[1],b[1],d[1]))/max(.014,max(a[1],b[1],d[1])-min(a[1],b[1],d[1]))
    tone=.83+.13*n[1]+.06*n[2]+.08*max(0,-n[0])+.16*vertical
    self.c.append(color(c,k*tone))
 def skin(self,rings,c,cap=True):
  n=len(rings[0])
  for j,(a,b) in enumerate(zip(rings,rings[1:])):
   for i in range(n):
    f=(i+1)%n
    self.face([a[i],a[f],b[f],b[i]], c if isinstance(c,str) else c[j],1.04 if i%3==1 else 1)
  if cap:
   self.face(rings[0][::-1],c if isinstance(c,str) else c[0])
   self.face(rings[-1],c if isinstance(c,str) else c[-1])
 def loft(self,c,rows,n=8):
  self.skin([[(x+a*sin((i+.5)*tau/n),y,z+b*cos((i+.5)*tau/n)) for i in range(n)] for x,y,z,a,b in rows],c)
 def band(self,c,x,y,z,w,d,h,n=8):
  self.loft(c,[(x,y-h/2,z,w,d),(x,y+h/2,z,w,d)],n)
 def pipe(self,c,rows,n=6):
  axis=norm(sub(rows[-1][:3],rows[0][:3]))
  ux=norm(cross(axis,(0,0,1) if abs(axis[2])<.93 else (1,0,0)))
  uz=cross(ux,axis)
  self.skin([[add(p[:3],mul(add(mul(ux,sin(i*tau/n)),mul(uz,cos(i*tau/n))),p[3])) for i in range(n)] for p in rows],c)
 def rod(self,c,a,b,r,s=None,n=5):
  self.pipe(c,[(*a,r),(*b,r if s is None else s)],n)
 def gem(self,c,p,w,h,d,n=5):
  x,y,z=p
  self.loft(c,[(x,y-h,z,0,0),(x,y,z,w,d),(x,y+h,z,0,0)],n)
 def panel(self,c,xy,z,peak=.01):
  mid=(sum(a for a,b in xy)/len(xy),sum(b for a,b in xy)/len(xy),z+peak)
  if sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(xy,xy[1:]+xy[:1]))<0:xy=xy[::-1]
  for a,b in zip(xy,xy[1:]+xy[:1]):self.face([(*a,z),(*b,z),mid],c)
 def include(self,m,p,angle=0,k=1):
  def rot(v):
   x,y,z=v;return x*cos(angle)-y*sin(angle),y*cos(angle)+x*sin(angle),z
  self.v.extend(add(p,mul(rot(x),k)) for x in m.v);self.n.extend(map(rot,m.n));self.c+=m.c
 def save(self,name):
  buf=bytearray();views=[];acc=[]
  for arr in [self.v,self.n,self.c]:
   views.append(dict(buffer=0,byteOffset=len(buf),byteLength=len(arr)*12,target=34962))
   acc.append(dict(bufferView=len(acc),componentType=5126,count=len(arr),type='VEC3'))
   for v in arr:buf.extend(struct.pack('<3f',*v))
  acc[0].update(min=list(map(min,zip(*self.v))),max=list(map(max,zip(*self.v))))
  doc=dict(asset={'version':'2.0','generator':'Reliquia Field Workshop'},scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name=name)],meshes=[dict(primitives=[dict(attributes=dict(POSITION=0,NORMAL=1,COLOR_0=2),material=0)])],materials=[dict(doubleSided=True,pbrMetallicRoughness=dict(metallicFactor=.12,roughnessFactor=.74))],buffers=[dict(byteLength=len(buf))],bufferViews=views,accessors=acc)
  js=json.dumps(doc,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
  (OUT/(name+'.glb')).write_bytes(struct.pack('<4s4I',b'glTF',2,len(js)+len(buf)+28,len(js),0x4e4f534a)+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
  print(name,len(self.v)//3)
def sword():
 m=Mesh()
 m.pipe([gold,hide,red,hide,gold],[(0,y,0,r) for y,r in [(-.118,.034),(-.09,.025),(-.065,.024),(.045,.023),(.08,.027),(.108,.045)]],8)
 m.gem(gold,(0,-.135,0),.047,.05,.038,6)
 m.gem(jade,(0,-.134,.035),.021,.026,.011,4)
 for y in [-.055,-.022,.011,.044]:m.band(brass,0,y,0,.025,.025,.009,6)
 for h in [-1,1]:
  for side in [-1,1]:
   for y1,w1,y2,w2 in [(.117,.056,.48,.073),(.48,.073,.61,.051),(.61,.051,.744,0)]:
    def p(y,w,r):return (side*w*r,y,h*w*(1-r)*.39)
    for a,b,col in [(0,.21,jade),(.21,.78,gold if side<0 else bronze),(.78,1,ivory)]:
     pts=[p(y1,w1,a),p(y1,w1,b),p(y2,w2,b),p(y2,w2,a)]
     if not w2:pts.pop()
     m.face(pts if h*side>0 else pts[::-1],col)
  m.pipe([brass,gold,light],[(0,.12,0,.036),(h*.09,.102,0,.032),(h*.142,.138,0,.022),(h*.167,.193,0,.002)],5)
  m.rod(gold,(h*.025,.129,0),(h*.097,.199,0),.023,0,4)
 m.gem(gold,(0,.127,0),.075,.082,.048,6)
 m.gem(mint,(0,.127,.046),.029,.043,.016,4)
 return m

def sentinel():
 m=Mesh()
 # Layered greaves, segmented skirt, bronze cuirass.
 for s in [-1,1]:
  x=.14*s
  m.loft([black,hide,iron,iron,gold],[(x,0,.05,.097,.16),(x,.048,.05,.098,.16),(x,.15,0,.076,.082),(x,.31,0,.093,.098),(x,.44,0,.10,.098),(x,.465,0,.102,.10)],6)
  m.rod(bark,(x,.41,0),(s*.095,.91,0),.087,.112,6)
  m.gem(gold,(x,.454,.083),.077,.088,.045,5)
  m.gem(light,(x,.275,.092),.018,.145,.013,4)
 m.loft([red,ink,brass,iron,iron,gold],[(0,.64,0,.286,.196),(0,.83,0,.235,.156),(0,.95,0,.19,.142),(0,1.01,0,.2,.144),(0,1.14,0,.238,.17),(0,1.32,0,.282,.169),(0,1.41,0,.12,.116)])
 for i in range(12):
  a=tau*i/12
  def skirt(t,y,r):return (sin(t)*r,y,cos(t)*r*.72)
  m.face([skirt(a-.215,.69,.295),skirt(a+.215,.69,.295),skirt(a+.2,.95,.222),skirt(a-.2,.95,.222)],hide if i%2 else brass)
 m.band(gold,0,.973,0,.222,.161,.044)
 for s in [-1,1]:
  m.panel(gold,[(0,1.19),(.215*s,1.31),(.074*s,1.165),(0,1.13)],.162,.012)
  m.rod(iron,(s*.253,1.31,0),(s*.36,1.045,.025),.103,.071)
  m.rod(bronze,(s*.36,1.045,.025),(s*.406,.865,.161),.082,.057)
  m.rod(gold,(s*.395,.91,.133),(s*.409,.866,.16),.071,.069)
  m.gem(hide,(s*.41,.849,.175),.073,.101,.075,6)
  m.loft([gold,iron,brass],[(s*.304,1.23,0,.165,.196),(s*.307,1.26,0,.168,.195),(s*.278,1.38,0,.152,.162),(s*.24,1.435,0,.062,.105)],6)
 m.gem(ruby,(0,1.21,.182),.037,.062,.018,4)
 m.band(red,0,1.408,0,.176,.15,.118)
 m.loft([ink,ink,bronze,gold],[(0,1.44,0,.089,.097),(0,1.55,0,.129,.14),(0,1.64,0,.138,.153),(0,1.738,0,.114,.12),(0,1.78,0,.044,.066)])
 for s in [-1,1]:
  m.panel(bronze,[(s*.119,1.65),(s*.116,1.481),(s*.048,1.458),(s*.046,1.54),(s*.093,1.596)],.102,.04)
  m.panel(light,[(0,1.608),(s*.13,1.658),(s*.116,1.68),(0,1.65)],.144,.018)
  m.panel(mint,[(s*.021,1.59),(s*.084,1.615),(s*.043,1.59)],.139)
 m.gem(gold,(0,1.603,.155),.025,.109,.024,4)
 m.pipe(['b02338',red,'681f30'],[(0,1.7,.08,.041),(0,1.824,.017,.089),(0,1.78,-.153,.073),(0,1.529,-.27,.012)],6)
 # Split cloak, supporting chord and shield.
 for s in [-1,1]:
  m.face([(0,1.42,-.145),(.256*s,1.33,-.121),(.34*s,.515,-.31),(.026*s,.452,-.365)],red)
 m.include(sword(),(-.41,.85,.21),2.7,.93)
 for z,r,c in [(.215,.337,brass),(.25,.321,light),(.262,.29,blue),(.28,.23,ink)]:
  m.rod(c,(.39,1,z),(.39,1,z+.024),r,r*.97,12)
 for i in range(8):
  a=i*tau/8
  m.rod(gold,(.39+sin(a)*.05,1+cos(a)*.05,.31),(.39+sin(a)*(.217 if i%2==0 else .152),1+cos(a)*(.217 if i%2==0 else .152),.31),.04,0,4)
 m.rod(gold,(.39,1,.306),(.39,1,.365),.083,.041,8)
 return m

def heroine(elf):
 m=Mesh()
 main,trim,cloth=(pine,moss,hide) if elf else (blue,jade,ivory)
 for s in [-1,1]:
  x=s*.088
  m.loft([black,hide,cloth,trim,gold],[(x,0,.035,.07,.112),(x,.044,.035,.072,.118),(x,.14,0,.049,.062),(x,.34,0,.078,.08),(x,.433,0,.074,.077),(x,.456,0,.077,.08)],6)
  m.rod(ink,(x,.42,0),(.087*s,.86,0),.063,.089,6)
  m.gem(gold,(x,.418,.069),.032,.068,.012,4)
 m.loft([main,trim,brass,main,trim,gold],[(0,.67,0,.234,.162),(0,.84,0,.197,.132),(0,.924,0,.148,.121),(0,.98,0,.147,.121),(0,1.15,.014,.194,.143),(0,1.277,0,.223,.132),(0,1.342,0,.097,.082)],8)
 if not elf:
  m.loft([gold,silk,ivory,blue],[(0,.098,-.06,.406,.318),(0,.13,-.06,.398,.316),(0,.52,-.043,.3,.22),(0,.81,0,.219,.155),(0,.87,0,.2,.134)],10)
  for s in [-1,1]:
   for i in range(4):
    a=.32+i*.7
    def fold(t,y,r,d):return (s*sin(t)*r,y,d+cos(t)*r*.85)
    m.face([fold(a,.89,.207,0),fold(a+.73,.89,.207,0),fold(a+.73,.16,.413,-.051),fold(a,.12,.424,-.05)],main if i%2==0 else trim)
    m.rod(gold,fold(a,.885,.216,0),fold(a,.12,.43,-.049),.006,.013,4)
   m.gem(gold,(s*.145,.24,.282),.028,.092,.01,4)
 else:
  # Quiver over the right shoulder, three fletched shafts.
  m.rod(hide,(.085,.83,-.169),(-.292,1.43,-.191),.078,.108,7)
  m.rod(gold,(-.277,1.404,-.19),(-.297,1.441,-.191),.109,.113,7)
  for i in range(3):
   a=(-.244-i*.035,1.38,-.19); b=(-.337-.075*i,1.673-.055*i,-.2)
   m.rod(brass,a,b,.009,n=4)
   m.rod(red,add(b,(.048,-.079,0)),b,.031,.019,4)
  m.rod(hide,(-.159,1.296,.103),(.131,.93,.107),.032,n=4)
  m.panel(moss,[(-.171,.782),(.171,.787),(.021,.57)],.159)
 for s in [-1,1]:
  elbow=(s*.282,1.062,.032)
  wrist=(s*(.376 if elf and s<0 else .316),.895,.15)
  m.rod(trim,(s*.197,1.255,0),elbow,.067,.047)
  m.rod(cloth,elbow,wrist,.063,.041)
  m.rod(gold,add(wrist,(-s*.01,.033,-.02)),wrist,.052,.052)
  m.rod(hide if elf else ivory,wrist,add(wrist,(0,-.084,.013)),.049,.041,6)
  m.loft([gold,trim],[(s*.225,1.211,0,.104,.133),(s*.219,1.236,0,.109,.133),(s*.187,1.328,0,.05,.071)],6)
  m.panel(gold,[(0,1.172),(.144*s,1.287),(.11*s,1.216),(0,1.142)],.151)
  if not elf:
   m.loft([gold,jade,blue],[(s*.345,.615,-.077,.127,.176),(s*.345,.65,-.075,.126,.174),(s*.301,.962,.023,.098,.114),(s*.211,1.258,0,.068,.095)],6)
 m.band(main,0,1.34,0,.109,.097,.109,7)
 m.gem(mint if elf else ruby,(0,1.189,.167),.034,.056,.023,5)
 m.gem(gold,(0,.94,.124),.071,.067,.03,5)
 # Faceted face, narrow eye and brow inlays.
 m.loft([skin,'f1b68e','f0b68d'],[(0,1.372,.055,.048,.066),(0,1.437,.028,.108,.107),(0,1.565,0,.128,.13),(0,1.643,0,.099,.098)],8)
 m.loft([shade,hair,'ffdb84'],[(0,1.448,-.049,.138,.104),(0,1.562,-.012,.148,.157),(0,1.654,-.014,.12,.123),(0,1.693,-.02,.041,.061)],8)
 for s in [-1,1]:
  m.panel(hair,[(s*.008,1.65),(s*.135,1.598),(s*.108,1.495),(s*.068,1.557)],.127,.022)
  m.panel(hair,[(s*.095,1.566),(s*.141,1.559),(s*.127,1.331),(s*.088,1.424)],.092,.032)
  m.panel(bark,[(s*.016,1.508),(s*.086,1.523),(s*.078,1.509),(s*.034,1.5)],.126)
  m.panel(ink,[(s*.017,1.489),(s*.082,1.499),(s*.07,1.47),(s*.027,1.468)],.131,.004)
  m.panel(ivory,[(s*.023,1.485),(s*.073,1.49),(s*.064,1.472),(s*.029,1.472)],.136,.001)
  m.gem(jade if elf else red,(s*.048,1.48,.138),.015,.014,.005,6)
  m.gem(black,(s*.048,1.48,.144),.007,.011,.003,4)
  m.gem(ivory,(s*.044,1.486,.148),.004,.004,.002,4)
  if elf:
   m.rod(skin,(s*.101,1.465,0),(s*.25,1.561,-.057),.046,.002,5)
   for j in range(3):
    m.rod(gold,(s*(.091+.012*j),1.54+.025*j,.118),(s*(.15+.014*j),1.57+.04*j,.062),.018,0,4)
  else:
   m.panel(gold,[(0,1.537),(s*.125,1.589),(s*.121,1.702),(s*.072,1.622),(0,1.715)],.152,.021)
 m.gem('c97664',(0,1.421,.133),.025,.006,.005,4)
 m.gem(skin,(0,1.457,.13),.013,.026,.015,4)
 if elf:
  for i in range(8):
   m.gem(hair if i%2 else 'd89438',(.085+i*.026,1.46-i*.081,-.129-.021*i),.084-.005*i,.094,.069,5)
  m.gem(red,(.298,.858,-.304),.061,.071,.049)
  for s in [-1,1]:
   m.pipe([gold,hide,brass,gold],[(x,.86+s*y,.195,r) for x,y,r in [(-.376,0,.026),(-.49,.21,.036),(-.52,.412,.027),(-.334,.603,.018),(-.275,.711,.003)]],5)
  m.rod(ivory,(-.285,.164,.19),(-.285,1.563,.19),.004,n=3)
 else:
  m.gem(ruby,(0,1.607,.182),.032,.045,.018,5)
  for i in range(5):
   m.rod(hair if i%2 else 'cc8535',((i-2)*.042,1.568,-.081),((i-2)*.101,.76+abs(i-2)*.101,-.322),.073,.012,5)
  m.include(sword(),(-.321,.852,.18),2.78,1.02)
 return m

def bull():
 m=Mesh()
 for s in [-1,1]:
  for front in [False,True]:
   x=s*(.312 if front else .265);z=(.531 if front else -.574)+s*.067
   m.loft([black,'372528',hide,'854429','995337'],[(x,0,z+.03,.13,.169),(x,.122,z+.026,.126,.154),(x,.196,z,.09,.096),(x,.406,z+(.046 if front else -.047),.105,.119),(x,.692,z,.158,.173),(x*.83,1.046,z,.19,.224)],6)
   m.gem('372f33',(x,.447,z+.135),.108,.142,.071,5)
 # Broad ribcage and narrow flanks along Z.
 m.pipe(['643425','824029','974d32','6c3428'],[(0,.95,-.977,.262),(0,.93,-.647,.439),(0,.916,-.083,.386),(0,1.03,.48,.54),(0,1.079,.827,.344)],9)
 for z,y,w in [(-.41,1.29,.301),(-.071,1.338,.318),(.29,1.466,.436),(.614,1.492,.409)]:
  m.loft(['30262a','574c48'],[(0,y-.149,z,w,.31),(0,y+.047,z,w*.91,.23),(0,y+.162,z-.066,w*.46,.127)],6)
  m.gem('827061',(0,y+.153,z-.036),w*.45,.074,.14,4)
 for s in [-1,1]:
  m.gem('473435',(s*.426,1.026,.53),.184,.401,.352,6)
  m.gem('786056',(s*.522,1.111,.551),.105,.211,.186,5)
  m.rod('bb703c',(s*.6,1.134,.47),(s*.58,1.23,.598),.022,.011,4)
 m.loft([black,'59302a','843c24','49312d'],[(0,.577,1.261,.18,.151),(0,.704,1.273,.276,.185),(0,.95,1.09,.345,.27),(0,1.218,1.006,.398,.243),(0,1.383,.97,.226,.204)],8)
 m.gem('50413d',(0,1.203,1.19),.304,.313,.161,6)
 m.gem('a78a64',(0,1.242,1.342),.058,.122,.033,5)
 m.gem(black,(0,.732,1.397),.256,.121,.079,7)
 for s in [-1,1]:
  m.rod(black,(s*.255,1.142,1.037),(s*.642,1.078,.844),.126,.006,5)
  m.pipe(['543a33','a6764d','d5ab73',ivory,'ffedc1'],[(s*x,y,z,r) for x,y,z,r in [(.27,1.211,1.029,.16),(.465,1.168,1.127,.144),(.718,1.179,1.285,.108),(.894,1.325,1.473,.074),(.92,1.513,1.65,.043),(.817,1.74,1.804,0)]],7)
  m.gem(black,(s*.213,1.042,1.312),.107,.075,.052,5)
  m.gem('ff972b',(s*.216,1.044,1.359),.059,.025,.016,5)
  m.rod('372d2c',(s*.127,1.074,1.34),(s*.361,1.192,1.259),.065,.04,5)
  m.gem('130f16',(s*.106,.732,1.464),.042,.027,.017,5)
  m.rod('ebdcb6',(s*.18,.626,1.38),(s*.246,.788,1.47),.043,.001,5)
 m.pipe([bark,bark,black],[(0,1.104,-.829,.046),(.127,.827,-1.18,.038),(.242,.471,-1.232,.031),(.334,.324,-1.14,.073)],5)
 return m
if __name__=='__main__':
 for name,m in [('sentinel',sentinel()),('sunblade',sword()),('cragbull',bull()),('lastiara',heroine(False)),('archer',heroine(True))]:
  m.save(name)
