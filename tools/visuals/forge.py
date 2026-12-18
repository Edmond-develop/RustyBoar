from pathlib import Path
from math import sin, cos, pi, tau
import random
import bpy, bmesh
from mathutils import Vector as V, Matrix
root = Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(127)
# Linear RGB, metallic (>1 for lamp lenses), roughness
rubber=(.012,.021,.028,0,.81)
ink=(.027,.058,.071,.48,.44)
iron=(.106,.151,.185,.73,.36)
bare=(.50,.59,.65,.82,.285)
brass=(.66,.35,.095,.71,.37)
rust=(.37,.083,.027,.41,.62)
orange=(.98,.17,.019,.32,.41)
gold=(1,.55,.054,.21,.54)
bone=(.845,.86,.776,.24,.46)
blue=(.012,.233,.375,.42,.33)
teal=(.048,.34,.29,.24,.53)
glass=(.012,.093,.132,.57,.119)
light=(1,.658,.245,2,.22)
led=(.1,.81,1,1.8,.22)
white=(.84,.93,1,0,.92)
cloth=(.8,.19,.04,0,.88)
darkcloth=(.103,.222,.21,0,.9)
wood=(.36,.163,.06,0,.75)
bm=bmesh.new()
palette=[]
both=(-1,1)
def vertex(v):
    x,y,z=v
    return bm.verts.new((x,-z,y))
def face(verts,mat):
    f=bm.faces.new(verts)
    if mat not in palette: palette.append(mat)
    f.material_index=palette.index(mat)
def loft(rows,mat):
    old=None
    for ring in rows:
        new=[vertex(v) for v in ring]
        if old is None:
            face(new,mat)
        else:
            for i in range(len(new)):
                face([new[i-1],new[i],old[i],old[i-1]],mat)
        old=new
    face(old,mat)
def box(p,d,m,r=0,tilt=0,axis='X'):
    x,h,z=[k/2 for k in d]
    rot=Matrix.Rotation(tilt,3,axis)
    r=min(x*.87,z*.87,h*.87,r)
    rows=[]
    for y,a in ([(-h,.64*r),(-h+r,0),(h-r,0),(h,.64*r)] if r else [(-h,0),(h,0)]):
        w=x-a
        l=z-a
        k=max(.00001,r-a)
        rect=[(-w,-l),(-w,l),(w,l),(w,-l)]
        if r:
            rect=[(-w+k,-l),(-w,-l+k),(-w,l-k),(-w+k,l),(w-k,l),(w,l-k),(w,-l+k),(w-k,-l)]
        rows.append([V(p)+rot@V((u,y,v)) for u,v in rect])
    loft(rows,m)
def rod(a,b,r,m,n=10,r2=None):
    a,b=V(a),V(b)
    v=(b-a).normalized()
    x=v.orthogonal().normalized()
    z=v.cross(x)
    loft([[p+rad*(cos(t*tau/n)*x+sin(t*tau/n)*z) for t in range(n)] for p,rad in [(a,r),(b,r if r2 is None else r2)]],m)
def cyl(x,y,z,r,h,m,n=16,rt=None):
    rod((x,y-h/2,z),(x,y+h/2,z),r,m,n,rt)
def finish(name):
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    me=bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.clear()
    uv=me.uv_layers.new()
    col=me.color_attributes.new(name="Finish",type="FLOAT_COLOR",domain="CORNER")
    for f in me.polygons:
        c=palette[f.material_index]
        f.material_index=0
        for i in f.loop_indices:
            col.data[i].color=(*c[:3],1)
            uv.data[i].uv=(c[3],1-c[4])
    me.update()
    obj=bpy.data.objects.new(name,me)
    bpy.context.collection.objects.link(obj)
    print(name,len(me.polygons))
