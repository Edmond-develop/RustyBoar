"""Bake the diffuse/coverage texture used by the conifer branch meshes."""
from pathlib import Path
from PIL import Image, ImageDraw
import math, random
root=Path(__file__).resolve().parents[2]
rng=random.Random(938)
R=rng.uniform
size=2048
im=Image.new("RGBA",(size,size),(20,57,51,0))
draw=ImageDraw.Draw(im)
def stroke(a,b,width,c):
    draw.line((*a,*b),c,width=max(1,int(width)))
def shift(a,t,d):
    return (a[0]+math.cos(t)*d,a[1]+math.sin(t)*d)
def sprig(p,angle,length):
    tip=shift(p,angle,length)
    stroke(p,tip,8,(78,78,50,255))
    green=R(.69,1.08)
    for i in range(55):
        f=i/55
        root=shift(p,angle,length*f)
        angle2=angle+(-1 if i%2 else 1)*R(.36,1.32)*(1-f*.62)
        end=shift(root,angle2,R(36,96)*(.7+.4*f))
        tone=green*(.55+f*.42+R(-.12,.25))
        stroke(root,end,R(4,10),(int(61*tone),int(124*tone),int(92*tone),255))
        stroke(shift(root,angle2,28),end,3,(int(117*tone),int(155*tone),int(120*tone),255))
for i in range(34):
    t=i/34
    p=(1024+math.sin(t*7)*23,2010-1840*t)
    stroke(p,(1024+math.sin((t+.03)*7)*23,p[1]-65),36*(1-t)+6,(99,70,37,255))
    d=R(.8,1.18)*((1-t)**.56)*844
    alpha=-math.pi*.5+(-1 if i%2 else 1)*R(.53,1.31)
    stroke(p,shift(p,alpha,d),12,(82,73,46,255))
    for j in range(10):
        f=j/10
        a=alpha+(-1 if j%2 else 1)*R(.27,1.12)
        sprig(shift(p,alpha,d*f),a,(1-f*.45)*R(136,276)*(1-t*.58))
    sprig(shift(p,alpha,d*.83),alpha,125)
sprig((1024,420),-math.pi/2,300)
im.resize((1024,1024),Image.Resampling.LANCZOS).save(root/"assets/expedition/sprig.png")
