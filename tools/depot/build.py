"""Borea relay stations and service gear, Godot Y up. Blender 5.2."""
from pathlib import Path
import sys
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parents[1]/"visuals"))
from forge import *
out=root/'assets/depot'
out.mkdir(exist_ok=True)
marine=(.026,.111,.145,.49,.375)
jade=(.029,.37,.325,.31,.37)
ivory=(.856,.76,.53,.28,.52)
ember=(1,.265,.022,.32,.366)
lamp=(1,.54,.11,2.1,.18)
aqua=(.048,.91,.77,1.8,.22)
# Walk-through pressure shelter, service counter at rear, open truss roof.
box((0,-.3,-3.7),(12.48,.6,9.4),ink,.06)
box((0,-.055,-3.7),(12.46,.11,9.39),iron,.035)
for j in range(12):
    z=.52-j*.74
    box((0,.004,z),(12.3,.014,.714),marine if j%3 else iron)
for x in (-5.93,5.93):
    box((x,2.2,-4),(.34,4.4,8.2),marine,.065)
    for k in range(5):
        z=-.87-1.59*k
        box((x,2.31,z),(.39,2.82,1.36),ink,.083)
        box((x,2.46,z),(.412,2.07,1.17),glass,.074)
        box((x,1.49,z),(.451,.09,1.28),orange,.02)
        box((x,2.48,z),(.438,.085,1.2),iron)
    for z in [0,-4,-8]:
        box((x,2.29,z),(.64,4.65,.53),orange,.092)
        for y in [.24,3.98]:
            box((x,y,z),(.738,.45,.69),iron,.05)
        for y in [.61,3.58]:
            box((x,y,z),(.663,.09,.59),bone,.016)
    box((x,2.13,.296),(.152,2.36,.063),light,.025)
box((0,2.28,-8.04),(12.15,4.56,.29),marine,.04)
box((0,1.01,-7.85),(11.8,.18,.11),orange)
box((0,4.68,-3.33),(12.89,.44,10.43),ink,.09)
box((0,4.91,-3.33),(12.68,.125,10.26),bone,.056)
for j in range(-9,10):
    box((.645*j,4.427,-3.34),(.149,.113,10.2),iron)
for z in [1.71,-3.3,-7.7]:
    box((0,4.32,z),(12.67,.24,.21),marine,.045)
    for x in [-3.6,0,3.6]:
        box((x,4.177,z),(2.3,.052,.13),light,.02)
for s in both:
    rod((s*5.94,3.06,0),(s*4.3,4.47,0),.15,iron,8)
    rod((s*5.94,3.06,0),(s*5.94,4.47,1.63),.113,brass,8)
    box((s*4.64,4.94,1.81),(3.48,.88,.36),orange,.077)
    for k in range(6):
        box((s*(3.28+k*.46),4.94,2.007),(.133,.58,.04),ink,.01,-s*.44,'Z')
box((0,5.02,1.843),(6.09,1.27,.418),marine,.12)
box((0,4.403,2.057),(5.73,.038,.045),aqua)
for x in [-4.6,4.6]:
    box((x,5.24,-3.67),(2.12,.64,3.43),iron,.102)
    for j in range(7):
        box((x-.78+j*.26,5.24,-1.94),(.145,.39,.069),ink)
    cyl(x,5.84,-4,.42,1.26,ink)
    cyl(x,6.45,-4,.535,.147,orange)
    cyl(x,6.54,-4,.36,.065,rubber)
cyl(-5.43,6.69,.2,.042,3.45,bare)
cyl(-5.43,8.462,.2,.092,.182,lamp)
for y in [6.9,7.4,7.9]:
    rod((-6.19,y,.2),(-4.67,y,.2),.034,bare)
# Counter, scanner, register, bins of hardware and vitrines
box((0,.525,-5.27),(7.15,1.05,1.01),marine,.086)
box((0,1.08,-5.27),(7.43,.134,1.19),bare,.05)
box((0,.912,-4.75),(6.97,.057,.058),lamp)
for x in [-2.49,0,2.49]:
    box((x,.485,-4.734),(2.06,.525,.064),ink,.031)
box((1.91,1.29,-5.2),(.26,.32,.27),iron,.045)
box((1.91,1.66,-5.2),(1.2,.72,.126),ink,.05,-.2)
box((1.91,1.66,-5.111),(1.07,.59,.051),glass,.013,-.2)
for j in range(5):
    box((1.75,1.47+.086*j,-5.023-.017*j),(.621-j*.061,.034,.023),aqua if j%2 else led)
