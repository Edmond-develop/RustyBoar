"""RB-07 pressurised deck. Metres, +Y forward. The roof cutout is shared with the hull."""
from rocket_parts import *
from bridge_mk2 import rim, dispatch_frame

BLACK, ORANGE, STEEL, HOT, WHITE, SEAL, ICE, DARK = 1,2,3,6,8,10,11,19
DECK, INK, ALLOY, STRIP, BLUE, PORCELAIN = range(21,27)

def palette():
    mats.extend([
        material("Deck",(.101,.104,.116),.88,.18),
        material("Recess",(.006,.006,.008),.46,.39),
        material("Brushed",(.26,.26,.27),.82,.28),
        material("Tungsten",(1.,.243,.025),.07,.2,6.1),
        material("Ice blue",(.26,.62,1.),.04,.22,3.8),
        material("Enamel",(.326,.343,.364),.46,.394)])
    for index,col,rough,power in [
            (1,(.032,.034,.044),.32,0),(2,(.92,.203,.009),.3,0),
            (3,(.225,.233,.251),.272,0),(6,(1.,.172,.012),.21,6.),
            (8,(.48,.493,.517),.424,0),(9,(.076,.085,.106),.31,0),
            (11,(.79,.874,1.),.18,3.8),(17,(.57,.571,.579),.37,0),
            (18,(.198,.209,.238),.34,0),(19,(.019,.02,.026),.27,0)]:
        m=mats[index]
        p=m.node_tree.nodes.get('Principled BSDF').inputs
        m.diffuse_color=(*col,1)
        p['Base Color'].default_value=m.diffuse_color
        p['Roughness'].default_value=rough
        if power:
            p['Emission Color'].default_value=m.diffuse_color
            p['Emission Strength'].default_value=power

def roof():
    for s in (-1,1):
        box((s*3.47,-.8,4.76),(3.16,14.4,.74),1)
    for y,l in [(-7.62,.76),(3.79,5.22)]:
        box((0,y,4.76),(3.78,l,.74),1)

def armour():
    for s in (-1,1):
        for j in range(8):
            y=-6.99+1.768*j
            box((s*3.5,y,5.21),(3.12,1.734,.18),8 if j not in (2,6) else 2)
        box((s*1.911,-3.08,5.16),(.134,7.62,.293),3)
        for j in range(13):
            cyl((s*1.91,-6.59+j*.59,0),.035,5.29,5.33,1,6)
    for y,l in [(-7.62,.72),(3.79,5.18)]:
        box((0,y,5.225),(3.75,l,.218),8)
    for j in range(4):
        box((0,-7.85+j*.159,5.37),(2.78,.09,.143),1)

def plate(x,y,z,w,l,d,c,m):
    start=len(V)
    rim(0,0,0,w,l,d,c,m)
    for i in range(start,len(V)):
        a,b,h=V[i]
        V[i]=Vector((x+a,y-h,z+b))

def side_plate(x,y,z,w,h,d,c,m):
    start=len(V)
    rim(0,0,0,w,h,d,c,m)
    for i in range(start,len(V)):
        a,b,v=V[i]
        V[i]=Vector((x+b,y-a,z+v))

def split_floor(width,length,z,h,mat):
    # Centreline stairwell, z = 1.98 ... 5.52 in ship coordinates.
    for s in (-1,1):
        box((s*(width/2+1.27)/2,-.8,z),(width/2-1.27,length,h),mat)
    for a,b in [(-.8-length/2,-5.52),(-1.98,-.8+length/2)]:
        box((0,(a+b)/2,z),(2.54,b-a,h),mat)

