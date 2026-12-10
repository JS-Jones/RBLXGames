import json, math, sys, copy, random
sys.path.insert(0, "/home/user/RBLXGames/scripts")
import numpy as np
import render_map as rm
SRC="/home/user/RBLXGames/games/002-mega-ball-drop/reviews/renders/dump.json"
OUT="/tmp/claude-0/s/059426305436/scratchpad/store"
base=json.load(open(SRC))
I=[1,0,0,0,1,0,0,0,1]
def part(pos,size,col,mat="SmoothPlastic",shape="Block",tr=0,rot=None):
    return [list(pos)+(rot or I),list(size),col,tr,mat,shape]
def rotz(a):
    c,s=math.cos(a),math.sin(a); return [c,-s,0,s,c,0,0,0,1]
def roty(a):
    c,s=math.cos(a),math.sin(a); return [c,0,s,0,1,0,-s,0,c]
SKIN="ffcda0"
def avatar(x,y,z,shirt="3ca0ff",pants="2a2050",yaw=0.0,totem=(("fafaff",None),("78ebff",None),("ff40a0",None)),scale=1.0):
    P=[]; R=roty(yaw)
    def at(dx,dy,dz):
        c,s=math.cos(yaw),math.sin(yaw); return (x+(c*dx+s*dz)*scale, y+dy*scale, z+(-s*dx+c*dz)*scale)
    S=lambda v:[a*scale for a in v]
    P+= [part(at(-0.5,1,0),S([1,2,1]),pants,rot=R), part(at(0.5,1,0),S([1,2,1]),pants,rot=R)]
    P+= [part(at(0,3,0),S([2,2,1]),shirt,rot=R)]
    P+= [part(at(-1.5,4.6,0),S([1,2.2,1]),SKIN,rot=R), part(at(1.5,4.6,0),S([1,2.2,1]),SKIN,rot=R)]  # arms up
    P+= [part(at(-1.5,3.6,0),S([1.02,1.0,1.02]),shirt,rot=R), part(at(1.5,3.6,0),S([1.02,1.0,1.02]),shirt,rot=R)]  # sleeves
    P+= [part(at(0,4.65,0),S([1.3,1.3,1.3]),SKIN,rot=R)]
    # face: eyes
    fz=-0.66
    P+= [part(at(-0.3,4.8,-fz if yaw else fz),S([0.2,0.3,0.05]),"141414",rot=R), part(at(0.3,4.8,-fz if yaw else fz),S([0.2,0.3,0.05]),"141414",rot=R)]
    yb=5.3+0.3; d=5.0
    for col,band in totem:
        yb+=d/2
        P.append(part(at(0,yb,0),S([d,d,d]),col,"SmoothPlastic","Ball"))
        if band: P.append(part(at(0,yb,0),S([d*1.01,0.7,d*1.01]),band,"Neon","Cylinder",rot=rotz(math.pi/2)))
        yb+=d/2; d*=0.9
    return P
def ball(x,y,col,mat="SmoothPlastic",z=-60,d=5,trail=None):
    P=[part((x,y,z),(d,d,d),col,mat,"Ball")]
    if trail:
        for i,tr in enumerate((0.35,0.6,0.8)):
            P.append(part((x,y+3.2+i*2.2,z+0.1),(1.6-0.4*i,2.2,0.2),trail,"Neon","Block",tr))
    return P
def write(parts,name,light=None):
    d=copy.deepcopy(base); d["parts"]+=parts
    if light: d["info"]["lighting"]=light
    json.dump(d,open(f"{OUT}/{name}.json","w"))
    return d
def shot(d,name,eye,tgt,size):
    parts=rm.parse(d["parts"]); info=d.get("info",{})
    f=np.array(tgt,float)-np.array(eye,float); f/=np.linalg.norm(f)
    r=np.cross(f,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,f)
    rot=np.stack([r,u,-f],axis=1)
    rm.render_persp(parts,f"{OUT}/{name}.png",dict(info,heroCamera=list(eye)+list(rot.reshape(-1))),"hero",size=size)
    json.dump({"eye":eye,"tgt":tgt,"size":size},open(f"{OUT}/{name}.cam.json","w"))

GOLD="ffc828"; CYAN="78ebff"
# ---------- storm (shared by shot 1 and 3) ----------
storm=[]
storm+=avatar(-9,40.1,-53,shirt="ff40a0",yaw=math.pi, totem=(("78ebff",None),("78ebff",None),("78ebff",None)))
for x,y in ((-6,37.2),(-2.5,36.0)): storm+=ball(x,y,CYAN)
gold_pts=[(0.5,31),(-4,28.5),(4.5,27),(-8,24.5),(1,23.5),(8,21.5),(-12,20),(-3,19),(5,17.5),(12,15),(-8,14),(-15,12.5),(2.5,13),(9,10.5),(0,10.2),(-4,8)]
for x,y in gold_pts: storm+=ball(x,y,GOLD,"Neon",trail=GOLD)
for x,y in ((-17,27),(15,25)): storm+=ball(x,y,CYAN)   # misses
# jackpot glow
storm+=[part((0,11.6,-60),(11,0.6,5.6),"ffffff","Neon"), part((0,15,-57.6),(16,9,0.2),GOLD,"Neon","Block",0.75)]
# ---------- shot 1: hero storm ----------
s1=storm
d1=write(s1,"s1")
shot(d1,"t1",(-4,50,34),(0,26,-60),(1920,1080))