for s in both:
    x=s*4.64
    for p in both:
        box((x+p*.866,1.95,-7.34),(.105,3.86,.877),iron,.011)
    for j in range(5):
        y=.27+j*.709
        box((x,y,-7.34),(1.798,.105,1.),bare)
        for k in range(3):
            box((x-.55+.55*k,y+.294,-7.27),(.495,.471,.7),[orange,jade,brass,marine,bone][(j+k)%5],.043)
            box((x-.55+.55*k,y+.341,-6.904),(.224,.125,.043),ink,.012)
    for k in range(3):
        box((s*5.28,.355,-1.3-k*.94),(.87,.71,.83),iron,.062)
        box((s*5.28,.69,-1.3-k*.94),(.9,.092,.874),ember,.024)
box((0,3.35,-7.76),(5.78,1.11,.162),ink,.054)
for j in range(3):
    box((0,1.34+.188*j,-7.72),(5.82,.065,.09),brass)
finish('Hall')

# Separate weigh cage with open front and twin pneumatic posts.
box((8.37,-.3,-2.16),(4.5,.6,6.32),iron,.05)
box((8.37,.004,-2.25),(4.28,.016,5.85),ink)
for x in [6.42,10.33]:
    for z in [.26,-4.9]:
        box((x,2.18,z),(.28,4.36,.27),orange,.037)
        for y in [.34,3.59]:
            box((x,y,z),(.4,.42,.414),iron,.04)
    for j in range(10):
        cyl(x,1.85,-.24-.481*j,.042,3.72,iron,8)
    for y in [.32,1.35,3.47]:
        box((x,y,-2.31),(.143,.118,5.3),bare)
box((8.37,2.,-4.994),(4.17,4.,.247),marine,.062)
box((8.37,4.29,-2.34),(4.55,.29,5.85),ink,.051)
box((8.37,3.756,.284),(4.16,.85,.247),ink,.051)
for j in range(14):
    box((6.69+.253*j,.022,.21),(.123,.023,.55),gold,0,.46,'Y')
for j in range(12):
    box((8.37,.023,-.399-j*.34),(3.41,.035,.311),iron)
for s in both:
    box((8.37+s*1.72,.05,-2.31),(.054,.034,4.51),lamp)
    box((8.37+s*1.746,2.09,.274),(.095,1.92,.1),lamp)
finish('Bay')

# Armoured vending automaton, frosted visor, piston arms.
cyl(0,.84,0,.286,1.68,ink)
cyl(0,1.37,0,.504,.81,orange,12,.62)
for y in [1.19,1.62]:
    cyl(0,y,0,.631,.078,iron,16)
box((0,2.155,0),(1.024,.78,.797),ivory,.153)
box((0,2.199,.355),(.911,.375,.182),ink,.083)
for s in both:
    box((s*.19,2.21,.456),(.076,.153,.028),aqua,.012)
    rod((s*.5,1.698,0),(s*.769,1.36,.37),.112,iron,12)
    rod((s*.769,1.36,.37),(s*.61,1.33,1.03),.145,orange)
    box((s*.59,1.309,1.015),(.29,.284,.221),ink,.056)
    for j in range(3): box((s*.59-.1+j*.1,1.274,1.15),(.074,.21,.091),bare,.024)
box((0,2.61,.108),(1.12,.157,1.038),marine,.062)
box((0,2.545,.449),(1.22,.053,.44),orange,.021)
finish('Clerk')

# Bolted anti-slip approach deck, optional high-altitude guard rail.
box((0,0,0),(16.53,.20,2.74),marine,.037)
for j in range(13):
    z=-1.24+.205*j
    for x in [-5.98,-1.92,2.14,6.20]:
        box((x,.104,z),(4.03,.024,.17),iron,.009)
        for k in range(3): box((x-1.32+1.32*k,.122,z),(1.15,.016,.026),bare)
for x in [-8.,3.86,8.0]:
    box((x,.138,0),(.108,.025,2.64),orange)
    for z in [-1,0,1]: cyl(x,.162,z,.039,.034,ink,8)
finish("Ramp")
for z in [.54,1.72,2.82,3.63]:
    y=-.172*max(0,z-1)
    rod((0,y,z),(0,y+1.07,z),.055,iron)
    rod((0,y+.87,z),(0,y+.99,z),.062,ivory)