def deck(finish):
    # Flush fasteners and dark underlay between individual floor plates.
    split_floor(9.77,14.38,-.052,.11,INK)
    for j in range(12):
        y=-7.29+1.18*j
        for s in (-1,1):
            for i,(u,w) in enumerate(((.634,1.25),(1.83,.77),(2.859,1.25),(4.017,1.021))):
                if i==0 and 2<=j<=4: continue
                x=s*u
                plate(x,y,.021,w,1.162,.034,.043,ALLOY if i==1 else DECK)
                plate(x,y,.037,w-.036,1.132,.014,.032,DECK if i!=1 else BLACK)
                for k in (-1,1):
                    for t in (-1,1):
                        a=x+k*(w*.5-.083)
                        b=y+t*.49
                        cyl((a,b,0),.023,.043,.046,INK,8)
                        cyl((a,b,0),.014,.046,.048,STEEL,6)
                if i==1 or (i==2 and j%3==0):
                    for row in (-1,1):
                        for k in range(7):
                            box((x+row*.14,y-.394+k*.053,.045),(.228,.026,.004),INK)
                    for k in range(4):
                        box((x+.274,y+.12+k*.082,.045),(.018,.04,.004),STRIP if j%2==0 else PORCELAIN)
                elif i!=3:
                    for k in range(4):
                        box((x+s*.383,y+.17+k*.049,.045),(.158,.024,.004),INK)
            for x in (1.355,3.54):
                box((s*x,y,.024),(.162,1.169,.031),BLACK)
                box((s*x,y,.041),(.092,1.165,.008),ORANGE)
                box((s*x,y-.332,.047),(.038,.387,.005),STRIP if x>2 or j%3==0 else INK)
                box((s*(x+.064),y,.042),(.019,1.166,.009),ALLOY)
    finish("Tread")

def vault(finish):
    # Through aperture. The coaming flares outward above the inner seal.
    for s in (-1,1):
        for x,z,w,h,m in [(1.775,4.27,.254,.78,BLACK),(1.646,3.949,.108,.188,ALLOY),
                           (1.604,4.058,.061,.071,SEAL),(1.848,4.885,.144,.588,DARK)]:
            box((s*x,-3.04,z),(w,6.162,h),m)
        for j in range(11):
            y=-5.86+j*.564
            box((s*1.77,y,3.865),(.111,.198,.053),STEEL)
            cyl((s*1.77,y,0),.031,3.819,3.842,INK,6)
    for y,l in [(-6.944,1.81),(3.142,6.28)]:
        box((0,y,4.202),(3.65,l,.47),BLACK)
    for y in (-6.073,.04):
        box((0,y,4.129),(3.72,.23,.554),BLACK)
        for t in (-1,1):
            box((.808*t,y,4.122),(1.503,.265,.289),9)
            for x in (.224,1.388):
                pipe((x*t,y-.145,4.157),(x*t,y+.145,4.157),.033,STEEL,6)
            box((1.14*t,y,4.014),(.219,.314,.043),ORANGE)
        box((0,y,3.921),(3.37,.316,.125),ALLOY)
        for x in (-1.35,0,1.35):
            box((x,y,3.84),(.293,.178,.095),INK)
            box((x,y+.091,3.84),(.122,.017,.031),ORANGE)
    for j in range(7):
        y=-6.836+j*2.
        if j==0 or j>=4:
            plate(0,y,3.943,3.194,1.814,.116,.156,9)
            plate(0,y,3.87,2.77,1.308,.061,.143,DARK)
            for s in (-1,1):
                for i in range(11):
                    box((s*.986,y-.492+i*.099,3.831),(.366,.054,.04),BLACK)
        for s in (-1,1):
            glow=STRIP if s>0 else ICE
            box((s*3.338,y,4.133),(2.89,1.996,.594),DARK)
            for x,w,m in [(2.012,.22,BLACK),(2.438,.57,PORCELAIN),(2.91,.307,BLACK),(3.359,.46,9)]:
                plate(x*s,y,3.814,w,1.949,.168,.044,m)
                if m==BLACK:
                    for i in range(13):
                        box((s*x,y-.81+i*.131,3.729),(w*.81,.071,.036),INK)
                else:
                    box((s*x,y,3.716),(w*.67,1.805,.092),INK)
                    box((s*x,y,3.662),(.117 if x<3 else .045,1.717,.024),ICE if x<3 else glow)
                    for k in (-1,1):
                        for t in (-1,1):
                            cyl((s*x+k*w*.414,y+t*.803,0),.022,3.706,3.751,INK,6)
            pipe((s*3.82,y-1.,3.91),(s*3.82,y+1.,3.91),.101,STEEL,16)
            for t in (-.87,.76):
                pipe((s*3.82,y+t,3.91),(s*3.82,y+t+.085,3.91),.128,INK,16)
            for offset in (-.13,.13):
                pipe((s*(4.15+offset),y-1,3.764),(s*(4.15+offset),y+1,3.764),.061,ORANGE if offset<0 else STEEL,12)
            if j<4:
                side_plate(s*3.974,y,3.137,1.962,.566,.89,.071,PORCELAIN)
                side_plate(s*3.513,y,3.137,1.904,.511,.048,.064,WHITE)
                for i in range(9):
                    box((s*3.484,y+.223+i*.061,3.169),(.032,.039,.266),INK)
                for t in (-1,1):
                    for k in (-1,1):
                        pipe((s*3.467,y+t*.803,3.136+k*.163),(s*3.491,y+t*.803,3.136+k*.163),.026,INK,6)
                box((s*3.479,y-.503,3.125),(.035,.369,.115),glow if j%2 else 9)
            # Structural knees behind the vent race.
            k=len(V)
            box((0,0,0),(.274,.166,1.446),BLACK)
            for i in range(k,len(V)):
                V[i]=Vector((s*3.978,y+.952,3.305))+Matrix.Rotation(-s*.793,3,'Y')@V[i]
            box((s*3.531,y+.954,3.648),(.257,.246,.227),STEEL)
            box((s*3.188,y+.954,3.612),(.371,.182,.119),BLACK)
            for x in (2.901,3.027,3.166):
                box((s*x,y+.942,3.654),(.073,.173,.147),ALLOY)
            if j<4:
                for t in (-1,1):
                    box((s*3.44,y+.808*t,3.136),(.106,.049,.374),BLACK)
                side_plate(s*3.469,y-.019,3.152,.206,.328,.04,.017,9)
                for k in range(4):
                    box((s*3.443,y-.068+k*.034,3.15),(.028,.014,.235),INK)
    for y in [-7.729,-6.188,.192,2.159,4.154,6.038]:
        box((0,y,3.788),(4.378,.282,.242),9)
        box((0,y,3.649),(3.874,.212,.049),INK)
        box((0,y,3.619),(3.442,.113,.025),ICE)
    finish("Vault",.007)


