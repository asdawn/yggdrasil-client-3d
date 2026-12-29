"""Landmarks use the same +Z forward, Y up, centimetre frame as aqua.py."""
import numpy as np

SCALE = 1.65 / 169.6


def unit(v):
    return v / np.linalg.norm(v)


def rig():
    joints = {}
    def joint(name, parent, pos, end):
        joints[name] = (parent,np.array(pos)*SCALE,np.array(end)*SCALE)

    joint('Root',None,[0,0,0],[0,10,0])
    joint('Hips','Root',[0,88,0],[0,100,0])
    joint('Spine','Hips',[0,100,0],[0,115,0])
    joint('Chest','Spine',[0,115,0],[0,137,-1])
    joint('Neck','Chest',[0,137,-1],[0,146,-1])
    joint('Head','Neck',[0,146,-1],[0,165,-1])
    joint('Hair','Head',[0,157,-8],[0,129,-15])
    joint('Ends','Hair',[0,129,-15],[0,81,-24])
    joint('Skirt','Hips',[0,99,-1],[0,77,-1])
    for s,tag in ((-1,'_R'),(1,'_L')):
        sh = np.array([14.68*s,132.86,-1.23])
        e = np.array([-26.44,107,5] if s<0 else [18.72,104.6,-3.35])
        wrist = np.array([-39,93,22.37] if s<0 else [28.78,82.62,7.98])
        upper = np.linalg.norm(e-[16.5*s,134.26,-1.23])
        lower = np.linalg.norm(e-wrist)
        axis,length = unit(wrist-sh),np.linalg.norm(wrist-sh)
        along = (length**2+upper**2-lower**2)/(2*length)
        elbow = sh + along*axis + unit((e-sh)-axis*((e-sh)@axis))*np.sqrt(upper**2-along**2)
        joint('Arm'+tag,'Chest',sh,elbow)
        joint('Elbow'+tag,'Arm'+tag,elbow,wrist)
        joint('Hand'+tag,'Elbow'+tag,wrist,wrist+11*unit(wrist-elbow))
        knee = [s*(6.39*.63+3.3),48,2.25-s*1.7]
        ankle = [s*6.39,7.1,-s*3.2]
        joint('Thigh'+tag,'Hips',[7.7*.939*s,88,-.95],knee)
        joint('Knee'+tag,'Thigh'+tag,knee,ankle)
        joint('Foot'+tag,'Knee'+tag,ankle,[ankle[0],3,ankle[2]+12])
    return joints


def smooth(t):
    t = np.clip(t,0,1)
    return t*t*(3-2*t)


def weights(name, points, joints):
    y = points[:,1]
    side = '_R' if name.endswith('_0') else '_L'
    part = name.split('_')[0]
    def blend(a,b,t):
        return {a:1-t,b:t}
    def fixed(b):
        return {b:np.ones_like(y)}
    if part in ('Shoulder','Sleeve'):
        _,shoulder,elbow = joints['Arm'+side]
        _,_,wrist = joints['Elbow'+side]
        axis = unit(unit(elbow-shoulder)+unit(wrist-elbow))
        bend = smooth(.5+(points-elbow)@axis/.115)
        follow = smooth(.36 + (points-shoulder)@unit(elbow-shoulder)/.12)
        return {'Chest':1-follow,'Arm'+side:follow*(1-bend),'Elbow'+side:follow*bend}
    if part=='Hand' or name=='Wand':
        return fixed('Hand'+side)
    if part in ('Leg','Knee','Boot'):
        thigh = smooth(.5+(y-48*SCALE)/.138)
        foot = 1-smooth((y-.049)/.094)
        return {'Thigh'+side:thigh,'Knee'+side:1-thigh-foot,'Foot'+side:foot}
    if name in ('Torso','Doublet'):
        chest = smooth((y-1.03)/.16)
        hip = 1-smooth((y-.94)/.12)
        return {'Hips':hip,'Spine':1-hip-chest,'Chest':chest}
    if name in ('Green_bow','Sailor_collar'):
        return fixed('Chest')
    if name in ('Violet_lining','Royal_skirt'):
        return blend('Hips','Skirt',smooth((.985-y)/.20)*.52)
    if name=='Tresses':
        head = smooth((y-1.37)/.18)
        end = 1-smooth((y-1.09)/.29)
        return {'Head':head,'Hair':1-head-end,'Ends':end}
    if name=='Neck':
        return blend('Chest','Neck',smooth((y-1.32)/.08))
    if name not in ('Eyes','Fringe','Face','Hairline','Blue_loop','Ears','Lips'):
        raise ValueError(name)
    return fixed('Head')
