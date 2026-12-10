import json, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
D="/tmp/claude-0/s/059426305436/scratchpad/store"
OUT="/home/user/RBLXGames/games/002-mega-ball-drop/store"
FB="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
GOLD=(255,200,40); PINK=(255,64,160); CYAN=(120,235,255); BACK=(22,20,54); WHITE=(255,255,255)
def F(n): return ImageFont.truetype(FB,n)
def proj(name,p):
    c=json.load(open(f"{D}/{name}.cam.json")); W,H=c["size"]
    eye=np.array(c["eye"],float); f=np.array(c["tgt"],float)-eye; f/=np.linalg.norm(f)
    r=np.cross(f,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,f)
    v=np.array(p,float)-eye; x,y,z=v@r,v@u,v@f
    fpx=(W/2)/math.tan(math.radians(35))
    return W/2+fpx*x/z, H/2-fpx*y/z
def txt(im,xy,s,size,fill,anchor="la",stroke=12,sc=BACK,shadow=True):
    d=ImageDraw.Draw(im); f=F(size)
    if shadow:
        sh=Image.new("RGBA",im.size,(0,0,0,0)); ImageDraw.Draw(sh).text((xy[0]+8,xy[1]+10),s,font=f,fill=(0,0,0,150),anchor=anchor,stroke_width=stroke,stroke_fill=(0,0,0,150))
        im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)))
    ImageDraw.Draw(im).text(xy,s,font=f,fill=fill,anchor=anchor,stroke_width=stroke,stroke_fill=sc)
def pill(im,xy,s,size,bg,fg=BACK,anchor="mm",pad=(28,14)):
    d=ImageDraw.Draw(im); f=F(size); b=d.textbbox(xy,s,font=f,anchor=anchor)
    box=[b[0]-pad[0],b[1]-pad[1],b[2]+pad[0],b[3]+pad[1]]
    sh=Image.new("RGBA",im.size,(0,0,0,0)); ImageDraw.Draw(sh).rounded_rectangle([box[0]+6,box[1]+8,box[2]+6,box[3]+8],radius=(box[3]-box[1])//2,fill=(0,0,0,140))
    im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)))
    d=ImageDraw.Draw(im); d.rounded_rectangle(box,radius=(box[3]-box[1])//2,fill=bg,outline=BACK,width=6)
    d.text(xy,s,font=f,fill=fg,anchor=anchor)
def vignette(im,strength=150):
    W,H=im.size; v=Image.new("L",(W,H),0); d=ImageDraw.Draw(v)
    for i in range(60):
        a=int(strength*(1-i/60)**2); d.rectangle([i*6,i*4,W-i*6,H-i*4],outline=a,width=7)
    blk=Image.new("RGBA",(W,H),(10,8,30,255)); blk.putalpha(v.filter(ImageFilter.GaussianBlur(30)))
    im.alpha_composite(blk)
def title(im,x,y,size=150,anchor="la"):
    a2="ra" if anchor=="ra" else "la"
    txt(im,(x,y),"MEGA BALL",size,WHITE,stroke=14,anchor=a2)
    txt(im,(x,y+size*1.02),"DROP",int(size*1.15),GOLD,stroke=16,anchor=a2)

# ---- thumb 1: hero storm ----
im=Image.open(f"{D}/t1.png").convert("RGBA"); vignette(im)
title(im,1860,30,130,"ra")
cx,cy=proj("t1",(0,13,-60))
pill(im,(cx+560,cy+20),"×1,000 JACKPOT!",68,GOLD)
d=ImageDraw.Draw(im); d.polygon([(cx+80,cy+5),(cx+210,cy-15),(cx+210,cy+45)],fill=GOLD,outline=BACK)
hx,hy=proj("t1",(0,34,-60))
pill(im,(hx+430,hy+10),"HOME RING ×3",46,CYAN)
txt(im,(1860,1040),"Carry giant balls. Pour the storm.",44,WHITE,anchor="rd",stroke=8)
im.convert("RGB").save(f"{OUT}/thumb_1.png")

# ---- thumb 2: climb ----
im=Image.open(f"{D}/t2.png").convert("RGBA"); vignette(im,120)
txt(im,(60,560),"CLIMB TO",88,WHITE,stroke=12)
txt(im,(60,655),"STAR SUMMIT",112,GOLD,stroke=14)
txt(im,(64,800),"10 floors, from the plaza to space",42,CYAN,stroke=8)
names=["TIPPY TOES","TREETOPS","ROOFTOP RUSH","CLOUD HOPPER","CLOUD NINE","JET STREAM","THIN AIR","EDGE OF THE SKY","MOONWALK","STAR SUMMIT"]
gems=[(255,200,40),(40,220,110),(240,30,70),(255,70,200),(215,250,255),(40,110,255),(170,80,255),(200,210,255),(150,240,255),(255,120,80)]
ax,ay=proj("t2",(-18,285,-53))
pill(im,(ax,ay-60),"YOU",40,GOLD)
im.convert("RGB").save(f"{OUT}/thumb_2.png")

# ---- thumb 3: board ----
im=Image.open(f"{D}/t3.png").convert("RGBA"); vignette(im,120)
rx,ry=proj("t3",(0,132,-60))
pill(im,(rx-430,ry+10),"HOME RING ×3!",60,WHITE)
bx,by=proj("t3",(-25,110,-60))
pill(im,(bx-40,by-90),"BUMPERS",40,(240,50,60),WHITE)
px,py=proj("t3",(25,138,-60))
pill(im,(px+120,py-60),"BOUNCE PADS",40,(90,230,120))
txt(im,(1860,830),"12 BALL SKINS",96,WHITE,anchor="ra",stroke=12)
txt(im,(1860,945),"8 board elements · 7 trails",48,CYAN,anchor="ra",stroke=8)
im.convert("RGB").save(f"{OUT}/thumb_3.png")

# ---- icon ----
S=1024
im=Image.new("RGBA",(S,S),BACK+(255,))
d=ImageDraw.Draw(im)
rays=Image.new("RGBA",(S,S),(0,0,0,0)); rd=ImageDraw.Draw(rays)
for i in range(18):
    a0=i*2*math.pi/18; a1=a0+math.pi/24
    rd.polygon([(S/2,470),(S/2+1100*math.cos(a0),470+1100*math.sin(a0)),(S/2+1100*math.cos(a1),470+1100*math.sin(a1))],fill=(255,64,160,55))
im.alpha_composite(rays)
g=Image.new("RGBA",(S,S),(0,0,0,0)); gd=ImageDraw.Draw(g)
for r in range(470,0,-10): gd.ellipse([S/2-r,470-r,S/2+r,470+r],fill=(255,200,40,int(120*(1-r/470)**1.6)))
im.alpha_composite(g)
# peg dots
for row in range(6):
    for col in range(8):
        x=70+col*125+(row%2)*62; y=90+row*150
        ImageDraw.Draw(im).ellipse([x-12,y-12,x+12,y+12],fill=(120,235,255,90))
# small balls falling
for (x,y,r,c) in ((150,250,55,CYAN),(880,200,48,PINK),(860,640,42,CYAN),(170,700,40,GOLD)):
    dd=ImageDraw.Draw(im); dd.ellipse([x-r,y-r,x+r,y+r],fill=c,outline=BACK,width=8); dd.ellipse([x-r*0.5,y-r*0.6,x-r*0.1,y-r*0.25],fill=WHITE)
# giant ball
cx,cy,R=S/2,450,300
sh=Image.new("RGBA",(S,S),(0,0,0,0)); ImageDraw.Draw(sh).ellipse([cx-R+20,cy-R+34,cx+R+20,cy+R+34],fill=(0,0,0,170)); im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(18)))
ball=Image.new("RGBA",(S,S),(0,0,0,0)); bd=ImageDraw.Draw(ball)
for i in range(60):   # radial shading
    t=i/59; r=R*(1-t)
    col=tuple(int(a*(1-t)+b*t) for a,b in zip((200,140,10),(255,225,90)))
    ox,oy=-R*0.28*t,-R*0.32*t
    bd.ellipse([cx+ox-r,cy+oy-r,cx+ox+r,cy+oy+r],fill=col)