def freight(finish):
    box((0,-7.589,1.94),(9.46,.425,3.98),INK)
    for col in (-1,0,1):
        x=2.331*col
        for row in (0,1):
            z=1.054+row*1.548
            for y,w,h,d,c,m in [(-7.329,2.312,1.54,.18,.102,BLACK),(-7.221,2.151,1.504,.112,.187,PORCELAIN),
                                (-7.149,1.824,1.242,.064,.071,INK),(-7.099,1.786,1.204,.059,.069,WHITE)]:
                rim(x,y,z,w,h,d,c,m)
            for s in (-1,1):
                u=x+s*.89
                for t in (-1,1):
                    box((u-s*.096,-7.064,z+t*.497),(.099,.024,.044),BLACK,.0)
                    pipe((u-s*.116,-7.025,z+t*.497),(u-s*.116,-7.061,z+t*.497),.017,STEEL,8)
                    pipe((u+s*.073,-7.134,z+t*.472),(u+s*.073,-7.165,z+t*.472),.021,BLACK,6)
                box((u,-7.045,z+s*.188),(.077,.059,.456),INK)
                box((u,-7.007,z+s*.188),(.043,.024,.404),ORANGE)
                if (s==1)==(col%2==row):
                    for k in range(6):
                        start=len(V)
                        box((0,0,0),(.066,.008,.031),BLACK)
                        for i in range(start,len(V)):
                            V[i]=Vector((u,-6.991,z+s*.188-.156+.061*k))+Matrix.Rotation(.591,3,'Y')@V[i]
                box((x+s*1.111,-7.179,z),(.024,.03,.268),ICE if col<0 else STRIP)
                box((x+s*.203,-7.058,z-.573),(.071,.032,.032),DARK)
            for i in range(6):
                box((x-.156+i*.046,-7.057,z+.551),(.032,.023,.042),BLACK if i!=1 else ORANGE)
            if row:
                box((x,-7.105,z+.686),(.654,.16,.084),DARK)
                box((x,-7.016,z+.686),(.506,.026,.046),STRIP if col==1 else ICE)
        box((x,-7.197,.157),(2.31,.409,.236),BLACK)
        for t in (-1,1):
            box((x+t*.554,-6.979,.177),(.233,.046,.039),STRIP if col>=0 else BLUE)
    for x in (-1.166,1.166):
        for z in (.747,2.277):
            for t in (-1,1):
                box((x+t*.061,-7.115,z),(.028,.046,.319),ALLOY)
                box((x+t*.061,-7.086,z+.123),(.022,.016,.082),ICE)
    for s in (-1,1):
        box((3.667*s,-7.32,1.93),(.34,.526,3.77),BLACK)
        box((3.563*s,-7.032,2.),(.057,.053,1.96),STRIP if s>0 else ICE)
    # Corner keepers with diagonal reliefs and latch plates.
    for col in (-1,0,1):
        for row in (0,1):
            x,z=2.331*col,1.054+row*1.548
            for t in (-1,1):
                u=x+.643*t
                for j in range(3):
                    a=len(V)
                    box((0,0,0),(.022,.014,.089-j*.02),BLACK)
                    for i in range(a,len(V)):
                        V[i]=Vector((u-.039*j*t,-7.062,z+.496*t))+Matrix.Rotation(-.67,3,'Y')@V[i]
                box((x+.493*t,-7.064,z-.557*t),(.188,.018,.024),ALLOY)
            box((x,-7.05,z-.568),(.252,.037,.031),9)
            if not row:
                box((x,-7.008,z-.672),(.326,.047,.061),BLACK)
                box((x,-6.979,z-.672),(.198,.019,.035),STRIP if col>=0 else BLUE)
    finish("Cargo",.005)

