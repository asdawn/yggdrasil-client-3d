"""Layered, tapered hair with a moving cross section. Coordinates relative to the chin."""
from mesh import V, X, Y, Z, curve, rgb, unit, lerp, tau, sin, cos, np, PchipInterpolator


class Hair:
    def __init__(self, mesh, female, shadow, base, highlight):
        self.m=mesh
        self.female=female
        self.low,self.base,self.hi=map(rgb,(shadow,base,highlight))
        self.rng=np.random.default_rng(162 if female else 597)
        self.profile=PchipInterpolator([0,.14,.34,.61,.83,.96,1],[.24,.76,1,.84,.41,.085,.003])
        self.fine=PchipInterpolator([0,.2,.54,.83,1],[.06,.68,1,.47,.01])

    def __call__(self,pts,w,normal=Z,thick=.53,light=.2,step=19,side=None):
        # Keep short locks slim at the roots and fan them out towards the tips.
        fine=w<.5
        n=8 if fine else (20 if step>28 else 16)
        count=step if fine else step+4
        path=curve(pts,count)
        t=np.linspace(0,1,count)[:,None]
        tangent=unit(np.gradient(path,axis=0))
        u=unit(np.cross(tangent,normal)) if side is None else side.copy()
        for i in range(1,len(u)):
            if u[i]@u[i-1]<0:
                u[i]*=-1
        v=unit(np.cross(u,tangent))
        p=self.rng.uniform(0,tau)
        twist=.24*sin(5*t+p)+.11*t
        u,v=u*cos(twist)+v*sin(twist),v*cos(twist)-u*sin(twist)
        width=w*(self.fine(t) if fine else self.profile(t))
        axis=path+u*w*(.11*sin(6*t+p)*t+.38*sin(p)*t**3)
        angle=tau*np.arange(n)[None,:]/n
        x,z=sin(angle),cos(angle)
        # Fluted surfaces, alternating warm reflected light and cool grooves.
        flute=cos(6*angle+p+.85*t)
        rim=1+.062*flute
        vertices=axis[:,None,:]+(u*width)[:,None,:]*(rim*x)[:,:,None]+(v*width*thick)[:,None,:]*(rim*z)[:,:,None]
        silk=np.exp(-((t-(.36+.09*sin(p)+.08*x))/.091)**2)
        shade=np.clip(.69+.23*sin(3.04*t)+.113*flute+.102*z+.038*sin(7*angle+p),0,1)
        paint=lerp(self.low,self.base,shade[:,:,None])
        gleam=np.clip(light*(.29+silk)+.113*flute+.032*z,0,.56)
        self.m.grid(vertices,lerp(paint,self.hi,gleam[:,:,None]),'hair',True,True)
        if fine:
            return
        # A fine raised ridge catches light. Its end breaks away from the main lock.
        for sign in ([1,-1] if step>=30 else [1]):
            offset=sign*(.36+.22*sin(p+3*t))
            h=np.sqrt(1-offset**2)
            streak=axis+u*width*offset+v*width*thick*h*1.02
            streak+=(u*sign+v*.51)*w*np.clip(t*3-2,0,1)**2*(.31+.16*sin(p))
            color=lerp(self.base,self.hi,.26+.21*sin(p+sign)**2) if sign>0 else lerp(self.low,self.base,.5)
            self.m.pipe(streak,(w*.047*self.fine(t)).ravel(),color,'hair',5,side=u,depth=.51)

    def fringe(self,s,j):
        if self.female:
            paths=[
                [[-.62,22,6.3],[.12,18,10.18],[1.01,14.6,10.98],[2.48,13.3,10.43],[4.5,12.15,8.93]],
                [[.18,22,6.01],[1.25,18.34,10.38],[2.34,15.81,10.51],[4.89,13.77,9.44],[6.25,12.93,8.03]],
                [[1.1,22,5],[3.1,18,9.59],[4.48,15.5,9.37],[6.5,14.22,8.01],[8.03,11.76,5.87]],
                [[2,21.7,5.1],[5,18,8.08],[6.52,15.1,7.63],[7.91,13.9,6.36],[9.07,9.95,3.97]]]
            w=[1.08,1.51,1.57,1.64][j]
        else:
            paths=[
                [[-1,24,1],[.3,21.6,8.32],[1.32,17.41,10.72],[1.15,13.84,11.13],[-.28,10.6,10.39]],
                [[-.36,24,1],[2.19,21,8.71],[3.16,17,10.41],[2.49,14.23,10.91],[.68,11.82,10.62]],
                [[.5,24,1],[4.16,21.8,7.64],[5.61,17,9.31],[5.1,13.9,9.78],[3.36,11.75,9.7]],
                [[2.1,23.8,1],[6.02,21.4,6.61],[7.28,16.5,7.91],[6.83,13.37,8.33],[5.75,9.96,7.91]]]
            w=[1.29,1.56,1.72,1.62][j]
        pts=np.array(paths[j],float)
        pts[:,0]+=s*np.linspace(.84,.56,5)
        pts[-2:,1]+=s*(.36 if self.female else .87)
        self(pts,w,Z,.46,.26,23)
        if j%2==0:
            self(pts+V(-.66,-.23,.55),.193,Z,.58,.29,22)

    def temple(self,s):
        if self.female:
            for j in range(3):
                self([[4.11,17.9,8.44],[7.02,14.32-j*.48,7.6],
                      [9.08,13.1-j*.62,3.51],[10.45,12.1-j*.66,-2.26],
                      [9.94,12.48-j*.51,-7],[7.7,12.92-j*.6,-10.1]],
                     .81-.13*j,X,.67,.36,28)
            for j in range(3):
                self([[7.46,14,6],[8.56,9,6.12],[7.14+j*.62,3,7.7],
                      [7.6+j,-2,8.5],[9.27+j,-7+j,10.03],[8.48+j,-10.81+j+s,11.6]],
                     .23+.03*j,Z,.56,.37,26)
        else:
            for j in range(7):
                y=18.03-j*1.04
                drift=sin(2.81*j+s)
                self([[3.78,21.7,6.04],[7.85,y+3.74,5.23],
                      [9.29+.36*drift,y+1.07,3.54],[10.19,y-.47,.73-1.81*drift],
                      [10.27+.43*drift,y+.18,-3.05-.71*j],
                      [9.82+1.33*drift,y+1.33+1.64*drift,-4.84-.66*j]],
                     .81+.36*cos(1.21*j),X,.56,.19,26)
            for j in range(5):
                self([[2.3,23.41,4.2],[6.25,21.3,7.47-j*.33],[8.15,16.78,7.35-j*.61],
                      [9.52,14.15+j*.55,5.1-j],[10.63,14.2+j*.74,2.38-1.39*j],
                      [11.4,13.5+j*1.39,.91-j*1.37]],.19+.018*j,X,.62,.22,23)
            for j in range(3):
                self([[7.61,16,5.3],[8.93,12,4.78],[8.03,8.41,4.36],[8.71+j*.4,5.86-j*.8,2.84-j*.6]],
                     .37+j*.17,X,.63,.27,19)

    def crown(self):
        for s in (-1,1):
            self([[0,24.41,4],[s*1.17,25.85,3.5],[s*3.58,26.15,3],[s*5.41,25.62,2],[s*6.47,24.45,1.78]],
                 .38,Z,.61,.23,20)
            for j in range(3):
                self([[s*.19,23.9,4],[s*(1.7+j),21.44,8.18],[s*(2.39+1.47*j),18.28,10.84-.57*j],
                      [s*(1.94+1.98*j),14.46+.5*j,10.98-.66*j],[s*(.21+2.22*j),11.41+sin(j+s),10.89-.51*j]],
                     .157+j*.024,Z,.51,.29,24)
        for j in range(7):
            s=(-1)**j
            self([[-1.2*s,23.4,0],[2.4*s,25.19,-.86*j],
                  [5.27*s,25.74-.17*j,-1.16*j],[8.21*s,23.47-.64*j,-.91*j],
                  [(10.12+.26*j)*s,22.64-.85*j,-.73*j],[11.48*s,23.4-.85*j,-.54*j]],
                 .34+j*.057,Z,.61,.24,23)

    def ringlets(self):
        # Different wavelengths, tips and bends on each side of the mantle.
        for s in [-1,1]:
            out=unit(V(s,.29,-.62))
            for j in range(9):
                a=j/8
                k=self.rng.uniform(-1.8,1.8)
                end=-32-a*10+k
                pts=np.array([[7.4*s,14.9,-4],[10*s,6,-8.4],
                        [(10.86+3*a)*s,-1,-13-4*a],
                        [(12.3+4*a+k)*s,-7-a*3,-18-3*a],
                        [(17.76+2*a)*s,-16+k,-22-4*a],
                        [(16.91+4*a+k)*s,-24+2*k,-26-7*a],
                        [(19+4*a)*s,end+3.7,-31-7*a],
                        [(17.2+4*a+k)*s,end,-32-7*a+k],
                        [(16.04+2*a)*s,end-1.3+k,-36-7*a]],float)
                self(pts,1.31 if j%3==0 else .46+.38*a,out,.53,.23+.1*a,46)
                if j%2==1:
                    self(pts+V(1.58*s,1.39,-.61),.164,out,.74,.38,43)
            for j in range(5):
                # Uneven flyaway curls lifted off the main locks.
                a=j/4
                lift=sin(2.32*j+s)
                self([[9*s,12,-3],[11*s,5,-9],[(13+2*a)*s,-1,-15-4*a],
                      [(14+4*a)*s,-5+lift,-23-4*a],[(15+2*a)*s,-10,-24-4*a],
                      [(18+2*a)*s,-13-2*a,-21-6*a],[(21+3*a)*s,-16-4*a,-25-8*a],
                      [(23+2*a)*s,-19-4*a,-33-8*a],[(22+2*a)*s,-22-5*a,-39-6*a],
                      [(20+3*a)*s,-28-6*a,-39+lift-5*a],[(19+5*a)*s,-32-6*a,-36-5*a],
                      [(21+3*a)*s,-35-5*a,-38-5*a+lift]],
                     .21+.61*a**2,out,.62,.32,57)
