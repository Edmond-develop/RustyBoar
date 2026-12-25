"""Blender 4.5+. Positive Y points forward, Z up. Cabin floor is Z=0."""
from pathlib import Path
import sys, random
sys.path.insert(0,str(Path(__file__).parent))
from rocket_parts import *
import flight_hardware as hardware
import bridge_mk2 as mk
import orbital_bay as bay
import avionics
import rescue_capsule
import engine_room
from mathutils import noise
mats.extend([material("Ivory",(.58,.65,.69),.38,.33),
             material("Blue steel",(.055,.105,.156),.51,.39),
             material("Rubber",(.008,.011,.022),.05,.74),
             material("Frost",(.69,.94,1.),.08,.32,2.1),
             material("Service",(.96,.055,.014),.2,.32,3.8)])
def finish(name,bevel=0):
    save(name)
    ob=bpy.data.objects[name]
    if bevel:
        bpy.context.view_layer.objects.active=ob
        mod=ob.modifiers.new("Edge roll","BEVEL")
        mod.width=bevel
        mod.segments=2
        mod.use_clamp_overlap=False
        mod.harden_normals=True
        mod.angle_limit=.72
        bpy.ops.object.modifier_apply(modifier=mod.name)

def oblong(a,b,r,m):
    pipe(a,b,r,m,12)
    for k in (.04,.94):
        x=Vector(a).lerp(Vector(b),k)
        pipe(x,x+(Vector(b)-Vector(a)).normalized()*.064,r*1.35,3,14)

# Pressure hull, windows are actual openings between double-skinned frames.
bay.split_floor(10.1,14.4,-.25,.42,1)
bay.roof()
box((0,-7.95,2.2),(10,.26,4.45),9)
for side in (-1,1):
    x=side*4.97
    box((x,-4.73,2.18),(.31,6.12,4.4),9)
    for z in (.38,4.04): box((x,2.34,z),(.32,8.05,.77),9)
    for y in (-7.68,-5.75,-3.56,-1.62,.92,3.62,6.16):
        box((x*.963,y,2.2),(.32,.23,4.36),1)
        for z in (.7,3.72):
            pipe((x*.98,y,z),(x*.82,y,.15 if z<1 else 4.3),.15,8)
    for z in (.82,3.58):
        box((x*.977,2.3,z),(.22,8,.112),3)
    for y in (-6.77,-2.62):
        box((x*.958,y,2.14),(.32,1.66,3.91),8)
    for j in range(8):
        y=j*1.7-6.75
        box((side*4.57,y,.3),(.46,1.68,.56),9)
    box((side*4.77,-4.66,1.48),(.18,1.95,2.94),1)
for z in (.32,4.16):
    box((0,6.32,z),(10.06,.36,.67),8)
    box((0,6.12,z), (9.83,.08,.23),1)
for x in (-3.38,3.38):
    pipe((x,6.19,.47),(x*.76,6.19,4.21),.132,1,10)
    pipe((x,6.17,.47),(x*.76,6.17,4.21),.077,8,10)