# ---------- shot 2: the climb to Star Summit ----------
s2=[]
s2+=avatar(-18,263.1,-53,shirt="3ca0ff",yaw=math.pi*0.85,totem=(("ffc828",None),("ff40a0",None),("78ebff",None),("fafaff",None)))
rnd=random.Random(9)
for i in range(140):   # stars on a dome behind and above
    a=rnd.uniform(-1.9,1.2); el=rnd.uniform(0.05,0.9); R=rnd.uniform(380,600)
    x=R*math.sin(a)*math.cos(el); z=-R*math.cos(a)*math.cos(el)-60; y=200+R*math.sin(el)
    s=rnd.uniform(1.5,3.5); col=rnd.choice(["ffffff","ffffff","78ebff","fff0be"])
    s2.append(part((x,y,z),(s,s,s),col,"Neon","Ball"))
MX,MY,MZ=-330,335,-190
s2.append(part((MX,MY,MZ),(80,80,80),"e1e1f0","SmoothPlastic","Ball"))
for dx,dy,dd in ((-15,12,18),(14,-10,14),(-4,-20,10),(20,18,9),(0,2,8)):
    s2.append(part((MX+dx+14,MY+dy,MZ+32),(dd,dd,dd),"b4b4cd","SmoothPlastic","Ball"))
s2.append(part((170,330,-380),(40,40,40),"aa5aff","SmoothPlastic","Ball"))
s2.append(part((170,330,-380),(1.5,80,80),"ff40a0","Neon","Cylinder",rot=[0.3,-0.95,0,0.95,0.3,0,0,0,1]))
for i in range(30):    # cloud layer far below
    a=rnd.uniform(0,2*math.pi); R=rnd.uniform(90,320); x=R*math.cos(a); z=R*math.sin(a)-60
    if abs(x)<75 and z>-70: continue
    y=rnd.uniform(118,140)
    for k in range(3):
        s2.append(part((x+rnd.uniform(-10,10),y+rnd.uniform(-2,4),z+rnd.uniform(-8,8)),(rnd.uniform(14,26),rnd.uniform(5,9),rnd.uniform(10,18)),"ffffff"))
for i in range(120):
    x=rnd.uniform(-700,-60); z=rnd.uniform(-500,250); y=rnd.uniform(240,560)
    if x>-100 and z<0: continue
    s=rnd.uniform(1.8,4); s2.append(part((x,y,z),(s,s,s),rnd.choice(["ffffff","ffffff","78ebff","fff0be"]),"Neon","Ball"))
# a few balls being poured from the top
for x,y in ((-14,258.5),(-11,253),(-15,247.5),(-9,241)): s2+=ball(x,y,"78ebff")
night={"clockTime":23.5,"ambient":"7373a5","atmosphere":"3c3c8c","decay":"0a0a28","haze":0}
d2=write(s2,"s2",night)
shot(d2,"t2",(58,282,30),(-45,262,-60),(1920,1080))

# ---------- shot 3 probe ----------
if False:
    for name,y in (("p3a",110),("p3b",134),("p3c",158)):
        shot(base,name,(0,y,-2),(0,y-2,-60),(960,540))

# ---------- shot 3: board, elements, HOME ring, skins ----------
s3=[]
s3+=avatar(-4,143.1,-53,shirt="5ae678",yaw=math.pi,totem=(("e62832",None),("82c8ff",None),("78ff50",None)))
skins=[("e62832","SmoothPlastic","ff8080"),("82c8ff","SmoothPlastic","ffffff"),("78ff50","Neon","78ff50"),("ff6e1e","Neon","ffb040"),
       ("5a1ea0","Neon","c08cff"),("c8cdd7","SmoothPlastic","5aa0ff"),("3caa46","SmoothPlastic","ff5a78"),("1a1220","SmoothPlastic","aa46ff"),
       ("5ae6ff","Neon","ff3cc8")]
pts=[(-2,138),(3,133.5),(-1,129),(-9,125),(7,121),(-15,116),(13,112.5),(-5,109),(4,103.5)]
for (x,y),(c,m,tr) in zip(pts,skins): s3+=ball(x,y,c,m,trail=tr)
d3=write(s3,"s3")
shot(d3,"t3",(24,134,8),(0,121,-60),(1920,1080))