def framing(x,y,w,glow):
    s=1 if x>0 else -1
    side_plate(x+s*.94,y,1.615,w,2.681,.16,.176,INK)
    for k in (-1,1):
        z=1.557+k*1.202
        side_plate(x+s*.413,y,z,w,.223,.88,.056,STEEL)
        box((x-s*.035,y,z),(.045,w*.91,.15),BLACK)
        box((x-s*.063,y,z),(.019,w*.759,.042),glow if k==1 else ALLOY)
        u=y+k*(w*.5-.056)
        side_plate(x+s*.204,u,1.547,.193,2.754,.549,.063,PORCELAIN)
        side_plate(x-s*.091,u,1.562,.159,1.93,.074,.047,BLACK)
        for t in (-1,1):
            box((x-s*.135,u,1.566+t*.763),(.024,.037,.348),glow)
            side_plate(x-s*.095,u,1.557+t*1.143,.211,.277,.108,.039,STEEL)
            pipe((x-s*.16,u,1.557+t*1.143),(x-s*.132,u,1.557+t*1.143),.036,INK,6)
    box((x+.38*s,y,.159),(.758,w-.04,.196),DARK)

def machinery(finish):
    for idx,y in enumerate((-2.74,-6.28)):
        framing(-3.578,y,2.347,ICE)
        for j in range(5):
            u=y-.767+j*.38
            side_plate(-4.206,u,1.55,.334,1.921,.353,.054,9)
            for k in range(7):
                box((-4.011,u,.774+.237*k),(.051,.246,.129),DARK)
                box((-3.979,u-.063,.774+.237*k),(.019,.059,.024),BLUE if k%3 else ORANGE)
        for t in (-1,1):
            if idx==0:
                u=y+t*.716
                pipe((-3.926,u,.62),(-3.926,u,2.45),.073,ALLOY,16)
                for k in range(3): cyl((-3.926,u,0),.09,.92+k*.49,.992+k*.49,ORANGE)
            else:
                z=1.53+t*.665
                pipe((-3.882,y-.99,z),(-3.882,y+.99,z),.083,STEEL,14)
                for k in (-1,1):
                    pipe((-3.882,y+k*.654,z),(-3.882,y+k*.654+.1,z),.113,ORANGE,16)
    # A ribbed spine and two transport cases between the two bays.
    side_plate(-4.,-4.505,1.507,1.159,2.853,.857,.093,DARK)
    for j in range(4):
        side_plate(-3.557,-4.505,.666+j*.596,1.083,.551,.134,.055,9)
        for k in range(7):
            box((-3.477,-4.688+k*.084,.666+j*.596),(.048,.049,.294),INK)
    for t in (-1,1):
        for z in (.913,1.71,2.407):
            side_plate(-3.421,-4.505+t*.47,z,.12,.362,.151,.032,STEEL)
            box((-3.335,-4.505+t*.47,z),(.037,.045,.213),ORANGE)
    for z in (.716,2.32):
        box((-3.412,-4.505,z),(.077,.771,.079),BLACK)
        box((-3.358,-4.505,z),(.032,.42,.022),STRIP)
    for y in (-4.741,-4.114):
        side_plate(-3.476,y,.314,.581,.525,.657,.066,BLACK)
        for t in (-1,1):
            box((-3.441,y+t*.181,.338),(.703,.058,.526),STEEL)
            box((-3.072,y+t*.181,.491),(.038,.081,.092),ORANGE)
        box((-3.113,y,.499),(.049,.589,.035),ORANGE)
        box((-3.137,y,.39),(.038,.179,.049),ALLOY)
    for y in (-2.74,-6.28):
        side_plate(-3.676,y,.212,2.061,.308,.611,.056,PORCELAIN)
        for t in (-1,1):
            side_plate(-3.359,y+t*.696,.217,.468,.185,.092,.032,INK)
            for k in range(6):
                box((-3.306,y+t*.696-.155+k*.063,.218),(.04,.028,.154),ALLOY if k%3 else ORANGE)
        box((-3.339,y,.198),(.107,.746,.061),BLACK)
        box((-3.272,y,.198),(.032,.58,.033),ICE)
        for t in (-1,1):
            for h in (.771,2.127):
                for i in range(4):
                    box((-3.412,y+t*1.124,h+.052*i),(.061,.133,.026),STEEL)
    # Detachable black equipment case with corner armour.
    side_plate(-3.426,-1.449,.337,.705,.546,.645,.069,DARK)
    for t in (-1,1):
        box((-3.403,-1.449+t*.231,.343),(.707,.062,.552),STEEL)
        box((-3.022,-1.449+t*.231,.493),(.059,.066,.148),ORANGE)
    box((-3.063,-1.449,.526),(.063,.691,.029),ORANGE)
    box((-3.067,-1.449,.313),(.081,.243,.132),BLACK)
    box((-3.012,-1.449,.352),(.058,.167,.037),ALLOY)
    finish("Circuitry",.006)
    # The moving trays travel vertically. Their rear faces clear the breaker and wheel.
    for index,name in enumerate(("Lid","Pump")):
        side_plate(.048,0,0,2.052,2.044,.065,.113,DARK)
        for t in (-1,1):
            box((.092,0,t*.918),(.129,1.996,.088),STEEL)
            box((.188,0,t*.913),(.066,1.87,.041),INK)
        if index==0:
            for i in range(4):
                u=(i-1.5)*.479
                a=(.238,u,0)
                lathe(a,[(-.839,.081),(-.787,.137),(-.719,.158),(.617,.158),(.711,.14),(.76,.074)],ORANGE,28)
                for z,r,h,m in [(-.868,.068,.094,STEEL),(-.772,.156,.051,STEEL),(-.598,.171,.112,BLACK),
                                (.369,.17,.109,BLACK),(.647,.158,.061,ALLOY),(.736,.074,.171,STEEL),(.814,.104,.047,BLACK)]:
                    cyl(a,r,z,z+h,m,28)
                for z in (-.579,-.492,.384,.471):
                    box((.392,u,z+.01),(.052,.098,.036),BLACK)
                    pipe((.404,u,z+.01),(.429,u,z+.01),.014,STEEL,6)
                    cyl(a,.174,z,z+.016,ALLOY,28)
                pipe((.246,u-.127,.816),(.246,u+.125,.816),.022,ALLOY)
                box((.396,u,-.032),(.014,.117,.208),WHITE)
                for j in range(5):
                    box((.405,u,-.087+j*.021),(.006,.078 if j%2 else .05,.012),BLACK)
                box((.405,u,.035),(.008,.053,.051),INK)
        else:
            for t in (-1,1):
                for i in range(4):
                    u=(i-1.5)*.476
                    for a,b,r,m in [(.063,.26,.177,BLACK),(.237,.319,.161,STEEL),(.313,.35,.144,DARK)]:
                        pipe((a,u,t*.661),(b,u,t*.661),r,m,20)
                    box((.354,u,t*.661),(.018,.156,.041),BLUE)
                box((.279,0,t*.433),(.391,1.961,.067),STEEL)
                pipe((.192,t*.307,0),(.192,t*.91,0),.18,STEEL,24)
                for u in (.509,.786):
                    pipe((.192,t*u,0),(.192,t*(u+.074),0),.217,ORANGE,20)
            for a,b,r,m in [(.053,.302,.42,INK),(.28,.361,.397,ALLOY),(.359,.398,.336,BLACK),
                            (.389,.404,.292,STRIP),(.404,.433,.273,INK),(.426,.481,.118,ALLOY)]:
                pipe((a,0,0),(b,0,0),r,m,36)
            for i in range(16):
                a=tau*i/16
                pipe((.352,.364*cos(a),.364*sin(a)),(.385,.364*cos(a),.364*sin(a)),.021,INK,6)
        box((.399,0,-.96),(.073,1.23,.131),BLACK)
        finish(name,.004)