for h in [.49,1.07]:
    rod((0,h,.54),(0,h-.45,3.63),.066,orange)
finish("Rail")
# Pivoted pneumatic service arm
box((0,0,0),(.42,.33,.23),orange,.079)
for x in [-.15,-.05,.05,.15]: box((x,.265,0),(.091,.33,.146),ivory,.043)
box((-.23,.04,.06),(.127,.237,.16),ivory,.04,-.48,'Z')
finish("Palm")
# Forged salvage, each piece is a single draw.
for k in range(3):
    box((0,.054+.063*k,0),(.568,.078,.241),bare,.019,(-.31+k*.28),'Y')
for x in [-.17,.169]:
    box((x,.135,0),(.043,.261,.387),orange,.013)
rod((-.29,.256,.025),(.248,.256,.025),.045,brass,10)
finish('Salvage')

# Snowmobile with deep runners, caterpillar, suspension and low smoke screen.
box((0,.312,.563),(.59,.452,1.61),rubber,.114)
for j in range(13):
    for y in [.095,.506]:
        box((0,y,-.178+j*.126),(.653,.057,.055),iron,.011)
for s in both:
    for j in range(4):
        z=.001+j*.391
        rod((s*.273,.304,z),(s*.343,.304,z),.193,ink,16)
        rod((s*.343,.304,z),(s*.358,.304,z),.132,bare,12)
        rod((s*.358,.304,z),(s*.375,.304,z),.055,orange,10)
    x=s*.511
    box((x,.062,-.913),(.164,.093,1.575),marine,.041)
    box((x,.14,-1.76),(.16,.089,.37),orange,.031,.51)
    for z in [-1.34,-.51]:
        rod((x,.119,-.94),(s*.32,.478,z),.044,bare)
    rod((x,.144,-.94),(s*.393,.69,-.94),.062,ink)
    for j in range(7): cyl(s*(.464-.007*j),.34+.045*j,-.94,.081,.017,brass,10)
    box((s*.412,.502,.45),(.27,.094,1.45),iron,.03)
    for k in range(9): box((s*.451,.556,-.12+k*.14),(.154,.021,.054),ink)
box((0,.635,-.558),(.9,.526,1.83),ember,.146)
box((0,.85,-.791),(.792,.375,1.06),marine,.116)
for x in [-.25,.25]:
    box((x,.717,-1.475),(.24,.112,.066),led,.024)
    for j in range(5): box((x,.958,-1.122+j*.131),(.176,.143,.044),iron,.014,.41)
box((0,.721,.567),(.585,.284,1.246),rubber,.102)
box((0,.68,1.21),(.674,.213,.16),iron,.048)
box((0,.7,1.3),(.441,.088,.049),lamp,.018)
box((0,1.095,-.69),(.696,.436,.059),glass,.026,.434)
rod((0,.68,-.286),(0,1.16,-.107),.05,iron)
rod((-.45,1.16,-.107),(.45,1.16,-.107),.032,bare)
for s in both: rod((s*.275,1.16,-.107),(s*.504,1.16,-.107),.053,rubber)
finish('Sled')
# Tools and work orders
rod((0,.086,0),(0,1.54,0),.027,brass)
box((0,.196,0),(.61,.097,.171),orange,.033)
for j in range(17): box((-.267+.033*j,.087,0),(.028,.155,.132),ink if j%2 else iron)
finish('Broom')
for i in range(15):
    box((rng.uniform(-.42,.42),.023,rng.uniform(-.28,.28)),(.127,.045,.086),[rust,ivory,brass][i%3],.019,rng.random()*tau,'Y')
finish('Litter')
box((0,.21,0),(.719,.42,.48),ember,.042)
box((0,.408,0),(.73,.068,.51),marine,.022)
for s in both: box((s*.22,.217,0),(.066,.459,.55),iron,.016)
finish('Kit')
cyl(0,.312,0,.244,.63,marine,14)
for y in [.046,.34,.61]: cyl(0,y,0,.259,.062,brass,14)
cyl(0,.693,0,.148,.14,aqua)
finish('Cell')
bpy.ops.export_scene.gltf(filepath=str(out/'outpost.glb'),export_format='GLB',export_yup=True,export_vertex_color='ACTIVE',export_materials='EXPORT')
for i,obj in enumerate(bpy.context.scene.objects): obj.location=(0,0,0) if i<2 else ((i-2)*3-6,-6,0)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D': area.spaces.active.shading.color_type='VERTEX'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('outpost.blend')),compress=True)
