from pathlib import Path
from math import sin,cos,pi,tau
import bpy
from mathutils import Vector, Matrix

root=Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
def material(key,c,metal=.5,rough=.37,emit=0):
    m=bpy.data.materials.new(key)
    m.diffuse_color=(*c,1)
    if not m.use_nodes: m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=m.diffuse_color
    p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=rough
    if emit:
        p.inputs['Emission Color'].default_value=m.diffuse_color
        p.inputs['Emission Strength'].default_value=emit
    return m
mats=[material("Ceramic",(.86,.85,.77),.23),material("Graphite",(.024,.043,.073),.71),
      material("Rescue",(.96,.155,.018),.28),material("Titanium",(.31,.39,.45),.86),
      material("Brass",(.76,.39,.096),.72),material("Optic",(.11,.76,1.),.2,.17,3.8),
      material("Amber",(1.,.28,.03),.2,.19,4.6),material("Glass",(.009,.058,.103),.31,.13)]
V=[]; F=[]; M=[]; S=[]
def face(ids,mat,smooth=False):
    F.append(ids);M.append(mat);S.append(smooth)
def save(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(V,[],F)
    for m in mats: mesh.materials.append(m)
    for p,m,s in zip(mesh.polygons,M,S):
        p.material_index=m
        p.use_smooth=s
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    V.clear();F.clear();M.clear();S.clear()
def lathe(pos,profile,mat,n=36,axis=(0,0,1),smooth=True):
    rot=Vector((0,0,1)).rotation_difference(Vector(axis).normalized())
    prev=None
    for z,r in profile:
        ring=[]
        for i in range(n):
            a=tau*i/n
            ring.append(len(V))
            V.append(Vector(pos)+rot@Vector((r*cos(a),r*sin(a),z)))
        if prev is None: face(ring[::-1],mat)
        else:
            for i in range(n): face([prev[i-1],prev[i],ring[i],ring[i-1]],mat,smooth)
        prev=ring
    face(prev,mat)
def cyl(pos,r,z1,z2,m,n=32):
    lathe(pos,[(z1,r),(z2,r)],m,n)
def pipe(a,b,r,m,n=8):
    v=Vector(b)-Vector(a)
    lathe(a,[(0,r),(v.length,r)],m,n,v)
def box(pos,size,m,yaw=0):
    idx=len(V)
    rot=Matrix.Rotation(yaw,3,'Z')
    for k in range(8):
        v=Vector([size[j]*(.5 if k&(1<<j) else -.5) for j in range(3)])
        V.append(Vector(pos)+rot@v)
    for f in [[0,2,3,1],[4,5,7,6],[0,1,5,4],[1,3,7,5],[3,2,6,7],[2,0,4,6]]:
        face([idx+i for i in f],m)
def polar(a,r,z): return (cos(a)*r,sin(a)*r,z)
def panel(a,r,z,w,h,m,d=.04):
    box(polar(a,r,z),(d,w,h),m,a)