def drum(x,y,r):
    a=(x,y,0)
    lathe(a,[(.069,r*.91),(.187,r),(.393,r),(.452,r*.91),(2.661,r*.91),(2.74,r),(3.041,r),(3.249,r*.79)],BLACK,48)
    for z,b,t,m in [(.21,.98,.061,ALLOY),(.368,1.,.04,HOT),(.418,1.008,.209,WHITE),
                    (.67,.93,.12,STEEL),(.872,.968,.04,STRIP),(1.01,1.031,.118,PORCELAIN),
                    (1.25,1.015,.046,ALLOY),(1.63,1.021,.18,WHITE),(1.913,.976,.62,PORCELAIN),
                    (2.561,.991,.061,STEEL),(2.77,.985,.036,HOT),(2.841,1.02,.216,WHITE)]:
        cyl(a,r*b,z,z+t,m,48)
    for k in range(10):
        theta=k*tau/10
        for z in (.597,1.21,2.638):
            box((x+r*cos(theta),y+r*sin(theta),z),(.057,.092,.102),BLACK,theta)
    for pos,w,h,d,m in [(.944,.67,.491,.161,BLACK),(1.044,.582,.401,.076,STEEL),
                         (1.103,.524,.355,.071,INK),(1.15,.473,.289,.034,7)]:
        side_plate(x-pos*r,y,2.199,w,h,d,.084,m)
    for t in (-1,1):
        box((x-1.189*r,y,2.205+t*.171),(.026,.29,.023),STRIP)
    # Tilted local pressure gauge, bordered by a white cast shell.
    k=len(V)
    side_plate(0,0,0,.664,.391,.113,.054,PORCELAIN)
    side_plate(-.069,0,0,.597,.342,.038,.033,BLACK)
    side_plate(-.094,0,0,.543,.299,.022,.031,7)
    for j in range(18):
        theta=tau*j/18
        box((-.113,.092+.106*cos(theta),.106*sin(theta)),(.008,.015,.013),BLUE)
    for j in range(6):
        box((-.112,-.129,.097-j*.039),(.007,.142 if j%2 else .081,.014),BLUE if j!=4 else STRIP)
    for i in range(k,len(V)):
        V[i]=Vector((x-r-.079,y,1.456))+Matrix.Rotation(.714,3,'Y')@V[i]

