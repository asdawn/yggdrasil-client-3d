"""The glacier patrol and the copper gatekeeper. Metres, +Z faces the player."""
from math import sin, cos
from rig_mesh import Rig, add


class Sentry(Rig):
    def __init__(self, ice):
        super().__init__()
        self.ice = ice
        self.key = 'ice_sentry' if ice else 'copper_sentry'
        self.steel = 'metal:477393' if ice else 'metal:ab7663'
        self.facet = 'metal:9fbdd2' if ice else 'metal:d59572'
        self.edge = 'metal:deeff7' if ice else 'metal:ffc689'
        self.seam = '213249' if ice else '4b2628'
        self.hue = '63baec' if ice else '428579'
        self.cloth = '2f567c' if ice else '273739'
        self.width = .336 if ice else .374

    def make(self):
        self.joint('Root',None,(0,0,0))
        self.joint('Hips','Root',(0,.973,0))
        self.joint('Spine','Hips',(0,1.15,0))
        self.joint('Chest','Spine',(0,1.415,0))
        self.joint('Neck','Chest',(0,1.786,.02))
        self.joint('Head','Neck',(0,1.853,.036))
        self.torso()
        self.helm()
        for s,side in [(-1,'_R'),(1,'_L')]:
            self.leg(s,side)
            self.arm(s,side)
        self.save(self.key)

    def torso(self):
        w = self.width
        self.band('Hips',self.cloth,[(0,.758,0,w+.048,.228),(0,.932,0,w-.02,.236),
                                    (0,1.169,0,.219,.147)],12)
        # A sprung culet and wide laminated waist overlap the cuirass through turns.
        self.band('Hips',self.steel,[(0,.895,0,w+.036,.253),(0,.939,0,w+.031,.269),
                                    (0,1.136,0,w-.061,.201)],12)
        self.band('Spine',self.seam,[(0,.989,0,w-.006,.244),(0,1.12,0,w-.035,.22),
                                     (0,1.45,0,w-.028,.218)],12)
        self.band('Hips',self.edge,[(0,.97,0,w+.038,.275),(0,1.011,0,w+.026,.268)],12)
        self.band('Hips',self.facet,[(0,1.098,0,w-.002,.244),(0,1.147,0,w-.02,.232)],12)
        self.band('Hips',self.hue,[(0,.963,.243,.024,.025),(0,1.058,.246,.122,.052),
                                   (0,1.16,.22,.038,.035)],6)
        self.band('Chest',self.steel,[(0,1.135,0,w-.094,.18),(0,1.313,0,w-.036,.24),
                                      (0,1.515,0,w+.05,.285),(0,1.67,0,w+.01,.244),
                                      (0,1.79,0,.181,.149)],12)
        self.band('Chest',self.facet,[(0,1.596,0,w+.038,.272),(0,1.718,0,w,.255),
                                      (0,1.80,0,.21,.186)],12)
        self.band('Neck',self.seam,[(0,1.705,0,.227,.20),(0,1.91,.034,.245,.229)],10)
        self.band('Neck',self.edge,[(0,1.804,.024,.256,.236),(0,1.846,.026,.26,.242)])
        for s in [-1,1]:
            self.sweep('Chest',self.facet,[(0,1.329,.238,.026,.025),(.139*s,1.49,.267,.038,.03),
                       (.271*s,1.674,.178,.033,.036)],6)
            self.limb('Chest',self.seam,(0,1.486,.272),(.226*s,1.751,.194),.039,.055,6)
        self.band('Chest',self.hue,[(0,1.448,.265,.009,.012),(0,1.653,.274,.098,.047),
                                    (0,1.763,.209,.022,.01)],6)

    def helm(self):
        def plate(col,rows,n=10):
            self.band('Head',col,[(0,y,z,a,b) for y,z,a,b in rows],n)
        plate('131c26',[(1.814,.06,.144,.155),(2.076,.037,.19,.203)])
        plate(self.cloth if self.ice else self.steel,
              [(1.765,.166,.043,.066),(1.871,.089,.163,.194),(1.98,.067,.195,.201)])
        plate(self.steel,[(2.024,.043,.212,.234),(2.133,.017,.19,.185),
                          (2.203 if self.ice else 2.18,0,.085,.082)],12)
        plate(self.facet,[(2.022,.041,.227,.246),(2.073,.032,.224,.241)],12)
        self.limb('Head',self.edge,(0,1.849,.274),(0,2.119,.234),.026,.037,5)
        for s in [-1,1]:
            self.limb('Head','abf6ff' if self.ice else 'ffb352',
                      (.025*s,1.993,.239),(.156*s,2.008,.185),.023,.018,5)
            self.band('Head',self.facet,[(.129*s,1.816,.084,.027,.052),
                      (.179*s,1.976,.026,.052,.132),(.176*s,2.09,-.035,.041,.096)],6)
            if self.ice:
                self.band('Head',self.edge,[(.048*s,2.034,.238,.018,.02),
                          (.109*s,2.132,.14,.052,.071),(.157*s,2.26,-.033,.005,.008)],5)
        if not self.ice:
            # A single hammer-forged crest, green in the recesses.
            plate(self.hue,[(2.026,.014,.054,.289),(2.189,-.008,.066,.211),
                            (2.25,-.051,.038,.149)],8)

    def leg(self,s,side):
        t,k,f = [b+side for b in ['Thigh','Knee','Foot']]
        x = .142*s if self.ice else .163*s
        hip,cap,heel = ((x,.956,.008),(x+.043*s,.544,.069),(x+.076*s,.156,0))
        self.joint(t,'Hips',hip)
        self.joint(k,t,cap)
        self.joint(f,k,heel)
        self.limb(t,self.seam,hip,cap,.156,.114,7)
        # Split tassets, each riding its own leg to clear running knees.
        x += .036*s
        self.band(t,self.steel,[(x,.663,.04,.173,.20),(x,.741,.041,.193,.221),
                                (x,.932,0,.156,.191)],8)
        self.band(t,self.facet,[(x,.674,.04,.18,.203),(x,.717,.041,.201,.221)],8)
        self.limb(k,self.cloth,cap,heel,.145,.113,8)
        self.oval(k,self.facet,(x,.539,.178),(.132,.138,.094),6,3)
        x += .04*s
        self.band(k,self.steel,[(x,.131,.038,.125,.128),(x,.387,.078,.147,.171),
                                (x,.474,.066,.161,.169)],8)
        self.band(f,self.seam,[(x,0,.088,.15,.237),(x,.086,.079,.142,.232),
                                (x,.222,-.014,.119,.144)],8)
        self.band(f,self.steel,[(x,.039,.186,.157,.157),(x,.102,.16,.151,.179),
                                 (x,.174,.084,.113,.143)],8)

    def arm(self,s,side):
        arm,elbow,hand = [b+side for b in ['Arm','Elbow','Hand']]
        x = (self.width+.034)*s
        sh = (x,1.624,.013)
        mid = (x+.116*s,1.273,.069)
        end = (x+.136*s,1.091,.357)
        self.joint(arm,'Chest',sh)
        self.joint(elbow,arm,mid)
        self.joint(hand,elbow,end)
        self.limb(arm,self.cloth,sh,mid,.15,.132,7)
        self.limb(elbow,self.steel,mid,end,.145,.096,8)
        self.limb(elbow,self.facet,mid,add(mid,(.004*s,-.039,.063)),.161,.162,8)
        self.oval(hand,self.seam,end,(.108,.135,.124),7,4)
        self.oval(hand,self.facet,add(end,(.066*s,.017,.013)),(.064,.104,.101),6,3)
        # Anchor the pauldrons at the collar. Changing arm reach under a cap
        # should not swing its rigid ice shards into the face or through a leg.
        top = 'Mantle'+side
        self.joint(top,'Chest',sh)
        self.band(top,self.steel,[(x+.066*s,1.496,.02,.207,.235),
                  (x+.085*s,1.591,.02,.251,.276),(x+.05*s,1.733,.006,.235,.256),
                  (x+.032*s,1.856,-.027,.13,.134)],9)
        self.band(top,self.facet,[(x+.078*s,1.55,.02,.245,.272),
                  (x+.088*s,1.6,.02,.267,.3)],9)
        if self.ice:
            for i,(out,y,z) in enumerate([(.136,2.26,-.082),(.364,2.084,.006),(.271,1.974,.228)]):
                self.band(top,('a1e6fa',self.hue,'c9f6ff')[i],[
                    (x+.092*s,1.674,z*.5,.085,.093),(x+(.06+.067*i)*s,1.805,z*.74,.113,.112),
                    (x+out*.91*s,y-.127,z,.064,.077),(x+out*s,y,z,.006,.007)],5)
            if s<0:
                self.pike(end)
        else:
            self.band(top,self.facet,[(x+.054*s,1.704,.009,.262,.274),
                      (x+.031*s,1.819,-.016,.211,.219),(x,1.9,-.051,.101,.12)],10)
            for dx,dz in [(.251,.048),(.143,.218),(-.037,.256),(.179,-.195)]:
                self.oval(top,self.edge,(x+(.064+dx)*s,1.729,dz),.041,5,2)
            if s>0:
                self.shield(end)

    def pike(self,end):
        self.joint('IcePike','Hand_R',end)
        x,y,z = end

        def horn(col,rows,n=6):
            self.band('IcePike',col,[(x,y+h,z,a,b) for h,a,b in rows],n)
        horn(self.cloth,[(-.952,.026,.027),(.439,.034,.034)],8)
        horn(self.facet,[(-1.016,.014,.015),(-.879,.065,.064),(-.751,.028,.028)])
        for h in [-.196,.178,.259,.314]:
            horn(self.edge,[(h,.044,.043),(h+.041,.047,.047)])
        horn(self.facet,[(.335,.072,.065),(.402,.161,.076),(.475,.072,.047)])
        horn('a1e6fa',[(.356,.048,.032),(.529,.134,.071),(.789,.019,.015),(.856,.004,.004)])
        horn(self.steel,[(.37,.027,.066),(.535,.045,.092),(.745,.009,.029)])
        for s in [-1,1]:
            self.band('IcePike',self.hue,[(x+.068*s,y+.357,z,.045,.049),
                      (x+.144*s,y+.45,z,.052,.052),(x+.179*s,y+.586,z,.006,.008)],5)

    def shield(self,end):
        self.joint('WallShield','Hand_L',end)
        x,y,z = end

        def panel(col,w,h,d):
            def square(i,a,p):
                # Flat continuous face with folded sides and clipped corners.
                scale = .81 if i in (0,3) else 1
                return (x+w*scale*max(-1,min(1,1.33*cos(a))),p[1],z+d-.084*max(-1,min(1,2.33*sin(a))))
            self.sweep('WallShield',col,[(x,y+h*u,z+d,w,.084) for u in [-1,-.83,.81,1]],
                       8,(0,1,0),deform=square)
        panel(self.facet,.371,.52,.193)
        panel(self.cloth,.324,.459,.21)
        self.band('WallShield',self.steel,[(x,y-.518,z+.252,.051,.05),
                  (x,y-.253,z+.26,.132,.109),(x,y+.198,z+.26,.133,.119),
                  (x,y+.523,z+.249,.037,.052)],6)
        for s in [-1,1]:
            for u in [-1,1]:
                self.oval('WallShield',self.edge,(x+.254*s,y+.369*u,z+.311),.045,5,2)
                self.limb('WallShield',self.facet,(x,y,z+.342),(x+.269*s,y+.246*u,z+.291),
                          .027,.016,5)
        self.band('WallShield',self.hue,[(x,y-.159,z+.367,.011,.014),
                  (x,y,z+.373,.106,.052),(x,y+.157,z+.378,.016,.011)],6)


if __name__=='__main__':
    Sentry(True).make()
    Sentry(False).make()
