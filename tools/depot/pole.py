"""Blender 5.2. Expedition payload; coordinates in metres, Y up."""
from pathlib import Path
import sys
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parents[1]/'visuals'))
from forge import *
out=root/'assets/depot'
ivory=(.85,.78,.62,.34,.3)
paint=(.017,.122,.153,.54,.32)
amber=(.96,.28,.025,.44,.28)
mint=(.08,.94,.78,1.9,.26)
# Shock frame. Recessed double skids, corner tie-downs and coiled dampers.
for s in both:
    y=s*.253
    box((0,y,0),(.68,.077,.49),paint,.033)
    box((0,s*.293,0),(.595,.045,.466),ivory,.021)
    box((0,s*.317,0),(.303,.019,.296),ink,.008)
    cyl(0,s*.33,0,.135,.015,iron,24)
    cyl(0,s*.34,0,.098,.014,amber,12)
    cyl(0,s*.347,0,.078,.01,glass,24)
    for k in range(8):
        t=k*pi/4
        rod((.029*cos(t),s*.354,.029*sin(t)),(.065*cos(t),s*.354,.065*sin(t)),.006,mint,6)
    for a in both:
        x=a*.277
        box((x,s*.306,0),(.094,.057,.52),rubber,.019)
        for k in range(7):
            box((x,s*.334,-.193+.064*k),(.081,.012,.026),iron,.003)
        for b in both:
            z=b*.218
            box((x,y,z),(.149,.135,.143),amber,.032)
            box((x,s*.255,b*.289),(.093,.087,.014),ink,.006)
            rod((x,s*.255,b*.297),(x,s*.255,b*.309),.023,bare,8)
            rod((x,s*.255,b*.309),(x,s*.255,b*.311),.012,ink,6)
            rod((x,s*.184,z),(x,s*.115,z),.039,iron,10)
            box((a*.173,y,b*.251),(.043,.061,.024),brass,.012)
    for b in both:
        box((0,y,b*.246),(.277,.06,.021),ink,.009)
        for j in range(13):
            box((-.118+j*.0197,y,b*.26),(.009,.032,.006),bare,.001,.32,'Z')
for s in both:
    x=s*.276
    box((x,0,0),(.067,.424,.289),ivory,.021)
    box((s*.311,0,0),(.021,.248,.199),glass,.009)
    for b in both:
        z=b*.215
        rod((x,-.21,z),(x,.21,z),.018,bare,12)
        for k in range(12): cyl(x,-.116+.021*k,z,.028,.011,brass if k%3 else ink,12)
        rod((s*.297,0,b*.128),(s*.356,0,b*.128),.022,orange,10)
    rod((s*.355,0,-.135),(s*.355,0,.135),.021,rubber,12)
    for k in range(7):
        box((s*.323,.061+.012*k,0),(.012,.006,.173),iron)
    rod((s*.237,0,0),(s*.179,0,0),.044,iron,14)
    for j in [-1,1]:
        for b in both:
            rod((x,j*.205,b*.215),(s*.155,j*.248,b*.208),.016,bare)
finish("Cradle")

# Offset gimbals with independently animated axles.
def hoop(r,w,d,n,mat):
    for i in range(n):
        t=i*tau/n
        box((r*cos(t),r*sin(t),0),(w,tau*r/n*1.04,d),mat,.002,t,'Z')
for i,r in enumerate([.188,.146]):
    hoop(r,.025,.042,40,brass if i else iron)
    hoop(r+.012,.007,.018,40,ivory if i else amber)
    for k in range(16):
        t=k*tau/16
        for sign in both:
            box((r*cos(t),r*sin(t),sign*.022),(.016,.022 if k%4 else .042,.004),mint if k%4==0 else bare,.001,t,'Z')
    if not i:
        for sign in both: cyl(0,sign*.166,0,.017,.041,amber,10)
    finish(["Gimbal","Orbit"][i])
# Segmented luminous polar crystal.
loft([[(r*cos(j*tau/7+a),y,r*sin(j*tau/7+a)) for j in range(7)]
      for y,r,a in [(-.12,.005,.0),(-.052,.065,.09),(.026,.078,.36),(.078,.039,.41),(.122,.003,.6)]],mint)
for k in range(7):
    a=tau*k/7
    rod((.085*cos(a),-.02,.085*sin(a)),(.085*cos(a),.024,.085*sin(a)),.009,led,5)
finish("Seed")
for b in both:
    for s in both:
        for k in range(6):
            box((s*(.035+.045*k),b*.299,.241),(.033,.014,.006),mint)
finish("Sensors")
bpy.ops.export_scene.gltf(filepath=str(out/'pole.glb'),export_format='GLB',export_yup=True,export_vertex_color='ACTIVE',export_materials='EXPORT')
bpy.data.objects['Orbit'].rotation_euler.y=.6
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D': area.spaces.active.shading.color_type='VERTEX'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('pole.blend')),compress=True)
