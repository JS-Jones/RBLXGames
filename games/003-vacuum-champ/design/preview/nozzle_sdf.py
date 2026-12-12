"""Rough SDF preview of K.O. Nozzle v2 (Roblox frame: +Y up, faces -Z, studs)."""
import numpy as np
from skimage.measure import marching_cubes

def length(v): return np.sqrt((v*v).sum(-1))
def sph(p, c, r): return length(p-np.array(c)) - r
def ell(p, c, r):
    q=(p-np.array(c))/np.array(r); k0=length(q); k1=length(q/np.array(r)); return k0*(k0-1)/np.maximum(k1,1e-6)
def cap(p, a, b, r, r2=None):
    a=np.array(a,float); b=np.array(b,float); pa=p-a; ba=b-a
    h=np.clip((pa@ba)/(ba@ba),0,1)
    rr = r if r2 is None else r+(r2-r)*h
    return length(pa-h[...,None]*ba)-rr
def cylz(p,c,r,h0,h1,ax=2):
    q=p-np.array(c); o=[i for i in range(3) if i!=ax]
    d=np.sqrt(q[...,o[0]]**2+q[...,o[1]]**2)-r
    e=np.maximum(h0-q[...,ax], q[...,ax]-h1)
    return np.minimum(np.maximum(d,e),0)+np.sqrt(np.maximum(d,0)**2+np.maximum(e,0)**2)
def rbox(p,c,b,r):
    q=np.abs(p-np.array(c))-np.array(b)+r
    return length(np.maximum(q,0))+np.minimum(q.max(-1),0)-r
