"""blender -b --factory-startup --python tools/maze/build.py
The GLB shares one origin. The .blend displays the kit in rows.
Local +Y is up, +Z faces the viewer in Godot.
"""
import bpy
import bmesh
import math
import random
import numpy as np
from pathlib import Path
from math import sin, cos, pi, tau

here = Path(__file__).resolve().parent
dst = here.parents[1] / "assets" / "maze"
dst.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(7311)
rand = rng.uniform

def texture():
    # Periodic warped Voronoi fractures, sediment and air inclusions.
    n = 1024
    y, x = np.indices((n, n), dtype=np.float32) / n
    gen = np.random.default_rng(411)
    def noise(k, u=x, v=y):
        a = gen.random((k, k), dtype=np.float32)
        i, j = np.floor(u*k).astype(int), np.floor(v*k).astype(int)
        s, t = u*k-i, v*k-j
        s, t = s*s*(3-2*s), t*t*(3-2*t)
        def row(j):
            return a[j%k, i%k]*(1-s) + a[j%k, (i+1)%k]*s
        return row(j)*(1-t) + row(j+1)*t
    def cracks(k, u, v):
        pts = gen.random((k, k, 2))
        u, v = u*k, v*k
        i, j = np.floor(u).astype(int), np.floor(v).astype(int)
        a = b = np.full_like(u, 9.0)
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                p = pts[(j+dj)%k, (i+di)%k]
                d = np.hypot(i+di+p[:,:,0]-u, j+dj+p[:,:,1]-v)
                b = np.minimum(b, np.maximum(a, d))
                a = np.minimum(a, d)
        return b-a
    u = x + noise(4)*.06 + noise(30)*.005 + noise(170)*.0009
    v = y + noise(5)*.045 + noise(17)*.008 + noise(150)*.001
    edge = cracks(6, u, v)
    fault = np.exp(-edge*80) + .38*np.exp(-cracks(19,u,v)*39)*noise(6)
    grain = gen.random((n,n))
    bands = noise(32, u, v*3)*.35 + noise(7, u, v*4)*.65
    frost = noise(4)*.39 + bands*.26 + noise(60)*.11 + noise(190)*.08 + grain*.045
    relief = frost*.34 + fault*.26 - np.exp(-edge*15)*.15
    packed = np.ones((n,n,4),dtype=np.float32)
    packed[:,:,0] = frost + fault*.43 + (grain>.997)*.32
    packed[:,:,1] = .5 + (relief-np.roll(relief,1,1))*2
    packed[:,:,2] = .5 + (relief-np.roll(relief,1,0))*2
    image = bpy.data.images.new("Fissures", n, n, alpha=False, is_data=True)
    image.pixels.foreach_set(np.clip(packed,0,1).ravel())
    image.filepath_raw = str(dst / "fissures.png")
    image.file_format = "PNG"
    image.save()
texture()