finish("Cabin",.018)
mk.palette()
bay.palette()
bay.deck(finish)
engine_room.build(finish)
bay.vault(finish)
bay.freight(finish)
bay.machinery(finish)
bay.outfitting(finish)
bay.suit_cover(finish)
bay.gantry(finish)
avionics.terminal(finish)
avionics.helm(finish)
mk.service(finish)
rescue_capsule.build(finish)
hardware.bridge(finish)
hardware.chamber(finish)
hardware.eva(finish)
hardware.skin(finish)
# Coaxial drive pods. Hull has open glazing at the front and along the sides.
for side in (-1,1):
    for j in range(6):
        x=side*5.19
        box((x,-6.89+j*2.39,-.11),(.65,2.34,1.57),8)
        box((x,-6.89+j*2.39,4.37),(.65,2.34,1.17),8)
        box((x*1.068,-6.89+j*2.39,4.32),(.11,1.71,.27),2)
    for y in (-6.77,-4.64,-2.61):
        box((side*5.08,y,1.95),(.33,2.09,3.12),3)
    for i in range(4):
        x=side*(5.1+i*.89)
        box((x,-4.9-i*.69,0.),(1.,6.05-i*.79,.39),2 if i==3 else 3)
    for r,m,a,b in [(1.37,1,-10.,-9.52),(1.49,2,-9.54,-9.24),(1.4,8,-9.26,-3.12),(1.44,2,-3.17,-2.42),(1.,1,-10.07,-9.99),(.91,5,-10.09,-10.07)]:
        lathe((side*6.79,0,1.64),[(a,r),(b,r)],m,32,(0,1,0))
    lathe((side*6.79,0,1.64),[(-2.51,1.4),(-1.,1.15),(.39,.42),(.76,.11)],8,32,(0,1,0))
    for j in range(6): lathe((side*6.79,0,1.64),[(-8.98+j*.38,1.447),(-8.83+j*.38,1.447)],3,32,(0,1,0))
    for y in (4.,-5.8):
        pipe((side*4.55,y,-.6),(side*4.86,y,-4.41),.241,3)
        cyl((side*4.86,y,0),.71,-4.56,-4.34,1)
        dz=-2.62 if y<0 else 0.
        lathe((side*3.,y,dz),[(-1.64,.82),(-1.14,.47),(-.64,.67)],1)
        cyl((side*3.,y,0),.68,dz-1.66,dz-1.61,5)
    for y in (-2.,-5.):
        box((side*5.53,y,.12),(.23,1.64,1.32),1)
        for k in (-1,1): box((side*5.68,y+k*.78,.12),(.11,.11,1.28),2)
        for k in range(6): box((side*5.66,y-.59+k*.236,.12),(.08,.15,1.09),3)
bay.split_floor(10.42,14.62,-.52,.84,9)
bay.armour()
for z in (4.38,.08):
    box((0,6.53,z),(10.26,.34,.92),1)
    box((0,6.74,z),(9.82,.11,.17),2)
    for sign in (-1,1): box((sign*4.1,6.83,z),(1.21,.13,.115),11)
box((0,-8.29,1.96),(10.3,1.,5.54),1)
for x in [-3.6,0,3.6]:
    lathe((x,0,1.93),[(-10.32,1.55),(-9.85,1.48),(-9.36,1.1),(-8.72,1.42)],3,32,(0,1,0))
    for r,m,a in [(1.38,1,-10.34),(1.16,5,-10.38),(.93,7,-10.4),(.45,11,-10.43)]:
        lathe((x,0,1.93),[(a,r),(a+.04,r)],m,32,(0,1,0))
# Layered thermal shield under the bow, thrust vanes and lifting surfaces.
def fin(points,z,h,m):
    idx=len(V)
    n=len(points)
    for dz in (-h*.5,h*.5):
        for x,y in points: V.append(Vector((x,y,z+dz)))
    face([idx+i for i in reversed(range(n))],m)
    face([idx+n+i for i in range(n)],m)
    for j in range(n):
        k=(j+1)%n
        face([idx+j,idx+k,idx+n+k,idx+n+j],m)

for side in (-1,1):
    def mirror(coords):
        result=[(side*x,y) for x,y in coords]
        return result if side>0 else result[::-1]
    fin(mirror([(4.7,-8.),(11.57,-9.),(11.64,-7.7),(4.71,2.7)]),.37,.38,8)
    fin(mirror([(6.,-.27),(11.64,-7.75),(11.57,-6.67),(6.,.32)]),.41,.2,2)
    fin(mirror([(8.36,-7.96),(11.62,-8.22),(11.64,-7.7),(8.36,-3.04)]),.6,.062,9)
    for j in range(3):
        box((side*(8.4+j*.81),-7.86,.68),(.29,.64,.071),2)
    pipe((side*11.49,-8.95,.59),(side*11.49,-6.8,.59),.13,3)
    pipe((side*11.49,-8.95,.59),(side*11.49,-8.61,.59),.135,5)
    for x in [2.91,4.41]:
        lathe((side*x,0,5.32),[(-8.95,.41),(-7.69,.61),(1.98,.61),(5.7,.35),(7.13,.052)],9,20,(0,1,0))
        for y in [-7,-6.6,-6.2,1.56,1.89]:
            lathe((side*x,0,5.32),[(y,.635),(y+.17,.635)],3 if y<0 else 2,20,(0,1,0))
        lathe((side*x,0,5.32),[(-9.,.35),(-8.9,.35)],5,20,(0,1,0))
    for j in range(3):
        box((side*3.67,-4.64+j*2.39,5.59),(.76,2.3,.28),1)
        for k in range(8):
            box((side*3.67,-5.56+j*2.39+k*.263,5.79),(.63,.13,.14),3)
    for y in [-5.62,-3.39,-1.16]:
        box((side*5.56,-y,.14),(.32,1.91,1.17),1)
        box((side*5.75,-y,.14),(.12,1.75,1.),3)
        for k in (-1,1):
            box((side*5.84,-y+k*.81,.14),(.12,.068,1.01),2)
        if side<0:
            for j in range(5): box((side*5.839,-y-.46+j*.23,.13),(.054,.11,.2),10)
    for k in range(2):
        oblong((side*(2.03+k*.19),-7.77,5.48),(side*(2.03+k*.19),.26,5.48),.064,3 if k else 1)
