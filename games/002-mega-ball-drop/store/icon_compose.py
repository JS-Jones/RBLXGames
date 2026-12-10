import math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
D="/tmp/claude-0/s/059426305436/scratchpad/store"; OUT="/home/user/RBLXGames/games/002-mega-ball-drop/store"
FB="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
GOLD=(255,200,40); PINK=(255,64,160); BACK=(22,20,54); WHITE=(255,255,255)
S=1024
src=Image.open(f"{D}/icon.png").convert("RGBA")
im=src.crop((152,250,872,970)).resize((S,S),Image.LANCZOS)
# darken edges a bit for focus
v=Image.new("L",(S,S),0); d=ImageDraw.Draw(v)
for i in range(40): d.rectangle([i*8,i*8,S-i*8,S-i*8],outline=int(140*(1-i/40)**2),width=9)
blk=Image.new("RGBA",(S,S),(10,8,30,255)); blk.putalpha(v.filter(ImageFilter.GaussianBlur(25))); im.alpha_composite(blk)
# badge: tilted sticker across the top
bw,bh=700,200
badge=Image.new("RGBA",(bw+60,bh+60),(0,0,0,0)); bd=ImageDraw.Draw(badge)
bd.rounded_rectangle([30,30,30+bw,30+bh],radius=64,fill=GOLD,outline=BACK,width=16)
bd.rounded_rectangle([50,50,10+bw,10+bh],radius=46,outline=(255,255,255,150),width=6)
bd.text((30+bw/2,30+bh/2+4),"×1000",font=ImageFont.truetype(FB,170),fill=WHITE,anchor="mm",stroke_width=14,stroke_fill=BACK)
badge=badge.rotate(7,expand=True,resample=Image.BICUBIC)
sh=Image.new("RGBA",badge.size,(0,0,0,0)); sh.putalpha(badge.getchannel("A").point(lambda a:int(a*0.6)))
x0,y0=int((S-badge.width)/2)+20,40
im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(10)),(x0+10,y0+16)); im.alpha_composite(badge,(x0,y0))
# frame
mask=Image.new("L",(S,S),0); ImageDraw.Draw(mask).rounded_rectangle([0,0,S-1,S-1],radius=150,fill=255)
bg=Image.new("RGBA",(S,S),BACK+(255,)); bg.paste(im,(0,0),mask); im=bg
ImageDraw.Draw(im).rounded_rectangle([12,12,S-13,S-13],radius=145,outline=PINK,width=28)
out=im.resize((512,512),Image.LANCZOS).convert("RGB"); out.save(f"{OUT}/icon.png")
chk=Image.new("RGB",(512+20+64+20+32,512),"white"); chk.paste(out,(0,0)); chk.paste(out.resize((64,64),Image.LANCZOS),(532,0)); chk.paste(out.resize((32,32),Image.LANCZOS),(616,0))
chk.save(f"{D}/iconcheck2.png")