def outfitting(finish):
    for y in (-2.591,-4.679):
        framing(3.684,y,2.01,STRIP)
        for i in range(9):
            side_plate(4.451,y,.571+i*.236,1.816,.194,.134,.043,9)
            box((4.36,y,.561+i*.236),(.052,1.426,.032),INK)
    for y in (-1.539,-3.643,-5.736):
        side_plate(3.728,y,1.529,.29,2.97,.587,.093,WHITE)
        box((3.414,y,1.557),(.068,.176,2.268),INK)
        for k in (-1,1):
            box((3.367,y,1.563+k*.748),(.035,.056,.686),STRIP)
        for z in (.26,2.745):
            side_plate(3.644,y,z,.406,.283,.656,.049,STEEL)
    # Winch set into a shielded vertical tank.
    a=(4.29,-4.679,0)
    cyl(a,.534,.303,2.663,BLACK,44)
    for z,r,h,m in [(.38,.575,.165,PORCELAIN),(.55,.559,.034,HOT),(1.748,.564,.063,ALLOY),
                    (1.855,.584,.467,WHITE),(2.341,.562,.058,STRIP),(2.462,.578,.133,ALLOY)]:
        cyl(a,r,z,z+h,m,44)
    side_plate(3.725,-4.68,2.077,.932,.242,.121,.047,BLACK)
    for t in (-1,1):
        pipe((3.786,-4.679+.685*t,.397),(3.786,-4.679+.685*t,2.576),.085,STEEL,16)
        for z in (.747,1.545,2.182):
            cyl((3.786,-4.679+.685*t,0),.104,z,z+.104,ORANGE)
    drum(4.107,-.763,.671)
    drum(4.061,-6.564,.704)
    # Facings on the vestibule and the aft of the flight computer.
    for s in (-1,1):
        for j in range(2):
            z=.823+1.487*j
            rim(3.654,2.26+1.34*s,z,1.804,1.29,.109,.137,PORCELAIN)
            rim(3.654,2.26+1.413*s,z,1.581,1.121,.057,.091,BLACK)
            rim(3.654,2.26+1.458*s,z,1.494,1.049,.061,.084,9)
            for k in range(8):
                box((3.654-.497+k*.14,2.26+1.499*s,z-.343),(.071,.032,.236),INK)
            box((3.654,2.26+1.502*s,z+.403),(.438,.035,.043),STRIP)
        for x in (2.78,4.522):
            box((x,2.26+1.426*s,1.589),(.077,.058,2.836),STEEL)
    start=len(V)
    rim(-2.22,.727,1.625,2.909,1.062,.131,.148,PORCELAIN)
    rim(-2.22,.819,1.625,2.613,.924,.067,.093,BLACK)
    for j in range(3):
        x=-3.074+j*.854
        rim(x,.877,1.625,.786,.876,.077,.102,9)
        for k in range(9):
            box((x,.927,1.32+k*.072),(.618,.032,.041),INK)
        box((x,.93,1.987),(.356,.024,.041),ICE)
    dispatch_frame(start)
    finish("Service",.006)


