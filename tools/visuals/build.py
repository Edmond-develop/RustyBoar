"""Blender 5.2 --background --factory-startup --python tools/visuals/build.py
Build individual metre-scale props with one surface each. Coordinates are Y-up.
"""
import sys
from pathlib import Path
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parent))
from forge import *

def case(name,paint,trim):
    box((0,-.076,0),(.93,.815,.93),paint,.066)
    box((0,.318,0),(.955,.046,.955),rubber,.019)
    box((0,.411,0),(.985,.157,.985),paint,.047)
    box((0,-.445,0),(.98,.096,.98),ink,.027)
    box((0,.485,0),(.48,.015,.71),ink)
    for i in range(-2,3):
        box((0,.495,i*.137),(.385,.01,.063),iron)
    for s in both:
        box((s*.312,0,0),(.081,1,1),trim,.009)
        box((s*.312,0,0),(.026,1.004,1.004),ink)
        for t in both:
            box((s*.435,-.07,t*.435),(.097,.67,.097),iron,.024)
            box((s*.31,.287,t*.496),(.114,.205,.034),ink,.014)
            box((s*.31,.321,t*.514),(.079,.107,.026),bare,.008)
            box((s*.31,.293,t*.531),(.05,.024,.016),rubber)
            box((s*.473,-.094,t*.332),(.035,.48,.055),trim)
            for y in (-.32,.19):
                rod((s*.445,y,t*.479),(s*.445,y,t*.492),.019,bare,6)
        box((s*.47,.055,0),(.016,.274,.51),ink)
        rod((s*.49,.105,-.18),(s*.49,.105,.18),.029,bare)
        for t in both:
            box((s*.49,.063,t*.19),(.045,.133,.064),iron)
        box((0,.054,s*.469),(.3,.188,.014),bone)
        for j in range(13):
            box((j*.017-.1,.067,s*.48),(.004+(j*7%5)*.002,.097,.012),rubber)
        for x in (-.18,0,.18):
            box((x,-.263,s*.465),(.075,.19,.037),ink,.012)
    finish(name)
case("Cargo",gold,orange)
case("Freight",blue,bone)
case("Cache",teal,gold)
cyl(0,0,0,.343,.88,rust,32)
for s in both:
    cyl(0,.289*s,0,.346,.166,orange,32)
    for y in (.212,.368,.437):
        cyl(0,y*s,0,.355,.028,iron,32)
    cyl(0,.243*s,0,.349,.029,bone,32)
    cyl(0,.449*s,0,.322,.009,iron,32)
    cyl(s*.183,.463*s,0,.057,.032,brass,8)
    cyl(s*.183,.481*s,0,.033,.01,ink,8)
    box((0,0,s*.346),(.163,.19,.012),gold,.004,.785,'Z')
    box((0,.02,s*.358),(.033,.098,.012),ink)
    box((0,-.059,s*.358),(.032,.028,.012),ink)
finish("Drum")
cyl(0,-.085,0,.213,.945,orange,24)
for y in (-.55,-.34,.234,.385):
    cyl(0,y,0,.221,.042,iron,24)
cyl(0,.42,0,.21,.084,orange,24,.11)
cyl(0,.48,0,.079,.065,bare)
cyl(0,.531,0,.034,.061,brass,8)
cyl(0,.565,0,.087,.024,rust)
for k in both:
    rod((k*.157,.418,0),(k*.154,.59,0),.018,ink)
rod((-.154,.59,0),(.154,.59,0),.018,ink)
finish("Tank")

# Survey beacon with photovoltaic wing and work lamp.
cyl(0,.15,0,.38,.35,ink,12,.27)
cyl(0,1.66,0,.122,2.77,bare,12,.088)
for i in range(3):
    x,z=cos(i*tau/3),sin(i*tau/3)
    rod((x*.55,.014,z*.55),(0,1.25,0),.045,iron,8)
    cyl(x*.55,.03,z*.55,.107,.074,orange,8)
for y in (.38,.83,1.25,1.63,2.55,2.91):
    cyl(0,y,0,.149,.103,orange,12)
