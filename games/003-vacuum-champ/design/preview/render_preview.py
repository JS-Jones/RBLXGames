import numpy as np, pickle, sys
from PIL import Image, ImageDraw, ImageFont
from sdf import COL

def look(eye,tgt):
    eye=np.array(eye,float); f=np.array(tgt,float)-eye; f/=np.linalg.norm(f)
    r=np.cross(f,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,f); return eye,r,u,f

def vnormals(v,t):
    n=np.zeros_like(v); fn=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])
    for i in range(3): np.add.at(n,t[:,i],fn)
    return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)

def render(meshes, eye, tgt, W=1200, H=900, fov=38, extra=()):
    e,r,u,f=look(eye,tgt); fl=0.5*H/np.tan(np.radians(fov)/2)
    img=np.zeros((H,W,3)); zb=np.full(H*W,np.inf)
    yy=np.linspace(0,1,H)[:,None,None]
    img[:]=(1-yy)*np.array([0.98,0.72,0.45])+yy*np.array([0.35,0.22,0.18])
    key=np.array([-0.6,0.55,0.6]); key/=np.linalg.norm(key)
    fill=np.array([0.7,0.4,-0.6]); fill/=np.linalg.norm(fill)
    allm=list(meshes.items())+list(extra)
    for k,(v,t) in allm:
        n=vnormals(v,t); c=np.array(COL.get(k,(0.3,0.5,1.0)))
        d=v-e; zc=d@f; xc=d@r; yc=d@u
        sx=W/2+fl*xc/zc; sy=H/2-fl*yc/zc
        diff=np.clip(n@key,0,1)[:,None]*np.array([1.0,0.85,0.65])*1.05+np.clip(n@fill,0,1)[:,None]*np.array([0.45,0.55,0.75])*0.45
        vd=-(d/np.linalg.norm(d,axis=1,keepdims=True))
        rim=np.clip(1-np.abs((n*vd).sum(1)),0,1)**3
        h=key+vd; h/=np.linalg.norm(h,axis=1,keepdims=True)
        spec_k={'skin':0.35,'brass':0.9,'chrome':1.2,'gold':1.0,'hub':0.9,'glove':0.5,'bin':0.8}.get(k,0.25)
        spec=spec_k*np.clip((n*h).sum(1),0,1)**(30 if k!='skin' else 14)
        amb=0.28*np.array([0.95,0.8,0.75])
        shade=c*(amb+diff)+spec[:,None]*np.array([1,0.9,0.75])+rim[:,None]*np.array([1,0.6,0.3])*0.35
        if k=='led': shade=np.ones_like(shade)*np.array([1.4,1.35,1.2])
        if k=='bin': shade=shade*0.6+0.25
        shade=np.clip(shade,0,1)
        P=np.stack([sx,sy,zc],1)[t]; S=shade[t]
        mn=np.floor(P[:,:,:2].min(1)).astype(int); mx=np.ceil(P[:,:,:2].max(1)).astype(int)
        K=int(np.clip((mx-mn).max(),1,24))
        ok=(zc[t].min(1)>0.1)&((mx-mn).max(1)<=K)
        P=P[ok]; S=S[ok]; mn=mn[ok]
        for ox in range(K+1):
            for oy in range(K+1):
                px=mn[:,0]+ox+0.5; py=mn[:,1]+oy+0.5
                a,b,cc=P[:,0],P[:,1],P[:,2]
                den=(b[:,1]-cc[:,1])*(a[:,0]-cc[:,0])+(cc[:,0]-b[:,0])*(a[:,1]-cc[:,1])
                den=np.where(np.abs(den)<1e-12,1e-12,den)
                w0=((b[:,1]-cc[:,1])*(px-cc[:,0])+(cc[:,0]-b[:,0])*(py-cc[:,1]))/den
                w1=((cc[:,1]-a[:,1])*(px-cc[:,0])+(a[:,0]-cc[:,0])*(py-cc[:,1]))/den
                w2=1-w0-w1
                inside=(w0>=-1e-4)&(w1>=-1e-4)&(w2>=-1e-4)&(px>=0)&(px<W)&(py>=0)&(py<H)
                if not inside.any(): continue
                z=w0*a[:,2]+w1*b[:,2]+w2*cc[:,2]
                idx=(py.astype(int)*W+px.astype(int))
                col=w0[:,None]*S[:,0]+w1[:,None]*S[:,1]+w2[:,None]*S[:,2]
                idx,z,col=idx[inside],z[inside],col[inside]
                o=np.lexsort((z,idx)); idx,z,col=idx[o],z[o],col[o]
                first=np.r_[True,idx[1:]!=idx[:-1]]
                idx,z,col=idx[first],z[first],col[first]
                better=z<zb[idx]; zb[idx[better]]=z[better]
                img.reshape(-1,3)[idx[better]]=col[better]
    return (np.clip(img,0,1)**(1/1.1)*255).astype(np.uint8)

def player(x,z):
    # 5-stud blocky avatar stand-in for scale
    from sdf import rbox
    return None

if __name__=='__main__':
    m=pickle.load(open(sys.argv[1],'rb'))
    out=sys.argv[2]
    # simple 5-stud player made of boxes
    def box(c,s):
        c=np.array(c);s=np.array(s)/2
        v=np.array([[x,y,z] for x in(-1,1) for y in(-1,1) for z in(-1,1)])*s+c
        q=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
        t=[]
        for a,b,c_,d in q: t+=[(a,b,c_),(a,c_,d)]
        return v,np.array(t)
    px,pz=-9.5,-17
    pl=[('pl',box((px,3.9,pz),(2,2,1))),('pl',box((px,5.6,pz),(1.3,1.3,1.3))),('pl',box((px,1.0,pz),(2,2,1))),
        ('pl',box((px-1.5,3.9,pz),(1,2,1))),('pl',box((px+1.5,3.9,pz),(1,2,1)))]
    rear=pickle.load(open(sys.argv[3],'rb'))
    views=[(m,(-24,15,-30),(0,6.5,-4),'Crawl, 3/4 front (blue = 5-stud player)'),(m,(-5,10.5,-25),(-0.3,9.3,-13),'Face: brow, scowl, mark over LEFT temple, gold tooth'),
           (m,(-36,9,2),(0,7.5,-1),'Crawl, side'),(rear,(-48,13,-6),(0,11,0),'Rear-up 55 deg (pitch on the wheel axle): ~5x player')]
    ims=[]
    for mm,e,t,lab in views:
        im=Image.fromarray(render(mm,e,t,900,650,40,pl)); d=ImageDraw.Draw(im)
        try: fnt=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',22)
        except Exception: fnt=None
        d.text((16,14),lab,fill=(255,255,255),font=fnt,stroke_width=2,stroke_fill=(40,20,10)); ims.append(im)
    canvas=Image.new('RGB',(1800,1300))
    for i,im in enumerate(ims): canvas.paste(im,((i%2)*900,(i//2)*650))
    canvas.save(out)
