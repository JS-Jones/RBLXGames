import sys, math
sys.argv=[sys.argv[0]]
exec(open('/tmp/claude-0/s/059426305436/scratchpad/stage.py').read().split("# ---------- storm")[0])
si=[]
si+=[p for p in avatar(0,0.2,18,shirt="ff40a0",pants="2a2050",yaw=0.0,totem=(),scale=1.2) if p[1]!=[0.2*1.2,0.3*1.2,0.05*1.2]]
for ex in (-0.36,0.36): si.append(part((ex,0.2+4.8*1.2,18+0.79),(0.24,0.4,0.06),"141414"))
si.append(part((0,11.0,18),(8,8,8),"fafaff","SmoothPlastic","Ball"))
# storm in the board behind
for x,y in ((-6,30),(3,26),(-2,21),(6,17),(-9,22),(0,13)): si+=ball(x,y,"ffc828","Neon",trail="ffc828")
d=write(si,"si")
shot(d,"icon",(5,7,44),(0,24,-30),(1024,1024))