for i in range(4):
    x,z=cos(i*pi/2)*.24,sin(i*pi/2)*.24
    rod((x,3.056,z),(x,3.634,z),.018,ink,6)
for y in (3.053,3.64):
    cyl(0,y,0,.306,.075,ink,20)
    cyl(0,y+.021,0,.317,.018,brass,20)
cyl(0,3.74,0,.26,.154,orange,16,.061)
cyl(0,4.11,0,.014,.65,iron,8)
box((0,1.18,.169),(.422,.591,.207),orange,.051)
box((0,1.23,.281),(.315,.331,.033),ink,.013)
for i in range(4):
    box((-.092+i*.062,1.23,.306),(.032,.214,.018),led if i==0 else iron)
rod((0,2.65,0),(-.83,2.9,0),.048,iron)
box((-.73,2.91,0),(.96,.066,.661),bare,.015)
for i in range(8):
    for j in range(3):
        box((-1.13+i*.114,2.95,(j-1)*.208),(.106,.021,.198),glass)
rod((0,2.39,0),(.557,2.395,0),.051,iron)
box((.471,2.394,.076),(.59,.325,.206),ink,.053,.346)
box((.471,2.346,.188),(.495,.225,.027),bone,.012,.346)
for j in range(6):
    box((.261+j*.081,2.347,.21),(.052,.182,.026),gold,0,.346)
finish("Beacon")
# Tracked transporter. Cab faces +Z.
box((0,.763,0),(2.87,.815,4.87),iron,.17)
box((0,1.203,0),(3.54,.236,5.51),orange,.079)
box((0,1.765,-1.182),(2.933,1.04,2.77),rust,.126)
box((0,2.29,-1.182),(3.02,.155,2.79),bone,.053)
box((0,1.925,1.382),(2.72,1.404,2.44),orange,.128)
box((0,2.125,2.568),(2.489,.856,.124),ink,.06)
box((0,2.674,1.357),(2.891,.173,2.663),iron,.073)
box((0,2.763,1.35),(2.86,.125,2.581),white,.062)
box((0,1.417,2.656),(1.54,.412,.153),rubber,.041)
for i in range(-9,10):
    box((i*.075,1.421,2.741),(.024,.319,.03),iron)
for s in both:
    x=s*1.424
    # track loops
    box((x,.532,0),(.775,.969,5.21),rubber,.297)
    for i in range(-3,4):
        z=i*.706
        for a,b,r,m in [(.33,.405,.338,ink),(.406,.449,.264,iron),(.452,.481,.153,orange),(.482,.509,.087,bare)]:
            rod((x+s*a,.523,z),(x+s*b,.523,z),r,m,16)
    for z in range(-10,11):
        for y in (.057,1.014):
            box((x,y,z*.216),(.867,.108,.146),ink,.014)
    for t in both:
        for i in range(-3,4):
            a=i*pi/8
            box((x,.534+sin(a)*.484,t*(2.14+.484*cos(a))),(.862,.175,.094),ink,0,-a*t)
        box((s*1.46,1.797,-1.18+t*.636),(.062,.856,1.175),ink)
        for k in range(8):
            box((s*1.498,1.468+k*.094,-1.18+t*.636),(.056,.05,1.059),iron,0,0)
    box((s*.606,2.114,2.639),(1.137,.725,.045),glass,.02)
    rod((s*.181,1.77,2.682),(s*.866,2.14,2.682),.014,iron,6)
    rod((s*.6,2.061,2.701),(s*.963,2.259,2.701),.023,rubber,6)
    box((s*1.357,2.12,1.511),(.065,.873,1.834),ink)
    box((s*1.395,2.131,1.601),(.041,.734,1.48),glass)
    box((s*1.36,1.541,1.371),(.068,.232,1.884),gold)
    box((s*1.411,1.604,.892),(.034,.061,.302),ink)
    rod((s*1.32,2.46,2.26),(s*1.754,2.353,2.092),.038,iron)
    box((s*1.76,2.241,2.084),(.203,.47,.105),ink,.049)
    for i in range(2):
        a=s*(.973+i*.243)
        rod((a,1.499,2.581),(a,1.499,2.742),.127,iron,16)
        rod((a,1.499,2.742),(a,1.499,2.781),.089,light,16)
    cyl(s*1.19,2.458,.038,.122,1.038,iron)
    cyl(s*1.19,2.845,.038,.129,.19,rubber)
    for j in range(5):
        box((s*(.179+j*.273),.997,2.688),(.119,.201,.106),gold,0,-.52,'Z')
