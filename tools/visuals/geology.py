"""Bake seamlessly wrapping linear data for Borea's soils and bedrock.
Red = cavity and material response, green/blue = signed surface gradient.
The maps are procedural. No photographic inputs. python -B tools/visuals/geology.py
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
from PIL import Image

out=Path(__file__).resolve().parents[2]/"assets"/"expedition"
N=1024
v,u=np.indices((N,N),dtype=np.float32)/N
rng=np.random.default_rng(413159)
def noise(n,m=None):
    return map_coordinates(rng.standard_normal((m or n,n),dtype=np.float32),
                           [v*(m or n),u*n],mode="grid-wrap",order=1)
def smooth(a,s):
    return gaussian_filter(a,s,mode="wrap")
def ramp(x):
    a=x.clip(0,1)
    return a*a*(3-2*a)
def cells(count,aspect,dx,dy):
    # Periodic Voronoi with a displacement field; elongated blocks follow the bedding.
    sites=rng.random((count,2))*[1,aspect]
    tree=cKDTree(sites,boxsize=[1,aspect])
    sample=np.stack([((u+dx)%1)*.999999,((v+dy)%1)*aspect*.999999],-1)
    d,idx=tree.query(sample,k=2,workers=3)
    scale=np.sqrt(count/aspect)
    return (d[:,:,0]*scale).astype('f'),((d[:,:,1]-d[:,:,0])*scale).astype('f'),rng.random(count,dtype='f')[idx[:,:,0]]
def pack(name,value,height,gain):
    h=smooth(height,.64)
    dx=(np.roll(h,1,1)-np.roll(h,-1,1))*gain
    dy=(np.roll(h,1,0)-np.roll(h,-1,0))*gain
    f=np.stack([value,.5+dx,.5+dy],-1)
    Image.fromarray((255*f.clip(.008,.992)).astype(np.uint8)).save(out/(name+".png"))
def limestone():
    dx=.007*noise(7)+.002*noise(26)+.0007*noise(106)
    dy=.024*noise(4)+.003*noise(28)+.001*noise(130)
    d,seam,tone=cells(156,2.4,dx,dy)
    fracture=ramp((seam-.007)*12)
    fault=ramp((seam-.01)*3)
    shale=noise(15,57)*.48+noise(37,149)*.24+noise(140,310)*.11+noise(561)*.06
    lamina=np.sin((v+dy)*2*np.pi*32+shale*1.6)
    grit=noise(550)
    h=(fracture*.2+fault*.32)*(.76+tone*.45)+shale*.066+lamina*.037+grit*.018
    value=.19+fracture*.13+fault*.145+tone*.13+shale*.081+lamina*.034+grit*.032
    value+=(h-smooth(h,6))*.47
    pack("bedding",value,h,1.05)
def moraine():
    fine=noise(460)
    d,edge,t=cells(560,1.18,noise(68)*.0012,noise(75)*.0015)
    radius=(.18+.41*t)
    a=ramp((radius-d)*8)*ramp(edge*9)
    h=a*(.56+.4*t-.84*d)
    b,r,l=cells(8500,1.04,noise(250)*.0004,noise(431)*.0004)
    chips=ramp((.36-b)*8)*ramp(r*5)
    dirt=.055*noise(64)+.047*noise(133)+.02*noise(240)+.02*fine
    h+=chips*(.11+.18*l)*(1-a)+dirt
    value=.35+a*(t*.46+.08)+chips*(.19*l+.09)*(1-a)+dirt*.91+.5*(h-smooth(h,3))
    pack("moraine",value,h,.91)
limestone()
moraine()
