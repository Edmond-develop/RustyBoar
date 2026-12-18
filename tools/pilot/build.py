"""Blender 5.2, articulated armour in metres, Y up."""
from pathlib import Path
import sys
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parents[1]/"visuals"))
from forge import *

# UV.x above one marks enamel tinted in the player's colour.
enamel=(1,1,1,1.5,.34)
rim=(.34,.436,.49,.79,.325)
bronze=(.52,.205,.048,.69,.32)
def hull(rows,m,n=24):
    loft([[(w*cos(t*tau/n),y,d*sin(t*tau/n)) for t in range(n)] for y,w,d in rows],m)

def plate(points,z,d,m):
    loft([[(x,y,h) for x,y in points] for h in (z,z-d)],m)

def bezel(y,z,r,width,m,n=48):
    k=min(.0025,width*.27)
    rings=[[vertex((cos(i*tau/n)*a,y+sin(i*tau/n)*a,z+h)) for i in range(n)]
           for a,h in [(r,.021),(r,k),(r-k,0),(r-width+k,0),(r-width,k),(r-width,.021)]]
    for a,b in zip(rings,rings[1:]+rings[:1]):
        for i in range(n):
            face([a[i-1],a[i],b[i],b[i-1]],m)

def stud(x,y,z,r=.007):
    rod((x,y,z),(x,y,z-.004),r,rim,10)
    rod((x,y,z-.004),(x,y,z-.005),r*.55,ink,6)

hull([(.008,.144,.103),(.177,.171,.12),(.28,.199,.13),(.44,.209,.118),(.486,.135,.105)],rubber)
for j in range(5):
    y=.025+j*.028
    w=.158+j*.009
    hull([(y,w-.008,.119),(y+.006,w,.128),(y+.019,w,.128),(y+.024,w-.008,.119)],iron)
hull([(.153,.192,.13),(.173,.218,.14),(.323,.247,.152),(.401,.263,.148),(.442,.237,.136),(.477,.165,.102)],enamel)
hull([(.145,.185,.126),(.152,.203,.142),(.17,.218,.149),(.175,.217,.14)],rim)
for s in both:
    rod((s*.19,.407,0),(s*.342,.407,0),.076,iron,14,.061)
    for j in range(4):
        x=s*(.247+.019*j)
        rod((x,.407,0),(x+s*.008,.407,0),.079-j*.003,bronze if j==2 else rubber,14)
    # Splayed scales with a recessed underlayer and polished lip.
    for scale,z,m in [(1.05,-.092,ink),(1,-.143,rim),(.935,-.151,enamel)]:
        plate([(s*(.154+(x-.154)*scale),.312+(y-.312)*scale)
               for x,y in [(.041,.431),(.198,.438),(.25,.39),(.223,.278),(.154,.19),(.072,.183),(.09,.273)]],z,.055 if m==ink else .012,m)
    for j in range(5):
        box((s*(.173+j*.005),.278+j*.017,-.167),(.063,.012,.009),ink,.002,s*.24,'Z')
        box((s*(.173+j*.005),.28+j*.017,-.173),(.058,.003,.004),bare,0,s*.24,'Z')
    for x,y in [(.213,.394),(.135,.23),(.123,.405)]: stud(s*x,y,-.165)
    box((s*.164,.389,-.167),(.046,.016,.005),bone,0,s*.11,'Z')
    for j in range(3):
        box((s*(.163+j*.013),.212+j*.014,-.165),(.009,.02,.004),bone,0,s*.44,'Z')
    for j in range(2):
        x=s*(.125+j*.019)
        for a,b in [((x,.26,-.161),(x,.16,-.145)),((x,.16,-.145),(s*.083,.094+j*.018,-.118))]:
            rod(a,b,.007,bronze if j==0 else rubber,8)
    box((s*.137,.175,-.144),(.045,.018,.023),iron,.005)
    for j in range(3):
        box((s*.225,.25+j*.049,.017),(.03,.025,.123),iron,.009)
Y=.308
rod((0,Y,-.131),(0,Y,-.172),.128,ink,12,.119)
for z,r,w,m in [(-.174,.116,.016,rim),(-.178,.103,.015,bronze),(-.185,.095,.013,ink),(-.19,.084,.006,bare)]:
    bezel(Y,z,r,w,m)
for i in range(12):
    a=tau*i/12
    x,y=cos(a),sin(a)
    if i%2==0:
        box((.101*x,Y+.101*y,-.184),(.027,.024,.016),iron,.004,a,'Z')
        stud(.101*x,Y+.101*y,-.192,.0065)
    else:
        for j in range(-2,3):
            b=a+j*.054
            box((.109*cos(b),Y+.109*sin(b),-.175),(.009,.003,.003),bone if j==0 else ink,0,b,'Z')
finish('Breastplate')

hull([(-.243,.077,.077),(-.226,.09,.09),(-.061,.081,.081),(-.031,.066,.066)],enamel,18)
for y,r,m in [(-.221,.092,iron),(-.205,.091,bone),(-.058,.083,iron),(-.043,.08,bronze)]:
    cyl(0,y,0,r,.01,m,18)
for s in both:
    box((0,-.132,s*.083),(.084,.137,.018),iron,.008)
    box((0,-.13,s*.094),(.065,.115,.008),ink,.003)
    for j in range(6):
        box((0,-.176+.012*j,s*.1),(.049,.005,.006),rim,.001,.12,'Z')
    box((0,-.091,s*.1),(.041,.015,.005),bronze,.002)
    for j in both:
        rod((s*.049,-.224,j*.076),(s*.044,-.06,j*.071),.006,rubber,8)
finish('Gauntlet')
plate([(-.045,-.065),(.045,-.065),(.052,-.134),(.031,-.299),(-.031,-.299),(-.052,-.134)],-.071,.033,iron)
plate([(-.038,-.079),(.038,-.079),(.042,-.13),(.019,-.281),(-.019,-.281),(-.042,-.13)],-.103,.008,bone)
for s in both: stud(.03*s,-.102,-.111)
for i in range(4): box((0,-.16-.018*i,-.112),(.045-i*.005,.008,.003),ink,0,-.21,'Z')
for y,r in [(-.112,.093),(-.284,.08)]: cyl(0,y,0,r,.014,rubber,16)
finish('Greave')
for s in both:
    box((s*.115,0,.109),(.027,.372,.03),iron,.009)
    for y in [-.155,.155]:
        box((s*.115,y,.119),(.045,.047,.03),rim,.008)
        rod((s*.115,y,.132),(s*.115,y,.143),.012,bronze,8)
    for j in range(4): box((s*.081,-.047+.026*j,.118),(.041,.013,.024),rubber,.004)
    rod((s*.163,-.17,.063),(s*.163,.164,.063),.011,bronze)
    for y in [-.15,.0,.15]: cyl(s*.163,y,.063,.017,.024,rim,10)
box((0,-.16,.128),(.154,.061,.024),ink,.008)
for i in range(-4,5): box((i*.015,-.16,.142),(.007,.042,.006),brass,0,.31,'Z')
finish('Manifold')
bpy.ops.export_scene.gltf(filepath=str(root/'assets/pilot/shell.glb'),export_format='GLB',export_yup=True,export_vertex_color='ACTIVE',export_materials='EXPORT')
for i,obj in enumerate(bpy.context.scene.objects): obj.location=(i*.67,0,0)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D': area.spaces.active.shading.color_type='VERTEX'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('shell.blend')),compress=True)