cyl(-.942,2.894,1.026,.155,.20,orange)
cyl(-.942,2.983,1.026,.128,.126,light)
rod((.98,2.722,1.16),(1.103,3.54,1.018),.017,iron,6)
finish("Crawler")
# Insulated field container, double locking gates
box((0,0,0),(2.27,2.36,5.86),rust,.086)
for s in both:
    for t in both:
        box((s*1.14,t*1.182,0),(.139,.15,5.99),iron,.032)
        box((s*1.135,0,t*2.914),(.132,2.464,.161),orange,.026)
        box((s*.539,0,t*2.932),(1.006,2.21,.087),iron,.039)
        box((s*.54,0,t*2.987),(.919,2.055,.052),teal,.021)
        for j in range(2):
            x=s*(.23+.62*j)
            cyl(x,0,t*3.082,.041,2.34,bare,10)
            for y in (-1.038,-.451,.451,1.038):
                box((x,y,t*3.058),(.127,.109,.15),ink)
        box((s*.483,-.356,t*3.128),(.562,.066,.059),orange)
    for i in range(-10,11):
        box((s*1.159,0,i*.264),(.09,2.268,.116),rust,.043)
    box((s*1.204,.643,1.633),(.034,.598,1.367),bone)
    for i in range(7):
        box((s*1.223,.635,1.13+i*.158),(.018,.325,.061),rust,0,.47)
finish("Container")
# Folded fabric shelters
for name,fabric in [('Shelter',cloth),('Bivouac',darkcloth)]:
    def arch(i,z,r=1.0):
        a=i*pi/12
        return (1.21*cos(a)*r,.053+1.588*sin(a)*r,z)
    rows=[]
    for j in range(13):
        z=(j-6)*.232
        rows.append([arch(i,z,1-.028*abs(sin(j*pi/3))+.008*cos(i*7+j)) for i in range(13)])
    loft(rows,fabric)
    for j in range(-2,3):
        z=j*.696
        for i in range(12):
            rod(arch(i,z,1.009),arch(i+1,z,1.009),.033,ink,6)
    for s in both:
        box((0,.66,s*1.408),(1.175,1.232,.057),ink,.023)
        box((0,.644,s*1.441),(1.078,1.172,.019),darkcloth)
        box((0,.648,s*1.457),(.029,1.21,.014),gold)
        rod((-.633,1.28,s*1.436),(.633,1.28,s*1.436),.094,bone)
        box((s*1.206,.134,0),(.072,.245,2.841),ink)
        for t in both:
            rod((s*.9,1.152,t*.691),(s*1.566,.035,t*.94),.012,gold,5)
            cyl(s*1.566,.085,t*.94,.026,.22,bare,6)
            box((s*1.135,.66,t*.347),(.073,.362,.48),glass,.023,-s*.237,'Z')
    # Reinforced arch joints with outer straps and stake eyes.
    for j in range(-2,3):
        z=j*.696
        for i in [1,3,6,9,11]:
            rod(arch(i-.18,z,1.012),arch(i+.18,z,1.012),.054,brass,8)
            rod(arch(i,z-.052,1.013),arch(i,z+.052,1.013),.027,iron,8)
        for s in both:
            box((s*1.204,.155,z),(.135,.242,.121),iron,.026)
            rod((s*1.215,.153,z),(s*1.288,.153,z),.032,bare,8)
    for s in both:
        z=s*1.475
        for x in [-.573,.573]:
            box((x,.68,z),(.065,1.274,.042),iron,.018)
            for y in [.161,.829,1.177]:
                box((x,y,z+s*.018),(.104,.068,.042),orange,.009)
        for x in [-.347,.347]:
            box((x,.799,z),(.276,.341,.036),rubber,.016)
            box((x,.801,z+s*.023),(.244,.305,.017),glass,.007)
            for dy in [-.087,.0,.087]:
                box((x,.798+dy,z+s*.037),(.258,.018,.014),iron)
        for x in [-.618,.618]:
            rod((x-.048,1.28,z),(x+.048,1.28,z),.105,rubber,12)
        for j in range(13):
            box((0,.21+.073*j,z),(.024,.024,.021),bone)
        box((.077,.583,z),(.088,.063,.032),orange,.012)
    finish(name)
