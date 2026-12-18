"""Bake periodic material channels and a distant alpine horizon. NumPy, SciPy, Pillow."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter
out = Path(__file__).resolve().parents[2] / "assets" / "expedition"
out.mkdir(parents=True,exist_ok=True)
rng = np.random.default_rng(202612)
def save(name, *channels):
    data = np.uint8(np.clip(np.stack(channels,-1)*255+0.5,0,255))
    Image.fromarray(data).save(out / (name+".png"),compress_level=4)

def noise(u,v,w,h=None):
    h = h or w
    return map_coordinates(rng.standard_normal((h,w),dtype=np.float32),[v*h,u*w],mode="grid-wrap",order=1)

def pack(name,height,albedo,scale):
    dx = (np.roll(height,1,1)-np.roll(height,-1,1))*scale
    dy = (np.roll(height,1,0)-np.roll(height,-1,0))*scale
    save(name,albedo,.5+dx,.5+dy)

def ground():
    v,u = np.indices((2048,2048),dtype=np.float32)/2048
    # Slipped wind crust, blown grit and granular compacted ice.
    bent = v+.034*noise(u,v,4)+.007*noise(u,v,12)+.002*noise(u,v,32)
    wave = noise(u,bent,9,38)
    comb = noise(u,bent,24,142)
    crust = np.tanh((wave+comb*.33)*2.6)
    grit = noise(u,v,380)
    dust = rng.standard_normal(u.shape,dtype=np.float32)
    h = wave*.5+crust*.24+comb*.11+grit*.035+dust*.018
    pack("drift",h,.48+wave*.121+crust*.09+comb*.039+grit*.043+dust*.05,1.05)
    # Pitting, brushed wear, long scoring and oxidised recesses.
    age = noise(u,v,7)*.4+noise(u,v,23)*.3+noise(u,v,64)*.23+grit*.19
    brush = noise(u,v,30,960)
    scratch = np.zeros_like(u)
    for _ in range(950):
        x,y = rng.integers(0,2048,2)
        n = rng.integers(10,220)
        a = rng.uniform(-.45,.45)
        i = np.arange(n)
        scratch[(y+(i*a).astype(int))%2048,(x+i)%2048] = np.sin(i/n*np.pi)*rng.random()
    rust = np.clip((age+grit*.32-.48)*2.45,0,1)
    pack("alloy",age*.15+brush*.036+dust*.035+rust*.148-scratch*.49,
         .46+age*.26+rust*.24+dust*.053+brush*.045-scratch*.39,.69)

def weather():
    v,u = np.indices((1024,1024),dtype=np.float32)/1024
    def fbm(n):
        return sum(noise(u,v,n*2**i)*(.58**i) for i in range(7))
    cloud = fbm(5)
    billow = fbm(11)
    grain = fbm(28)
    save("weather",.5+cloud*.195,.5+billow*.195,.5+grain*.19)

def horizon():
    # Project two kilometres of radially sampled terrain onto a distant azimuth strip.
    nx,ny = 4096,768
    v,u = np.indices((ny,nx),dtype=np.float32)
    u/=nx
    v/=ny
    z = v+.01*noise(u,v,65,6)
    x = u+.0025*noise(u,v,65,6)
    mass = 0
    for i in range(7):
        a = noise(x,z,24*2**i,4*2**i)
        mass += (.51**i)*(.64-np.abs(a))
    h = .105 + mass*.091 + .025*noise(x,z,10,3) + .038*np.sin(v*8)
    h = gaussian_filter(h,.78,mode="wrap")
    h -= np.maximum(.25-v,0)*.81
    h = np.clip(h,-.12,.33)
    dx = (np.roll(h,1,1)-np.roll(h,-1,1))*nx/12.56
    dy = -np.gradient(h,axis=0)*ny
    slope = (1+dx*dx+dy*dy)**-.5
    sun = np.clip((dx*.64-dy*.48+.60)*slope,0,1)
    grain = noise(u,v,1400,415)
    snow = np.clip((slope*.6+h*2.35+grain*.11-.41)*4,0,1)
    light = (.15+.85*sun)*(.23+.77*snow)
    height = 512
    a = np.zeros((height,nx),np.float32)
    depth = a.copy()
    coverage = a.copy()
    idx = np.arange(nx)
    ht = np.clip((h*height/.36).astype(int),0,height-1)
    last = np.zeros_like(idx)
    # Front to back horizon sweep, including gaps between consecutive samples.
    for i in range(ny):
        for j in range(max(0,(ht[i]-last).max())):
            mask = ht[i] > last+j
            dst = (height-1-last[mask]-j,idx[mask])
            a[dst]=light[i,mask]
            depth[dst]=.15+v[i,mask]*.8
            coverage[dst]=1
        last=np.maximum(last,ht[i])
    save("horizon",a,depth,coverage)

ground()
weather()
horizon()