def suit_cover(finish):
    # A segmented roll-away shutter on circular tracks around the stationary suit.
    for z,r,h,m in [(.149,.799,.122,BLACK),(.279,.801,.058,ALLOY),
                    (2.569,.778,.078,BLACK),(2.65,.793,.048,ALLOY)]:
        cyl((3.91,-2.6,0),r,z,z+h,m,52)
    finish("Rails",.006)
    def shell(z,h,r,mat):
        start=len(V)
        for i in range(33):
            a=pi+1.24*(i/16-1.)
            for radius,level in [(r-.042,z),(r,z),(r,z+h),(r-.042,z+h)]:
                V.append(Vector(polar(a,radius,level)))
            if i==0: continue
            j=start+4*i
            for k in range(4):
                t=(k+1)%4
                face([j-4+k,j+k,j+t,j-4+t],mat,k%2==1)
        face([start+i for i in range(4)],mat)
        face([len(V)-1-i for i in range(4)],mat)
    shell(.34,2.214,.694,DARK)
    for z,h,r,m in [(.358,.053,.728,STEEL),(.433,.062,.719,9),(.524,.149,.727,WHITE),
                    (.721,.029,.712,STRIP),(.797,.061,.712,ALLOY),(.881,.087,.708,BLACK),
                    (.979,.261,.734,PORCELAIN),(1.276,.088,.729,STEEL),(1.506,.064,.754,BLACK),
                    (1.576,.121,.745,WHITE),(1.713,.054,.722,ALLOY),(1.814,.518,.719,WHITE),
                    (2.369,.074,.732,STEEL),(2.46,.061,.718,BLACK)]:
        shell(z,h,r,m)
    for t in (-1,1):
        a=pi+t*1.198
        panel(a,.714,1.43,.059,2.124,BLACK,.093)
        for z in (.529,1.109,1.94):
            panel(a,.778,z,.042,.246,STRIP,.031)
        for z in (1.061,1.854,2.294):
            for i in range(4):
                alpha=pi+t*(.63+.098*i)
                pipe(polar(alpha,.713,z),polar(alpha,.732,z),.015,INK,6)
    for x,w,h,d,m in [(-.704,.64,.442,.106,BLACK),(-.768,.573,.381,.061,ALLOY),
                       (-.806,.514,.347,.036,INK),(-.83,.444,.278,.021,7)]:
        side_plate(x,0,2.062,w,h,d,.091,m)
    box((-.857,0,2.223),(.018,.286,.018),STRIP)
    box((-.856,0,1.904),(.021,.132,.013),STRIP)
    start=len(V)
    side_plate(0,0,0,.643,.38,.108,.042,WHITE)
    side_plate(-.065,0,0,.591,.336,.039,.037,INK)
    side_plate(-.088,0,0,.534,.28,.021,.029,7)
    for i in range(32):
        a=tau*i/32
        box((-.103,.082+.105*cos(a),.105*sin(a)),(.007,.01,.012),BLUE)
        if i%2: box((-.103,.082+.074*cos(a),.074*sin(a)),(.007,.021,.018),5)
    for i in range(5):
        box((-.102,-.141,.089-i*.043),(.009,.153 if i%2 else .098,.014),BLUE if i else ICE)
    for i in range(start,len(V)):
        V[i]=Vector((-.774,.034,1.344))+Matrix.Rotation(.673,3,'Y')@V[i]
    for t in (-1,1):
        for h in (.664,1.752,2.456):
            a=pi+t*.918
            panel(a,.746,h,.116,.094,BLACK,.055)
            pipe(polar(a,.758,h),polar(a,.789,h),.024,ALLOY,6)
        for i in range(3):
            panel(pi+t*.721,.724,2.035+.08*i,.092,.035,9,.033)
    finish("Shutter",.004)