# Curved runner shoes, swaged joints and stays on each side.
for s in both:
    x=s*.502
    path=[(-1.39,.214),(-1.131,.034),(1.153,.034),(1.342,.126),(1.439,.265),(1.471,.464)]
    for (a,y),(b,h) in zip(path,path[1:]):
        rod((x,y,a),(x,h,b),.046,bare,8)
    for z in (-.964,0,.964):
        rod((x,.051,z),(x,.294,z),.042,iron)
        for h in (.09,.254):
            cyl(x,h,z,.064,.073,orange,10)
            rod((x,h,z),(s*.578,h,z),.022,bare,8)
        for k in both:
            rod((x,.108,z),(x,.281,z+k*.135),.014,brass,6)
    rod((x,.296,-1.22),(x,.296,1.27),.057,orange)
    rod((x,.301,-1.19),(x,.946,-1.494),.036,iron)
    for z,y in [(-1.192,.325),(-1.486,.933)]:
        rod((x-.066,y,z),(x+.066,y,z),.056,orange,10)
        rod((x,y,z),(s*.579,y,z),.023,bare,8)
    rod((x,.361,-1.22),(x,.577,-1.323),.043,rubber,8)
    for z in (-1.09,-.366,.366,1.09):
        box((x,.316,z),(.125,.14,.064),iron,.018)
        rod((x,.317,z),(s*.582,.317,z),.017,brass,6)
box((0,.281,0),(1.087,.076,2.49),wood,.035)
rod((-.51,.94,-1.49),(.51,.94,-1.49),.046,rubber)
for k in range(-4,5): rod((k*.085-.019,.94,-1.49),(k*.085+.019,.94,-1.49),.049,iron,8)
for i in range(-1,2):
    az=i*.734
    bag=darkcloth if i else cloth
    box((0,.581,az),(.939,.541,.707),bag,.126)
    box((0,.75,az),(.956,.042,.705),rubber,.019)
    box((0,.788,az),(.921,.106,.689),bag,.042)
    for s in both:
        z=az+s*.211
        box((0,.584,z),(.968,.552,.047),ink,.021)
        box((0,.866,z),(.109,.033,.077),brass,.012)
        box((0,.883,z),(.073,.008,.043),ink)
        for t in both:
            x=t*.492
            box((x,.588,z),(.018,.103,.071),bare,.008)
            box((x*1.022,.589,z),(.018,.064,.044),rubber,.007)
            box((x,.398,z),(.031,.07,.07),brass,.008)
    for t in both:
        x=t*.476
        box((x,.546,az),(.026,.201,.30),ink,.012)
        box((x*1.032,.536,az),(.037,.184,.284),bag,.018)
        box((x*1.067,.586,az),(.027,.051,.286),iron,.01)
        box((x*1.103,.561,az),(.017,.046,.069),bone,.005)
    for x in (-.117,.117):
        rod((x,.852,az),(x,.912,az),.016,orange,8)
    rod((-.117,.912,az),(.117,.912,az),.022,rubber,8)
finish('Sledge')
def deck(l,w,m):
    points=[(-1,.58,.122),(-.96,.901,.078),(-.883,1,.024),(-.723,1,0),(0,.88,.015),(.723,1,0),(.883,1,.024),(.96,.901,.078),(1,.58,.122)]
    for y,h,mat in [(-.013,.018,iron),(.002,.016,m)]:
        loft([[(x*l,dy+y+t*h/2,s*w*width) for s,t in [(1,1),(1,-1),(-1,-1),(-1,1)]] for x,width,dy in points],mat)
    for s in both:
        for i in range(3):
            box((s*(.47+i*.047),.023-i*.001,0),(.027,.009,w*1.76),bone if i else orange,0,.14*s,'Y')
        box((s*.277,.042,0),(.177,.037,w*1.721),ink,.016)
        for t in both:
            box((s*.277,.07,t*w*.67),(.171,.06,.025),orange,.012)
        for z in (-.039,.039):
            rod((s*.343,.064,z),(s*.325,.115,z),.012,iron,6)
            rod((s*.211,.064,z),(s*.228,.115,z),.012,iron,6)
            rod((s*.228,.115,z),(s*.325,.115,z),.019,ink,8)
