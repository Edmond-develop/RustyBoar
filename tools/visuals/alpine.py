"""Blender 5.2 --background --factory-startup --python tools/visuals/alpine.py"""
from pathlib import Path
from math import cos, sin, tau
import bpy
import bmesh
from random import Random

root = Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)

def rock(name, seed, masses, sides):
    rng = Random(seed)
    verts, faces = [], []
    # Local +Z is up. Adjacent columns share a tilted bedding plane.
    dip = rng.uniform(.14, .29)
    for x, y, z, w, d, h, lean in masses:
        a = rng.uniform(-.28,.28)
        profile = [(tau*i/sides+rng.uniform(-.13,.13),rng.uniform(.83,1.12)) for i in range(sides)]
        previous = []
        seam = rng.uniform(.38,.62)
        for t, scale in [(0,1.10),(.25,1.02),(seam-.044,.94),(seam,.81),
                         (seam+.024,.92),(.86,.87),(.98,.74),(1,.49)]:
            ring = []
            for j,(theta,r) in enumerate(profile):
                size = scale*r*rng.uniform(.935,1.06)
                px,py = w*cos(theta)*size,d*sin(theta)*size
                xx = x+px*cos(a)-py*sin(a)+t*lean
                yy = y+py*cos(a)+px*sin(a)+sin(3*t)*d*.19
                zz = z+h*(t+.023*sin(theta*2.7+t)+rng.uniform(-.014,.014))+dip*xx+yy*.094
                ring.append(len(verts))
                verts.append((xx,yy,zz))
            if previous:
                for j in range(sides):
                    faces.append((previous[j-1],previous[j],ring[j],ring[j-1]))
            else:
                faces.append(tuple(reversed(ring)))
            previous = ring
        faces.append(tuple(ring))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm,faces=list(bm.faces),quad_method='BEAUTY')
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    return obj

buttress=rock('Buttress',339,[
    (0,.12,-.93,.79,.79,1.86,-.14),(-.58,.04,-.83,.48,.66,1.44,.05),
    (.63,.22,-.9,.55,.48,1.51,-.14),(.31,-.42,-.75,.34,.4,1.06,-.21),
    (-.34,-.48,-.88,.27,.39,1.5,-.13)],9)
spur=rock('Spur',217,[
    (0,.1,-.82,.81,.74,1.56,.23),(-.5,-.13,-.94,.46,.54,1.74,.22),
    (.66,-.16,-.95,.36,.48,1.12,.06)],8)
shale=rock('Shale',901,[
    (0,0,-.59,.88,.69,1.19,.16),(-.44,-.29,-.58,.46,.43,.83,.11)],7)
out=root/'assets/expedition/alpine.glb'
bpy.ops.export_scene.gltf(filepath=str(out), export_format='GLB',export_yup=True,export_materials='NONE')
for i,o in enumerate([buttress,spur,shale]):
    o.location.x=i*3.4
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_suffix('.blend')),compress=True)