def gantry(finish):
    # Tie the roof braces into the window pillars and shield the avionics.
    for s in (-1,1):
        for y in (.116,2.116,4.116,6.116):
            box((s*4.549,y,2.882),(.326,.268,.24),BLACK)
            box((s*4.782,y,3.233),(.266,.191,.909),STEEL)
            box((s*4.56,y,2.787),(.344,.164,.038),ICE if s<0 else STRIP)
            box((s*4.607,y,2.965),(.406,.261,.301),9)
            box((s*4.606,y,2.818),(.418,.257,.049),ALLOY)
            pipe((s*4.58,y,2.928),(s*4.738,y,3.644),.069,STEEL)
            box((s*4.516,y,2.954),(.263,.277,.077),ORANGE)
        for x in (2.282,2.769):
            pipe((s*x,4.112,.602),(s*x,6.12,.602),.072,STEEL,12)
            for y in (4.248,5.944):
                box((s*x,y,.329),(.163,.19,.587),DARK)
        for y in (4.413,5.671):
            side_plate(s*3.936,y,.46,1.168,.768,.732,.092,BLACK)
            side_plate(s*3.572,y,.46,1.071,.654,.084,.085,PORCELAIN)
            for j in range(7):
                box((s*3.513,y-.35+j*.111,.491),(.041,.062,.372),INK)
            box((s*3.51,y,.223),(.037,.651,.044),STRIP if s>0 else ICE)
        # Cheek panels either side of the main throttle pedestal.
        rim(s*1.817,4.418,.405,.738,.524,.227,.081,WHITE)
        rim(s*1.817,4.289,.405,.634,.414,.051,.056,BLACK)
        for j in range(6):
            box((s*(1.598+j*.086),4.254,.41),(.041,.043,.286),9)
        box((s*1.22,4.016,.496),(.214,.071,.047),STRIP)
        for i in range(6):
            box((s*1.224,4.047,.209+i*.038),(.318,.163,.019),ALLOY)
    for z in (.145,.469):
        rim(0,4.021,z,1.913,.084,.106,.032,STEEL)
    rim(0,4.124,.329,1.994,.557,.142,.08,DARK)
    for i in range(10):
        box((-.854+i*.188,4.03,.333),(.117,.067,.157),9 if i%3 else BLACK)
        box((s*4.51,3.161,2.906),(.121,6.1,.138),BLACK)
        box((s*4.477,3.161,2.885),(.109,5.996,.034),STEEL)
        for y in (.92,3.62,6.16):
            box((s*4.52,y,2.929),(.195,.204,.228),ALLOY)
    finish("Gantry",.006)