deck(.8,.15,blue)
finish("Board")
deck(.95,.051,gold)
finish("Ski")
for s in both:
    box((s*2.15,.66,0),(.174,1.321,.172),iron,.023)
    box((s*2.15,.079,0),(.31,.142,1.039),ink,.042)
    for t in both:
        rod((s*2.15,.106,t*.443),(s*2.15,.785,0),.032,orange)
    box((0,1.201,s*.158),(4.6,.176,.141),wood,.03)
    for i in range(7):
        box((-2.16+i*.72,1.225,s*.31),(.088,.114,.317),orange,.033)
box((0,.109,0),(4.6,.085,.472),wood,.035)
finish("Stand")
# Receiver, parabolic reflector with tripod and feed support
for i in range(3):
    a=tau*i/3
    x,z=cos(a),sin(a)
    for y in (.22,2.38):
        rod((x*1.485,-.083,z*1.485),(0,y,0),.068,iron)
    cyl(1.485*x,.034,1.485*z,.22,.21,rust)
    rod((x*1.485,.064,z*1.485),(x*.976,.841,z*.976),.076,gold)
cyl(0,1.73,0,.189,3.8,ink)
for y in (.41,2.64,3.15):
    cyl(0,y,0,.26,.237,orange)
box((0,1.134,0),(.817,.964,.742),teal,.078)
for j in range(5):
    box((0,.917+j*.106,.383),(.56,.042,.062),iron)
def dish(x,z,h):
    return V((x,3.924+z*.818+h*.575,z*-.575+h*.818))
for i in range(24):
    a,b=i*tau/24,(i+1)*tau/24
    loft([[dish(r*cos(t),r*sin(t),r*r*.182+h) for t,h in [(a,0),(a,-.065),(b,-.065),(b,0)]] for r in (.105,.6,1.21,1.737)],bone if i%6 else orange)
    rod(dish(1.737*cos(a),1.737*sin(a),.54),dish(1.737*cos(b),1.737*sin(b),.54),.036,iron,6)
    if i%6==0:
        rod(dish(1.47*cos(a),1.47*sin(a),.4),dish(0,0,1.374),.024,iron,6)
rod(dish(0,0,1.29),dish(0,0,1.533),.17,ink,12)
rod(dish(0,0,1.533),dish(0,0,1.584),.136,led,12)
finish("Relay")
# Fractured granite with snow caps, each silhouette unique
for i in range(7):
    bmesh.ops.create_icosphere(bm,subdivisions=3,radius=1)
    for v in bm.verts:
        x,z,y=v.co
        k=rng.uniform(.945,1.045)
        v.co=(k*(x+.27*y),k*z*.79,k*min(y,.68+.13*x)*(.56+.104*i))
    bm.normal_update()
    for f in bm.faces:
        m=rng.choice([ink,iron,iron]) if f.normal.z<.51+rng.uniform(-.18,.18) else white
        f.material_index=palette.index(m)
    finish("Scree"+str(i))
# Long fractured pressure ridges
for i in range(9):
    x,z=rng.uniform(-2,2),rng.uniform(-1,1)
    w=rng.uniform(.29,.83)
    h=rng.uniform(.87,2.891)
    dx,dz=rng.uniform(-.98,.98),rng.uniform(-.45,.45)
    base=[(w*cos(t*tau/7),w*sin(t*tau/7),rng.uniform(.72,1.07)) for t in range(7)]
    loft([[(x+u*s+dx*t,h*t*j,z+v*s+dz*t) for u,v,j in base] for s,t in [(1,-.38),(.96,.31),(.66,.93),(.43,1)]],glass)