def mat(name, color, metal, rough, power=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    for key, value in {"Base Color": (*color,1), "Metallic":metal, "Roughness":rough,
                       "Emission Color":(*color,1), "Emission Strength":power}.items():
        b.inputs[key].default_value = value
    return m

ice = mat("Serac", (.07,.4,.65), .04,.22)
iron = mat("Blued iron", (.026,.055,.086), .72,.32)
brass = mat("Machined copper", (.64,.24,.046), .72,.26)
ivory = mat("Enamel", (.63,.78,.85), .38,.26)
rubber = mat("Gasket", (.007,.013,.024), .15,.59)
hot = mat("Arc", (1,.23,.015), .2,.19,4)
cold = mat("Polar", (.025,.7,1), .16,.15,3)
glass = mat("Optic", (.012,.13,.23), .53,.1)
verts, faces, slots = [], [], []

def rings(rows, m):
    n, start = len(rows[0]), len(verts)
    for row in rows:
        verts.extend((x,-z,y) for x,y,z in row)
    faces.append(tuple(range(start,start+n)))
    for k in range(len(rows)-1):
        a = start + k*n
        for i in range(n):
            j = (i+1)%n
            faces.append((a+i,a+j,a+j+n,a+i+n))
    a = start + (len(rows)-1)*n
    faces.append(tuple(reversed(range(a,a+n))))
    slots.extend([m]*(2+n*(len(rows)-1)))

def block(p, size, m, angle=0):
    x,y,z = p
    a,b,c = (s*.5 for s in size)
    rings([[(x+i*cos(angle)-j*sin(angle),y+j*cos(angle)+i*sin(angle),z+d)
             for i,j in [(-a,-b),(a,-b),(a,b),(-a,b)]] for d in (-c,c)],m)

def cyl(p, r, length, m, n=24, upright=False, end=None):
    x,y,z = p
    def point(a,d,r):
        return (x+cos(a)*r,y+d,z+sin(a)*r) if upright else (x+cos(a)*r,y+sin(a)*r,z+d)
    rings([[point(tau*i/n,d,r0) for i in range(n)] for d,r0 in
           [(-length/2,r),(length/2,r if end is None else end)]],m)

def radial(radius, count, dims, z, m, offset=0, y=0):
    for i in range(count):
        a = i*tau/count+offset
        block((radius*cos(a),y+radius*sin(a),z),dims,m,a)

def finish(name, bevel=0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    materials = list(dict.fromkeys(slots))
    for m in materials:
        mesh.materials.append(m)
    for f,m in zip(mesh.polygons,slots):
        f.material_index = materials.index(m)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel,segments=2,affect='EDGES',clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    ob = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(ob)
    verts.clear()
    faces.clear()
    slots.clear()

def shard(x,z,w,d,h,lean=0,base=-.25,blade=False):
    # Split vertical planes with a scalloped foot, sheared crown and chipped ridge.
    outline = [(-.5,-.32),(-.32,-.5),(.04,-.48),(.34,-.5),(.5,-.25),
               (.5,.28),(.31,.5),(-.07,.46),(-.35,.5),(-.5,.24)]
    outline = [(i+rand(-.05,.05),j+rand(-.04,.04)) for i,j in outline]
    slope = rand(-.19,.19)
    rows=[]
    for t,s in [(0,1),(.18,.98),(.72,.79 if blade else .97),(.94,.48 if blade else .88),(1,.06 if blade else .62)]:
        rows.append([(x+i*w*s+lean*t+rand(-.024,.024)*w,
                      base+h*t*(1+slope*i+rand(-.04,.04)),z+j*d*s+rand(-.02,.02)*d)
                     for i,j in outline])
    rings(rows,ice)

for k in range(6):
    # Ten metre wall. Overlapping columns keep seams closed on right-angle turns.
    n = 4+k%3
    for i in range(n):
        x = ((i+.5)/n-.5)*10
        shard(x,rand(-.14,.14),12.8/n,rand(2.35,2.75),rand(6.6,8.5),rand(-.65,.65))
    for side in (-1,1):
        for i in range(6):
            shard((i-2.5)*1.58+rand(-.4,.4),side*1.1,rand(.48,1.58),rand(.52,.92),
                  rand(1.0,6.1),rand(-.54,.54),blade=True)
    finish("Wall%d"%k)
for i in range(7):
    a = i*tau/7
    shard(.76*cos(a),.76*sin(a),1.72,1.7,rand(6,10),cos(a)*1.2,blade=True)
shard(0,0,2,2,11.2,.35)
finish("Spire")
for i in range(-4,5):
    shard(i*1.21,0,1.92,2.65,rand(1.9,3.0),rand(-.2,.2),-.23-.048*i*i)
finish("Arch")
for x in (-.18,0,.2):
    shard(x,0,.34,.45,1.7 if x else 2.08,.08,0,True)
finish("Fang")
for i in range(-2,3):
    shard(i*.39,rand(-.13,.13),.42,.51,rand(1.36,1.84),rand(-.18,.18),0,True)
finish("Teeth")
for i in range(14):
    a = i*tau/14
    block((.92*cos(a),.0,.92*sin(a)),(.13,.04,.13),hot)
cyl((0,-.055,0),1.09,.1,iron,32,True)
cyl((0,-.007,0),.78,.036,brass,24,True)
cyl((0,.012,0),.70,.022,rubber,24,True)
for i in range(-2,3):
    block((i*.21,.025,0),(.09,.01,1.05-.12*abs(i)),iron)
finish("Vent",.004)

# A ribbed pressure bulkhead with opposed chevrons, recessed rails and seal mount.
block((0,4.5,0),(9.18,9,1.54),iron)
for s in (-1,1):
    for j in range(5):
        h = .95+j*1.72
        block((s*2.28,h,.8),(4.38,1.61,.28),glass)
        for k in range(3):
            block((s*(1.12+k*1.05),h,.99),(.91,1.42,.15),iron)
        block((s*2.3,h,1.12),(4.46,.13,.15),brass,s*.27)
        for x in (.45,4.1):
            cyl((x*s,h,1.24),.108,.12,ivory,6)
    block((s*4.43,4.5,1.02),(.32,8.92,.56),brass)
    block((s*.25,4.6,1.1),(.075,8.55,.09),cold)
    block((s*2.33,4.5,-.87),(4.32,8.65,.22),glass)
    block((s*2.35,4.5,-1.05),(.22,8,.28),brass,s*.43)
for i in range(9):
    block((0,i+.48,1.23),(.25,.68,.26),ivory)
cyl((0,1.1,1.75),.84,1.44,iron)
cyl((0,1.1,2.35),1.32,.19,brass,32)
finish("Door",.026)
for s in (-1,1):
    block((s*5.2,5,0),(1.32,10,3.5),iron)
    for i in range(6):
        block((s*5.2,.83+i*1.62,1.83),(1.31,1.44,.55),ivory)
        block((s*5.2,.83+i*1.62,2.13),(1.12,.62,.18),iron)
        block((s*5.2,.83+i*1.62,2.25),(.7,.12,.08),cold)
    block((s*4.95,9.23,1.95),(2.28,1.03,.82),brass)
block((0,9.76,0),(11.76,1.3,3.76),iron)
for i in range(-8,9):
    block((i*.49,9.8,1.92),(.21,.76,.19),brass,.48)
finish("Lintel",.042)
for r,z,depth,m in [(1.26,-.32,.26,iron),(1.18,-.16,.11,ivory),(1.06,-.07,.11,rubber),
                    (.88,.0,.10,brass),(.73,.065,.09,glass),(.52,.13,.06,hot),(.43,.17,.08,rubber),
                    (.25,.24,.16,hot)]:
    cyl((0,0,z),r,depth,m,48)
radial(1.13,24,(.23,.08,.15),-.024,brass)
radial(.97,12,(.13,.17,.09),.04,cold)
radial(.69,6,(.29,.16,.13),.18,ivory)
finish("Iris",.016)
# Lamp barrel points +Z. Pivot at the exit pupil.
for r,z,d,m in [(.9,-1.56,2,iron),(.84,-.63,.43,brass),(.71,-.34,.4,rubber),
                (.66,-.16,.17,ivory),(.58,-.06,.08,hot),(.49,-.015,.06,glass),(.31,.04,.12,hot)]:
    cyl((0,0,z),r,d,m,32)
for i in range(6):
    cyl((0,0,-.57-i*.26),1.01,.094,brass if i%2 else ivory,32)
radial(.81,16,(.17,.085,.55),-.43,iron)
radial(.47,8,(.2,.058,.06),.04,brass)
block((0,-.87,-1.32),(2.33,.58,2.88),iron)
for s in (-1,1):
    block((s*.99,-.1,-1.29),(.34,1.55,1.68),iron)
    for i in range(5):
        block((s*1.18,-.4+.19*i,-1.29),(.08,.08,1.34),hot)
finish("Emitter",.021)
for i in range(3):
    cyl((0,.1+.14*i,0),1.24-.13*i,.18,iron if i!=1 else brass,12,True)
for s in (-1,1):
    block((s*.89,1.16,0),(.18,1.64,.42),ivory)
    block((s*.89,1.99,0),(.3,.27,.54),brass)
cyl((0,1.14,0),.86,.24,brass,8)
cyl((0,1.14,.13),.78,.08,cold,8)
cyl((0,1.14,.18),.7,.04,glass,8)
radial(.54,4,(.27,.065,.06),.22,hot,pi*.25,1.14)
finish("Relay",.017)
for i in range(3):
    cyl((0,.12+i*.21,0),.34-i*.07,.23,iron,8,True)
cyl((0,.88,0),.088,1.14,brass,8,True)
cyl((0,1.52,0),.14,.48,cold,8,True)
cyl((0,1.8,0),.17,.1,iron,8,True)
finish("Post",.01)
for y in (.16,.94):
    cyl((0,y,0),.61,.25,iron,12,True)
cyl((0,.56,0),.44,.65,hot,16,True)
for i in range(8):
    a=i*tau/8
    block((.49*cos(a),.56,.49*sin(a)),(.091,.73,.091),brass)
finish("Heater",.012)
block((0,.54,0),(1.58,1.01,1.17),iron)
for side in (-1,1):
    block((.54*side,.56,0),(.18,1.16,1.27),brass)
    for i in range(5):
        block((0,.28+.13*i,.6*side),(.77,.074,.044),ivory)
    block((0,1.03,.54*side),(1.69,.13,.22),ivory)
finish("Cache",.025)
bpy.ops.export_scene.gltf(filepath=str(dst/"borea.glb"),export_format='GLB',export_yup=True,export_cameras=False)

# Only move object origins for the Blender gallery. Godot reads local mesh data.
def gallery():
    rows = (("Door","Lintel","Iris","Emitter","Relay"),
            ("Cache","Heater","Post","Vent","Teeth","Fang"),
            ("Arch","Spire","Wall0","Wall1"),
            ("Wall2","Wall3","Wall4","Wall5"))
    for j,row in enumerate(rows):
        for i,key in enumerate(row):
            obj = bpy.data.objects[key]
            obj.location = ((i-(len(row)-1)*.5)*(6 if j == 1 else 14), (j-1)*12, 0)
    for m in bpy.data.materials:
        if m.node_tree and (node := m.node_tree.nodes.get("Principled BSDF")):
            m.diffuse_color = node.inputs["Base Color"].default_value
    for screen in bpy.data.screens:
        for a in screen.areas:
            if a.type == 'VIEW_3D':
                view = a.spaces.active
                view.region_3d.view_distance = 55
                view.region_3d.view_location = (0, 5, 2)
                view.shading.color_type = 'MATERIAL'
                view.shading.show_cavity = True
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(here/"Borea.blend"),compress=True)

gallery()