for z,r,m in [(-.72,1.,1),(-.38,.98,3),(-.12,.93,8),(.07,.89,2)]:
    fin([(-5.3*r,5.88),(5.3*r,5.88),(4.65*r,8.65*r),(1.85*r,11.67*r),(-1.85*r,11.67*r),(-4.65*r,8.65*r)],z,.34,m)
lathe((0,0,5.01),[(1.36,.146),(2.87,.579),(4.8,.542),(7.6,.026)],8,24,(0,1,0))
for i in range(4):
    lathe((0,0,5.01),[(2.92+i*.19,.609),(2.999+i*.19,.609)],2,24,(0,1,0))
for side in (-1,1):
    points=[(-9.24,2.8),(-9.24,6.83),(-8.61,6.83),(-4.12,2.8)]
    idx=len(V)
    for d in (-.11,.11):
        for y,z in points: V.append(Vector((side*6.79+d,y,z)))
    for f in [[0,1,2,3],[7,6,5,4],[0,4,5,1],[1,5,6,2],[2,6,7,3],[0,3,7,4]]:
        face([idx+i for i in f],2)
    pipe((side*6.79,-9.3,6.82),(side*6.79,-8.68,6.82),.091,6)
finish("Hull",.022)
# Jagged, smoothed base rocks with two scales of erosion.
noise.seed_set(362)
for j in range(4):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4,radius=1)
    obj=bpy.context.object
    obj.name="Stone"+str(j)
    for v in obj.data.vertices:
        p=v.co.copy()
        q=p+Vector((j*7,0,0))
        v.co=p*(.92+.19*noise.fractal(q*2.,.76,2.,4)+.097*noise.noise(q*9.))
        v.co.y*=.79+j*.073
    obj.data.update()
bpy.ops.export_scene.gltf(filepath=str(root/'assets/expedition/courier.glb'),export_format='GLB',export_yup=True,export_materials='EXPORT')
for key,pos in [('Shutter',(3.91,-2.6,0)),('StickL',(-1.161,4.207,.932)),('StickR',(1.161,4.207,.932)),('Grab',(8.241,5.17,4.59)),('Reel',(3.788,-4.68,1.16)),('Pump',(-3.59,-6.28,1.58)),('Lid',(-3.59,-2.74,1.58)),('Breaker',(-3.65,-2.74,1.54)),('Valve',(-3.59,-6.28,1.56)),('Clip',(3.39,-4.68,1.07)),('Seat',(7.55,4.7,4.1)),('BurnKey',(7.151,5.072,5.144)),('TrimKey',(7.949,5.072,5.144)),('Canopy',(7.55,4.7,4.1)),('Vacuum',(3.91,-2.6,.33)), ('Mouse',(-3.47,1.195,.901)), ('Tug',(7.55,4.7,4.1)), ('Arm',(3.91,-2.98,1.65)), ('Leg',(3.91,-2.76,1.066)), ('Driver',(3.43,-2.7,.58)), ('Socket',(3.43,-2.27,.58))]:
    bpy.data.objects[key].location=pos
bpy.data.objects['Mouse'].rotation_euler.z=pi/2
for i in range(4): bpy.data.objects['Stone'+str(i)].location=(17,i*3,0)
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_suffix('.blend')),compress=True)