finish("PackIce")
# Rink boards. One metre-scale module, repeated bolted panels.
box((0,.395,0),(3.994,.79,.543),bone,.048)
box((0,.775,0),(4,.119,.598),rust,.033)
box((0,.078,0),(4,.154,.594),gold,.03)
for s in both:
    box((0,.698,s*.274),(3.94,.044,.024),blue)
    for x in (-1.936,0,1.936):
        box((x,.429,s*.28),(.087,.569,.041),iron,.009)
        for y in (.212,.641):
            rod((x,y,s*.296),(x,y,s*.316),.019,bare,6)
    for i in range(-1,2):
        box((s*1.04+.171*i,.409,s*.275),(.085,.253,.023),blue if i==0 else orange,0,-.478*s,'Z')
finish("Dasher")
box((0,.762,.124),(.049,1.457,.073),ink,.013,.18)
for s in both:
    box((s*.024,.77,.127),(.008,.796,.045),orange,0,.18)
for i in range(10):
    y=1.255+i*.025
    box((0,y,.126+.182*(y-.76)),(.061,.026,.084),rubber if i%2 else blue,.005,.18)
box((0,1.513,.262),(.067,.041,.09),bone,.009,.18)
finish("Shaft")
loft([[(x+t*.026,y+s*h,z) for t,s in [(-1,-1),(-1,1),(1,1),(1,-1)]]
     for x,y,z,h in [(0,.0,.1,.049),(0,0,-.039,.061),(.013,0,-.344,.058),(.03,.012,-.441,.067),(.04,.029,-.478,.041)]],rubber)
for j in range(6):
    box((.008,0,-.137-j*.022),(.056,.123,.021),bone if j not in (0,5) else orange,.003)
finish("Blade")
# Marker with a twisted pennant. The route and rope height stay unchanged.
cyl(0,.141,0,.117,.403,ink,8,.068)
for k in range(7):
    cyl(0,.2+.4*k,0,.059,.4,rust if k%2==0 else bone,8)
for y in (.31,1.21,2.369,2.74):
    cyl(0,y,0,.074,.054,iron,8)
cyl(0,2.824,0,.119,.083,ink,10)
cyl(0,2.931,0,.088,.156,light,10)
cyl(0,3.027,0,.109,.039,iron,10)
for j in range(8):
    loft([[(.05+i*.086,2.56+s*(.164-.004*i)-.009*i,t*.008+.053*sin(i*1.07+s*.54))
           for s,t in [(1,1),(1,-1),(-1,-1),(-1,1)]] for i in (j,j+1)],cloth if j not in [2,3] else bone)
finish("Stake")
# Summit drop pad with rubber skids and caution paint
box((0,.049,0),(1,.104,1),iron,.03)
for i in range(-3,4):
    box((i*.119,.106,0),(.108,.017,.823),ink,.007)
    for j in range(-7,8):
        box((i*.119,.117,j*.05),(.083,.009,.014),iron,0,.289*(-1 if i%2 else 1),'Y')
for s in both:
    box((s*.46,.094,0),(.045,.037,.933),orange,.008)
    for j in range(-5,6):
        box((j*.071,.099,s*.458),(.032,.023,.059),gold if j%2 else rubber,0,.41,'Y')
finish("Platform")
# Trail placard. The flat enamel face is reserved for localised lettering.
for x in (-1.215,1.215):
    box((x,1.13,-.159),(.137,2.994,.131),iron,.015)
    box((x,.181,-.159),(.205,.524,.203),ink,.021)
    for y in (.326,.484):
        box((x,y,-.159),(.162,.067,.157),orange,.013)
box((0,1.719,0),(3.36,2.018,.152),(.008,.045,.069,.07,.87),.072)
box((0,2.728,0),(3.371,.077,.226),orange,.032)
for x in (-1.567,1.567):
    for y in (.82,2.598):
        rod((x,y,.073),(x,y,.098),.033,bare,8)
        rod((x,y,.098),(x,y,.105),.018,ink,6)
