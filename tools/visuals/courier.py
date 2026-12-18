"""Blender 5.2. Positive Y points forward, Z up. Cabin floor is Z=0."""
from pathlib import Path
import sys, random
sys.path.insert(0,str(Path(__file__).parent))
from rocket_parts import *
from mathutils import noise
mats.extend([material("Ivory",(.58,.65,.69),.38,.33),
             material("Blue steel",(.055,.105,.156),.51,.39),
             material("Rubber",(.008,.011,.022),.05,.74),
             material("Frost",(.69,.94,1.),.08,.32,4.2),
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
box((0,-.8,-.25),(10.1,14.4,.42),1)
box((0,-.8,4.58),(10.1,14.4,.36),9)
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
    for i in range(6):
        y=-6.66+i*2.35
        box((x*.75,y,4.28),(2.19,2.25,.25),8)
        box((x*.53,y,4.32),(.43,2.28,.21),1)
        box((x*.53,y,4.20),(.118,1.92,.053),11)
    for j in range(3):
        oblong((side*(3.25+j*.26),-7.8,4.),(side*(3.25+j*.26),6.,4.),.089,3 if j!=1 else 2)
    for j in range(8):
        y=j*1.7-6.75
        box((3.53*side,y,3.99),(1.2,.115,.3),1)
        box((side*4.57,y,.3),(.46,1.68,.56),9)
        box((side*4.28,y,.17),(.07,1.49,.065),5)
    box((side*4.77,-4.66,1.48),(.18,1.95,2.94),1)
for z in (.32,4.16):
    box((0,6.32,z),(10.06,.36,.67),8)
    box((0,6.12,z), (9.83,.08,.23),1)
for x in (-3.38,3.38):
    pipe((x,6.19,.47),(x*.76,6.19,4.21),.132,1,10)
    pipe((x,6.17,.47),(x*.76,6.17,4.21),.077,8,10)
for j in range(7):
    box((0,-6.8+j*1.99,4.29),(4.55,1.925,.22),9)
    for x in (-1.9,1.9): box((x,-6.8+j*1.99,4.135),(.4,1.6,.09),1)
for side in (-1,1):
    for j in range(9):
        x=side*4.58
        box((x,j*1.48-6.91,.54),(.56,1.41,.11),3)
finish("Cabin",.018)
# Removable floor grilles, lift handles and illuminated service lines.
for i in range(8):
    for j in range(12):
        x,y=(i-3.5)*1.18,(j-5.5)*1.18-.8
        box((x,y,-.041),(1.165,1.165,.085),9 if i in (0,3,4,7) else 3)
        box((x,y,.005),(1.088,1.088,.018),1 if i in (0,7) else 9)
        if i in (0,7):
            for k in range(7): box((x,y-.45+k*.15,.021),(.81,.057,.015),3)
        else:
            for a in (-1,1): box((x+a*.45,y,.021),(.061,.32,.015),1)
            for a in (-1,1): box((x+.38*a,y-.445,.021),(.044,.045,.014),4)
for side in (-1,1):
    for j in range(12):
        y=-7.26+j*1.18
        box((side*1.19,y,.023),(.112,1.12,.032),2)
        box((side*1.19,y,.042),(.038,.52,.011),6 if j%3==0 else 10)
finish("Tread")
# Pilot controls, recessed radar, dual linked sticks.
box((0,5.31,.45),(4.96,1.47,.86),1)
box((0,5.27,.85),(5.16,1.56,.19),8)
box((0,4.66,1.018),(2.53,.39,.938),1)
for sign in (-1,1):
    box((sign*1.22,4.431,1.02),(.065,.044,.86),2)
    box((sign*1.73,4.58,1.03),(.78,.32,.62),9)
    for j in range(4):
        for k in range(4):
            box((sign*(1.46+k*.164),4.388,.839+j*.115),(.126,.066,.074),[1,5,2,6,3,1,1][(j+2*k)%7])
    pipe((sign*1.29,4.31,.63),(sign*1.29,3.98,.96),.061,3)
    pipe((sign*1.29,3.98,.96),(sign*1.29,4.02,1.31),.094,1)
    pipe((sign*1.29,4.02,1.31),(sign*1.29,4.02,1.35),.087,6)
    for y in (4.72,5.02,5.32):
        box((sign*2.24,y,1.),(.35,.15,.1),3)
        for j in range(3): box((sign*(2.115+j*.12),y,1.066),(.055,.074,.04),5)
finish("Helm",.016)
# Waybill terminal. Clear corridor along its right edge.
box((-2.22,.56,.18),(2.55,.94,.33),1)
box((-2.22,.56,.63),(2.27,.54,.88),8)
box((-2.22,.44,1.55),(2.76,.36,1.49),1)
for side in (-1,1):
    box((-2.22+side*1.355,.35,1.54),(.115,.36,1.58),2)
    box((-2.22+side*1.355,.152,1.52),(.044,.05,.79),6)
box((-2.22,.133,.82),(2.69,.62,.146),9)
for j in range(17):
    box((-3.40+j*.147,-.02,.92),(.12,.133,.061),[3,3,1,3,5,1,6][j%7])
finish("Dispatch",.022)
# Airlock, safety reels, lockers and vacuum pack.
for y in (-3.75,-5.56):
    box((4.59,y,1.52),(.42,.23,3.),2)
    box((4.35,y,1.56),(.08,.063,2.4),6)
for i in range(7):
    box((4.54,-4.66,.25+i*.415),(.34,1.64,.38),3)
    box((4.34,-4.66,.25+i*.415),(.062,1.46,.08),1)
for y in (-2.67,-6.76):
    for j in range(4):
        box((-4.44,y,.5+j*.84),(.62,1.68,.78),8)
        box((-4.11,y,.5+j*.84),(.08,1.52,.62),3)
        box((-4.04,y,.52+j*.84),(.075,.58,.12),1)
        box((-4.04,y+.57,.52+j*.84),(.06,.06,.24),5)
for x in (-3.42,-1.15,1.15,3.42):
    box((x,-7.59,1.94),(2.12,.36,3.55),8)
    for i in range(7):
        box((x,-7.38,.58+i*.46),(1.92,.1,.38),1)
        box((x-.41,-7.31,.58+i*.46),(.65,.04,.05),3)
        box((x+.73,-7.31,.58+i*.46),(.13,.04,.07),6 if i%2 else 5)
for i in range(2):
    y=-2.6-i*2.08
    box((3.91,y,.17),(.9,1.77,.29),1)
    for side in (-1,1):
        oblong((4.,y+.81*side,.23),(4.,y+.81*side,2.36),.065,2)
box((4.12,-4.68,1.05),(.39,1.2,1.47),1)
for r,x,m in [(.48,4.,3),(.39,3.91,2),(.27,3.84,1),(.18,3.76,6)]:
    pipe((x,-4.68,1.),(x-.1,-4.68,1.),r,m,24)
finish("Service",.014)
for y in (-.26,.26):
    cyl((0,y,0),.188,.38,1.32,8)
    cyl((0,y,0),.195,.67,.91,2)
    pipe((0,y*1.72,1.38),(-.13,y*2.08,.72),.121,8,14)
    pipe((0,y*1.72,1.34),(-.056,y*1.86,1.19),.16,2)
box((0,0,1.24),(.48,.72,.68),8)
box((-.251,0,1.24),(.1,.45,.43),1)
for y in (-.12,.12): box((-.32,y,1.28),(.055,.078,.31),5)
lathe((0,0,0),[(1.54,.22),(1.65,.346),(1.96,.331),(2.083,.252),(2.13,.14)],8,24)
lathe((0,0,0),[(1.71,.355),(1.85,.373),(1.99,.334)],7,24)
cyl((0,0,0),.337,1.97,2.,5)
finish("Vacuum")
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
        pipe((side*3.69,y,-.6),(side*4.86,y,-2.03),.241,3)
        cyl((side*4.86,y,0),.71,-2.22,-1.96,1)
        lathe((side*3.,y,0),[(-1.64,.82),(-1.14,.47),(-.64,.67)],1)
        cyl((side*3.,y,0),.68,-1.66,-1.61,5)
    for y in (-2.,-5.):
        box((side*5.53,y,.12),(.23,1.64,1.32),1)
        for k in (-1,1): box((side*5.68,y+k*.78,.12),(.11,.11,1.28),2)
        for k in range(6): box((side*5.66,y-.59+k*.236,.12),(.08,.15,1.09),3)
box((0,-.8,-.52),(10.42,14.62,.84),9)
box((0,-.8,4.86),(10.25,14.48,.5),8)
for x in (-4.2,-1.41,1.41,4.2):
    box((x,-.8,5.17),(2.73,14.26,.22),9)
    for j in range(8):
        box((x,-6.95+j*1.74,5.32),(2.54,1.59,.18),8 if j not in (2,6) else 2)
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
        for j in range(5): box((side*5.839,-y-.46+j*.23,.13),(.054,.11,.2),10)
    for k in range(3):
        oblong((side*(1.4+k*.21),-7.77,5.59),(side*(1.4+k*.21),.26,5.59),.067,4 if k==1 else 3)
    for j in range(6):
        box((side*1.71,-7.3+j*1.39,5.61),(.89,.119,.19),1)
for z,r,m in [(-.72,1.,1),(-.38,.98,3),(-.12,.93,8),(.07,.89,2)]:
    fin([(-5.3*r,5.88),(5.3*r,5.88),(4.65*r,8.65*r),(1.85*r,11.67*r),(-1.85*r,11.67*r),(-4.65*r,8.65*r)],z,.34,m)
for j in range(3):
    box((0.,-7.+j*2.55,5.53),(2.44,2.41,.42),8)
    box((0.,-7.+j*2.55,5.76),(2.28,2.18,.15),3)
    for k in range(6): box((0.,-7.89+j*2.55+k*.35,5.91),(1.94,.18,.19),1)
lathe((0,0,5.01),[(-.8,1.25),(1.11,1.32),(4.8,.67),(7.6,.026)],8,24,(0,1,0))
for i in range(4):
    lathe((0,0,5.01),[(.11+i*.25,1.34),(.23+i*.25,1.34)],2,24,(0,1,0))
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
bpy.data.objects['Vacuum'].location=(3.91,-2.6,0)
for i in range(4): bpy.data.objects['Stone'+str(i)].location=(17,i*3,0)
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_suffix('.blend')),compress=True)