def smin(a,b,k):
    h=np.clip(0.5+0.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
def U(ds,k=0.6):
    d=ds[0]
    for x in ds[1:]: d=smin(d,x,k)
    return d

def body(p):
    S=[]
    for s in (-1,1):
        S += [ell(p,(s*2.6,8.0,-8.9),(2.8,2.0,1.6)),            # pecs
              ell(p,(s*2.7,11.7,-7.4),(3.0,2.1,2.7)),          # traps (massive)
              sph(p,(s*5.8,10.2,-8.0),2.95),                    # deltoid
              cap(p,(s*6.0,9.6,-8.4),(s*6.5,5.6,-10.2),2.55,2.15),# upper arm
              ell(p,(s*6.6,7.7,-9.6),(2.1,2.3,2.1)),           # bicep bulge
              ell(p,(s*6.3,8.0,-7.6),(1.9,2.4,1.7)),           # tricep
              cap(p,(s*6.5,5.6,-10.2),(s*6.3,2.3,-11.6),2.25,1.6),# forearm
              ell(p,(s*6.7,4.8,-10.4),(2.0,1.6,1.9)),          # forearm flexor bulge
              ell(p,(s*4.2,8.8,-3.6),(2.2,2.9,3.2)),           # lats
              ell(p,(s*3.2,8.6,4.3),(2.6,2.6,2.6)),            # glutes
              cap(p,(s*3.6,8.0,4.8),(s*5.0,4.4,6.9),2.75,2.2),  # thigh
              ell(p,(s*4.4,6.6,4.4),(2.0,2.4,2.2)),            # quad bulge
              cap(p,(s*5.0,4.4,6.9),(s*5.2,2.7,8.3),2.0,1.7)] # shin into hub
    S += [ell(p,(0,9.4,-6.0),(4.7,3.4,4.0)),                    # ribcage
          ell(p,(0,12.1,-6.6),(2.6,1.4,2.6)),                   # trap hump
          ell(p,(0,7.3,0.0),(3.6,2.8,3.4)),                     # waist
          ell(p,(0,9.2,0.6),(4.3,2.5,4.2)),                     # back mass
          cap(p,(0,11.0,-7.6),(0,9.6,-10.6),2.75)]              # thick neck
    d=U(S,0.9)
    h=[ell(p,(0,10.1,-12.0),(2.3,2.5,2.5)),                    # shaved cranium
       ell(p,(0,8.7,-13.0),(2.25,2.0,1.9)),                     # face mass
       ell(p,(0,7.7,-12.8),(2.35,1.3,1.9)),                     # broad jaw
       ell(p,(0,10.05,-14.15),(1.95,0.42,0.5)),                 # heavy brow ridge
       ell(p,(-0.7,9.93,-14.35),(0.8,0.36,0.38)), ell(p,(0.7,9.93,-14.35),(0.8,0.36,0.38)),  # scowl knots
       cap(p,(0,9.65,-14.5),(0,9.0,-14.95),0.3),                # nose bridge
       ell(p,(0,8.85,-14.85),(0.85,0.45,0.45)),                 # broad nose
       ell(p,(0,8.1,-14.2),(1.2,0.75,0.6)),                     # muzzle
       ell(p,(0,7.98,-14.6),(0.85,0.25,0.3)),                   # lips
       ell(p,(0,7.15,-14.0),(1.0,0.55,0.6)),                    # chin
       ell(p,(-1.45,9.2,-13.9),(0.7,0.45,0.5)), ell(p,(1.45,9.2,-13.9),(0.7,0.45,0.5)), # cheekbones
       ell(p,(-2.25,9.3,-12.0),(0.25,0.5,0.35)), ell(p,(2.25,9.3,-12.0),(0.25,0.5,0.35))]  # ears
    hd=U(h,0.35)
    eyes=np.minimum(ell(p,(-0.85,9.5,-14.6),(0.48,0.2,0.4)), ell(p,(0.85,9.5,-14.6),(0.48,0.2,0.4)))
    hd=np.maximum(hd,-eyes)
    hd=np.maximum(hd,-cap(p,(-0.7,7.98,-14.88),(0.7,7.98,-14.88),0.07))
    d=smin(d,hd,0.7)
    d=np.maximum(d,-(cylz(p,(0,12.9,-0.4),2.85,-5.0,3.4)))
    d=np.maximum(d,-(cylz(p,(0,11.0,4.7),2.45,-1.7,1.9)))
    return d, hd

def parts(p):
    out={}
    out['skin'],hd=body(p)
    # face mark: projected 2D curls on the character-left (-X) temple, kept to a thin shell of the head surface
    x,y=p[...,0],p[...,1]
    def arc(cx,cy,r,a0,a1,w):
        a=np.arctan2(y-cy,x-cx); rr=np.sqrt((x-cx)**2+(y-cy)**2)
        ok=(a>a0)&(a<a1); return np.where(ok,np.abs(rr-r)-w,9)
    m2=np.minimum.reduce([arc(-1.25,10.15,0.7,-0.2,2.7,0.1),arc(-1.8,10.55,0.42,1.0,4.3,0.09),
                          arc(-1.45,11.15,0.5,-1.4,1.7,0.09),arc(-1.95,9.65,0.38,1.3,3.8,0.08)])
    out['mark']=np.maximum(np.maximum(np.abs(hd)-0.09,m2),p[...,2]+12.8)
    out['eye']=np.minimum(ell(p,(-0.85,9.47,-14.45),(0.34,0.13,0.2)),ell(p,(0.85,9.47,-14.45),(0.34,0.13,0.2)))
    out['tooth']=rbox(p,(-0.3,7.95,-14.82),(0.16,0.14,0.08),0.03)
    gl=[]
    for s in (-1,1):
        gl += [ell(p,(s*6.3,1.65,-12.4),(1.85,1.55,2.3)), ell(p,(s*(6.3-1.6),1.9,-11.8),(0.7,0.7,1.0)),
               cylz(p,(s*6.3,2.7,-11.6),1.65,-0.5,0.5,1)]
    out['glove']=U(gl,0.3)
    can=[cylz(p,(0,12.9,-0.6),2.65,-4.2,3.0)]
    for z in (-3.9,-2.9,-1.9):
        can.append(cylz(p,(0,12.9,z),2.95,-0.3,0.3))
    for a in np.linspace(0,np.pi,6):
        c=(np.cos(a)*2.0, 12.9+np.sin(a)*2.0, -4.6)
        can.append(cap(p,c,(c[0]*0.6,12.9+(c[1]-12.9)*0.6,-6.4),0.75,0.25))
    out['brass']=U(can,0.15)
    out['bin']=cylz(p,(0,11.0,4.7),2.3,-1.6,1.8)
    q=p-np.array([0,7.8,1.6]); el=np.sqrt((q[...,0]/4.05)**2+(q[...,1]/3.05)**2)*3.5-3.5
    belt=np.maximum(np.abs(el)-0.28, np.abs(q[...,2])-0.8)
    belt=np.maximum(belt, 5.2-p[...,1]+0*p[...,0])
    plates=np.minimum(rbox(p,(-4.15,8.0,1.6),(0.18,1.0,1.1),0.15),rbox(p,(4.15,8.0,1.6),(0.18,1.0,1.1),0.15))
    out['gold']=np.minimum(belt,plates)
    tr=np.maximum(ell(p,(0,7.9,3.6),(4.25,3.0,3.1)), -(p[...,2]-2.3))
    out['trunks']=tr
    out['chrome']=cap(p,(0,6.0,-8.8),(0,1.3,-14.0),0.5)
    fh=rbox(p,(0,0.8,-14.6),(4.3,0.75,1.4),0.5)
    hd=[cylz(p,(0,16.0,-0.6),0.6,-2.0,2.0),cap(p,(0,15.2,-3.4),(0,16.0,-2.6),0.55),cap(p,(0,14.8,2.0),(0,16.0,1.4),0.55),
        cap(p,(0,15.2,-3.4),(0,14.6,-3.4),0.7),cap(p,(0,14.8,2.0),(0,14.6,2.0),0.7)]
    out['dark']=np.minimum(fh,U(hd,0.3))
    out['wheel']=np.minimum(*[cylz(p,(s*5.8,2.7,8.4),2.7,-1.2,1.2,0) for s in (-1,1)])
    out['hub']=np.minimum(*[cylz(p,(s*5.8,2.7,8.4),1.55,-1.4,1.4,0) for s in (-1,1)])
    out['led']=rbox(p,(0,0.55,-16.05),(3.5,0.18,0.12),0.08)
    pl=[rbox(p,(-11,3.9,-14),(1,1,0.5),0.05),rbox(p,(-11,5.6,-14),(0.65,0.65,0.65),0.05),
        rbox(p,(-11.5,1.0,-14),(0.5,1,0.5),0.05),rbox(p,(-10.5,1.0,-14),(0.5,1,0.5),0.05),
        rbox(p,(-12.5,3.9,-14),(0.5,1,0.5),0.05),rbox(p,(-9.5,3.9,-14),(0.5,1,0.5),0.05)]
    out['pl']=np.minimum.reduce(pl)
    return out

COL={'skin':(0.55,0.33,0.21),'glove':(0.86,0.14,0.16),'brass':(0.84,0.63,0.27),'bin':(0.80,0.90,0.92),
     'gold':(1.0,0.77,0.22),'trunks':(0.10,0.09,0.09),'chrome':(0.80,0.82,0.86),'dark':(0.20,0.19,0.20),
     'wheel':(0.17,0.16,0.17),'hub':(0.84,0.63,0.27),'led':(1.0,0.97,0.88),'pl':(0.25,0.55,0.95),'mark':(0.12,0.08,0.07),'eye':(0.08,0.06,0.05),'tooth':(1.0,0.8,0.2)}

def build(res=0.14, rear=0.0):
    xs=np.arange(-13.5,10,res); ys=np.arange(-0.2,30 if rear else 18.5,res); zs=np.arange(-18.5,14.5,res)
    meshes={}
    # evaluate on chunks (per x-slab) to save memory
    fields={k:np.zeros((len(xs),len(ys),len(zs)),np.float32) for k in COL}
    Y,Z=np.meshgrid(ys,zs,indexing='ij')
    for i,x in enumerate(xs):
        p=np.stack([np.full_like(Y,x),Y,Z],-1)
        if rear:
            a=-np.radians(rear); q=p-np.array([0,2.7,8.4])
            y2=q[...,1]*np.cos(a)-q[...,2]*np.sin(a); z2=q[...,1]*np.sin(a)+q[...,2]*np.cos(a)
            pr=np.stack([q[...,0],y2,z2],-1)+np.array([0,2.7,8.4])
            o=parts(pr); o2=parts(p); o['wheel']=o2['wheel']; o['hub']=o2['hub']; o['pl']=o2['pl']
        else:
            o=parts(p)
        for k in COL: fields[k][i]=o[k]
    for k,f in fields.items():
        if f.min()>0: continue
        v,t,_,_=marching_cubes(f,0,spacing=(res,res,res))
        v+= [xs[0],ys[0],zs[0]]
        meshes[k]=(v,t[:, ::-1])
    return meshes

if __name__=='__main__':
    import pickle,sys
    m=build(float(sys.argv[1]), float(sys.argv[2]))
    for k,(v,t) in m.items(): print(k,len(t))
    print('total',sum(len(t) for v,t in m.values()))
    pickle.dump(m,open(sys.argv[3],'wb'))