finish("Guide")
# Weathered dry stone courses. Unit footprint is instanced along each trail segment.
randomizer=random.Random(3107)
for row,count in enumerate([5,6,5,7]):
    lengths=[randomizer.uniform(.58,1.42) for _ in range(count)]
    start=-.505
    for length in lengths:
        end=start+1.01*length/sum(lengths)
        base=-.55+row*.262
        w=randomizer.uniform(.439,.52)
        top=base+(.347+randomizer.uniform(-.041,.062) if row==3 else .279)
        rings=[]
        for y,inset in [(base,.069),(base+.038,.01),(top-.047,0),(top,.084)]:
            x=w-inset
            a=start+inset*.164
            b=end-inset*.164
            outline=[(-x+.10,a),(-x,a+.019),(-x,b-.014),(-x+.082,b),(x-.087,b),(x,b-.022),(x,a+.015),(x-.086,a)]
            rings.append([(xx+randomizer.uniform(-.022,.022),y+randomizer.uniform(-.019,.019),zz+randomizer.uniform(-.004,.004)) for xx,zz in outline])
        loft(rings,iron)
        start=end
finish("Drystone")
# Fractured rock lip, broad level walk surface over a recessed skirt.
rings=[]
for y,w,f in [(-.54,.425,.13),(-.172,.457,.09),(.269,.483,.077),(.464,.497,.06),(.499,.448,.05)]:
    outline=[(-w+f,-.5),(-w,-.46),(-w,-.31),(-w,-.056),(-w,.18),(-w,.30),(-w,.46),(-w+f,.50),(w-f,.50),(w,.46),(w,.317),(w,.163),(w,-.117),(w,-.278),(w,-.46),(w-f,-.50)]
    rings.append([(x+randomizer.uniform(-1,1)*(.009 if y>.45 else .068),y+randomizer.uniform(-1,1)*(.002 if y>.45 else .047),z) for x,z in outline])
loft(rings,iron)
finish("Schist")
# Wind-compacted snow with a gently scalloped crest and a steeper lee.
rings=[]
for j in range(13):
    t=j/6.-1.
    fade=1.-t*t
    arc=.22*t*t+.06*sin(4*t)
    width=.11+.89*fade
    rise=.165*fade*(1.-.31*t+.09*sin(8*t))
    rim=[(-1.,-.12),(-.83,-.025),(-.47,.36*rise),(-.045,.91*rise),(.112,rise),(.255,.81*rise),(.52,.12*rise),(.62,-.045),(.77,-.195),(-.62,-.195)]
    rings.append([(u*width+arc,h-.026*t*t,t*2.35) for u,h in rim])
loft(rings,white)
for f in bm.faces:
    f.smooth=True
finish("Sastrugi")
for key,h in [("GuidePost",1.1),("LampStand",2.)]:
    y=-h*.5
    cyl(0,0,0,.046,h,iron,9,.039)
    cyl(0,y+.082,0,.103,.24,ink,10,.077)
    for j in [.22,.29,h-.18,h-.035]:
        cyl(0,y+j,0,.063,.046,orange if j<.4 else brass,10)
    cyl(0,h*.5-.103,0,.063,.062,bone,10)
    for s in both:
        rod((0,y+.113,0),(s*.11,y+.113,0),.026,bare,6)
    if key=="LampStand":
        cyl(0,h*.5-.058,0,.145,.108,ink,12,.122)
        for x in [-.071,.071]:
            for z in [-.071,.071]:
                cyl(x,h*.5+.054,z,.011,.197,brass,6)
        cyl(0,h*.5+.168,0,.14,.054,orange,12,.082)
    else:
        rod((0,h*.5-.02,-.054),(0,h*.5-.02,.054),.064,iron,8)
        cyl(0,h*.5+.037,0,.055,.021,orange,8)
    finish(key)
bpy.ops.export_scene.gltf(filepath=str(root/"assets/expedition/field.glb"),export_format='GLB',export_yup=True,export_vertex_color='ACTIVE',export_materials='EXPORT')
# Workbench gallery, geometry still local to each origin.
for i,obj in enumerate(bpy.context.scene.objects):
    obj.location=((i%5)*6,(i//5)*8,0)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.shading.color_type='VERTEX'
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name("field.blend")),compress=True)