mask=Image.new("L",(S,S),0); ImageDraw.Draw(mask).ellipse([cx-R,cy-R,cx+R,cy+R],fill=255)
ball.putalpha(Image.composite(ball.getchannel("A"),Image.new("L",(S,S),0),mask))
im.alpha_composite(ball)
d=ImageDraw.Draw(im)
d.rectangle([cx-R+4,cy-34,cx+R-4,cy+34],fill=PINK)
d.ellipse([cx-R,cy-R,cx+R,cy+R],outline=BACK,width=22)
d.ellipse([cx-R*0.62,cy-R*0.72,cx-R*0.18,cy-R*0.4],fill=(255,255,240))
# x1000 badge
bw,bh=760,210; bx0,by0=(S-bw)/2,700
sh=Image.new("RGBA",(S,S),(0,0,0,0)); ImageDraw.Draw(sh).rounded_rectangle([bx0+10,by0+16,bx0+bw+10,by0+bh+16],radius=60,fill=(0,0,0,170)); im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(12)))
d=ImageDraw.Draw(im)
d.rounded_rectangle([bx0,by0,bx0+bw,by0+bh],radius=60,fill=PINK,outline=BACK,width=14)
d.rounded_rectangle([bx0+18,by0+18,bx0+bw-18,by0+bh-18],radius=46,outline=(255,255,255,120),width=5)
f=F(170); d.text((S/2,by0+bh/2+4),"×1000",font=f,fill=WHITE,anchor="mm",stroke_width=12,stroke_fill=BACK)
d.rounded_rectangle([14,14,S-15,S-15],radius=150,outline=GOLD,width=30)
icon=im.resize((512,512),Image.LANCZOS).convert("RGB"); icon.save(f"{OUT}/icon.png")
icon.resize((64,64),Image.LANCZOS).save(f"{D}/icon64.png")
