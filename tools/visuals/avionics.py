"""Flight deck instruments. Coordinates in metres, Blender +Y toward the bow."""
from rocket_parts import *
from bridge_mk2 import rim, dispatch_frame
from orbital_bay import plate, BLACK, STEEL, INK, ALLOY, DARK, SEAL

CYAN,BLUE,FIRE,SCREEN,SLATE=range(27,32)

def finish_set():
    mats.extend([
        material("Arc",(.012,.288,1.),.05,.17,3.55),
        material("Ion",(.004,.112,.8),.12,.22,2.4),
        material("Ignition",(1.,.159,.006),.08,.24,3.61),
        material("Obsidian",(.002,.006,.013),.3,.145),
        material("Machined",(.102,.132,.18),.7,.3)])

def tilt(start,angle,origin):
    rot=Matrix.Rotation(angle,3,'X')
    for i in range(start,len(V)):
        V[i]=Vector(origin)+rot@V[i]

def bezel(w,h,helm):
    # All measurements relative to the glass plane. The front is at y=0.
    for dw,dh,d,y,r,m in [(.29,.213,.212,.159,.124,SLATE),
                           (.264,.18,.13,.089,.111,BLACK),
                           (.202,.149,.081,.048,.101,ALLOY),
                           (.184,.134,.071,.04,.098,INK),
                           (.126,.098,.039,.023,.076,DARK),
                           (.058,.052,.025,.014,.056,SCREEN)]:
        rim(0,y,0,w+dw,h+dh,d,r,m)
    for s in (-1,1):
        for t in (-1,1):
            x=s*(w/2+.088)
            z=t*(h/2-.078)
            start=len(V)
            box((0,0,0),(.096,.124,.247),SLATE)
            box((0,-.071,0),(.067,.029,.238),BLACK)
            box((.008*s,-.09,0),(.016,.017,.183),FIRE if t<0 else CYAN)
            for i in range(start,len(V)):
                V[i]=Vector((x-s*.032,.049,z+t*.073))+Matrix.Rotation(-s*t*.785,3,'Y')@V[i]
            rim(s*(w/2-.155),.03,t*(h/2+.066),.275,.084,.093,.029,SLATE)
            for k in range(2):
                u=s*(w/2-.212+k*.082)
                pipe((u,-.028,t*(h/2+.066)),(u,.002,t*(h/2+.066)),.014,INK,6)
            rim(s*(w*.276),.012,t*(h/2+.072),.411,.049,.078,.016,BLACK)
            for j in range(3):
                box((s*(w*.276-.117+j*.104),-.031,t*(h/2+.074)),(.087,.012,.009),CYAN if j==0 else (FIRE if j==1 else STEEL))
            for j in range(4):
                box((s*(w*.131+j*.027),-.007,t*(h/2+.048)),(.014,.019,.027),STEEL)
        rim(s*(w*.5+.091),.028,0,.074,h*.67,.123,.032,DARK)
        for k in range(5):
            box((s*(w*.5+.093),-.04,-.089+.044*k),(.039,.017,.024),STEEL if k!=3 else BLUE)
    if not helm:
        rim(0,.01,h/2+.071,.326,.091,.119,.032,SLATE)
        rim(0,-.042,h/2+.071,.248,.055,.039,.021,INK)
        for i in range(8):
            box((-.08+i*.023,-.067,h/2+.073),(.005,.011,.012 if i%2 else .019),CYAN)
    rim(0,.017,-h/2-.057,.501,.068,.071,.023,DARK)
    box((0,-.026,-h/2-.056),(.324,.014,.012),BLUE if not helm else CYAN)

def terminal(finish):
    finish_set()
    bezel(2.72,.884,False)
    tilt(0,0,(-2.22,.212,1.625))
    for s in (-1,1):
        x=-2.22+s*1.086
        rim(x,.422,.608,.28,1.149,.433,.076,SLATE)
        rim(x,.185,.6,.176,1.081,.058,.049,BLACK)
        pipe((x,.137,.118),(x,.137,.887),.051,ALLOY,16)
        for z in (.197,.636,.962):
            cyl((x,.137,0),.059,z,z+.048,DARK)
        box((x,.5,.097),(.437,1.08,.133),BLACK)
        rim(x,.341,1.031,.422,.065,.253,.023,INK)
        box((x,.2,1.031),(.178,.033,.016),FIRE)
    rim(-2.22,.506,.546,1.954,.726,.586,.084,DARK)
    for j in range(9): box((-2.22,.19,.319+j*.053),(1.43,.052,.021),STEEL)
    plate(-2.22,.153,.846,2.922,1.176,.082,.096,SLATE)
    for s in (-1,1):
        for j in range(4):
            x=-2.22+s*(1.334-j*.095)
            box((x,-.44,.864),(.076,.021,.017),CYAN if j<3 else FIRE)
    dispatch_frame(0)
    finish("Instruments",.0035)

def duct(side):
    # Recessed turbofan with illuminated sectors in the outer and inner collars.
    x=1.938*side
    start=len(V)
    for r,y,m in [(.293,.089,SLATE),(.275,.062,INK),(.256,.034,ALLOY),
                  (.244,.011,DARK),(.206,-.02,BLACK),(.184,-.039,INK),
                  (.162,-.045,FIRE),(.146,-.052,STEEL),(.135,-.058,INK)]:
        pipe((0,.221,0),(0,y,0),r,m,48)
    for i in range(36):
        a=tau*i/36
        if i%12<8:
            pipe((.227*cos(a),-.004,.227*sin(a)),(.227*cos(a+.181),-.004,.227*sin(a+.181)),.009,CYAN)
        if i%3==0:
            pipe((.086*cos(a+.34),-.064,.086*sin(a+.34)),(.133*cos(a),-.064,.133*sin(a)),.009,ALLOY)
            pipe((.287*cos(a),.067,.287*sin(a)),(.287*cos(a),.091,.287*sin(a)),.011,INK,6)
        if i%6==0:
            pipe((.144*cos(a),-.061,.144*sin(a)),(.179*cos(a),-.061,.179*sin(a)),.009,BLACK)
        pipe((.19*cos(a),-.044,.19*sin(a)),(.191*cos(a),-.027,.191*sin(a)),.009,STEEL)
    for r,y,m in [(.085,-.067,BLACK),(.07,-.074,SLATE),(.054,-.082,DARK)]:
        pipe((0,0,0),(0,y,0),r,m,24)
    tilt(start,-.458,(x,4.524,1.029))

def helm(finish):
    bezel(2.048,.63,True)
    tilt(0,-.49,(0,4.49,1.061))
    rim(0,5.17,.515,4.18,1.,1.306,.212,DARK)
    rim(0,4.939,.837,2.352,.797,.61,.094,BLACK)
    plate(0,4.563,.588,4.272,1.605,.144,.158,SLATE)
    plate(0,4.484,.671,4.186,1.536,.047,.145,INK)
    for s in (-1,1):
        duct(s)
        rim(s*1.755,4.953,.976,1.042,.773,.577,.155,DARK)
        for t in (-1,1):
            for j in range(2):
                cyl((s*(1.657+t*.353),4.723+j*.372,0),.023,1.386,1.397,INK,6)
        rim(s*1.666,4.686,1.324,.537,.111,.198,.032,BLACK)
        for t in (-1,1):
            for x in (1.84,2.053):
                cyl((s*x,4.122+t*.19,0),.031,.699,.72,ALLOY,6)
        for k in range(7):
            x=s*(1.412+.086*k)
            box((x,4.933,1.398),(.047,.281,.027),BLACK)
        rim(s*1.512,4.602,1.011,.231,.631,.166,.064,SLATE)
        for j in range(8):
            box((s*1.512,4.502,.813+.058*j),(.129,.038,.03),INK)
        for k in range(2):
            box((s*1.512,4.481,.795+.42*k),(.059,.025,.02),FIRE)
        rim(s*1.657,4.91,1.361,.814,.054,.559,.024,STEEL)
        box((s*1.657,4.614,1.359),(.343,.029,.014),FIRE)
        for k in range(3):
            u=s*1.309
            z=.884+k*.122
            rim(u,4.544,z,.161,.104,.179,.023,BLACK)
            rim(u,4.439,z,.118,.074,.054,.016,9)
            box((u,4.406,z),(.066,.011,.013),CYAN if k==1 else FIRE)
        for x,w in [(.403,.169),(.702,.334),(.973,.132)]:
            plate(s*x,4.014,.711,w,.542,.054,.031,SLATE)
            for j in range(3):
                y=3.832+j*.173
                plate(s*x,y,.763,w-.024,.133,.066,.019,BLACK)
                for k in (-1,1):
                    box((s*x+k*w*.176,y,.801),(w*.214,.023,.011),CYAN if x>.5 else FIRE)
                    if x<.5: box((s*x+k*w*.176,y+.041,.802),(w*.214,.018,.011),FIRE)
        plate(1.161*s,4.207,.717,.528,.639,.081,.119,SLATE)
        for z,r,h,m in [(.751,.267,.046,INK),(.797,.234,.026,STEEL),(.823,.217,.024,FIRE),
                        (.847,.22,.038,BLACK),(.885,.172,.022,CYAN),(.907,.167,.031,SEAL)]:
            cyl((1.161*s,4.207,0),r*.845,z,z+h,m,40)
        for j in range(8):
            x=s*(1.523+j*.073)
            box((x,4.144,.708),(.051,.433,.039),STEEL)
            box((x,4.063,.732),(.027,.101,.012),BLUE if j<4 else BLACK)
        for j in range(14):
            a=tau*j/14
            cyl((1.161*s+.205*cos(a),4.207+.205*sin(a),0),.013,.792,.807,ALLOY,6)
    plate(0,4.018,.714,.551,.574,.064,.043,BLACK)
    plate(0,4.061,.751,.482,.366,.054,.041,STEEL)
    plate(0,4.039,.785,.43,.305,.018,.035,SCREEN)
    for k in (-1,1):
        for j in range(4):
            box((k*(.116+j*.019),4.031,.8),(.008,.08+j*.026,.008),BLUE)
        for j in range(6):
            box((k*.083,3.951+j*.028,.799),(.012,.008,.008),CYAN if j==3 else STEEL)
    plate(0,4.03,.806,.123,.192,.017,.031,BLACK)
    for i in range(3):
        for s in (-1,1):
            pipe((0,4.104-i*.045,.82),(s*.039,4.064-i*.045,.82),.006,CYAN if i==0 else BLUE)
    box((0,4.194,.801),(.291,.037,.021),CYAN)
    # Stepped recessed hood between the radar and the windscreen.
    plate(0,4.99,1.34,2.088,.682,.057,.086,BLACK)
    for s in (-1,1):
        for j in range(3):
            plate(s*(.29+j*.277),4.716,1.372,.237,.066,.015,.013,SLATE)
            for k in (-1,1):
                cyl((s*(.29+j*.277)+k*.084,4.716,0),.012,1.379,1.386,INK,6)
    for i in range(13):
        box((-.876+i*.146,4.955,1.37),(.116,.266,.018),INK)
    finish("Stations",.003)
    for s,key in [(-1,"StickL"),(1,"StickR")]:
        lathe((0,0,0),[(-.052,.128),(.011,.148),(.062,.113),(.102,.098),(.239,.084),
                        (.32,.111),(.365,.119)],SEAL,32)
        for z in (.013,.045,.089,.308):
            cyl((0,0,0),.146-z*.09 if z<.06 else .113,z,z+.015,BLACK,28)
        for j in range(5):
            box((s*.083,-.043,.121+.036*j),(.026,.05,.018),FIRE if j<2 else SLATE)
        for i in range(7):
            cyl((0,0,0),.102-.002*i,.104+.022*i,.114+.022*i,DARK,24)
        rim(0,-.093,.204,.099,.156,.014,.028,BLACK)
        for i in range(4):
            box((0,-.103,.164+i*.026),(.067,.009,.009),SLATE)
        # Angled thumb rest with a recessed repeater screen and a guarded trigger.
        start=len(V)
        rim(0,.015,0,.333,.301,.157,.075,BLACK)
        rim(0,-.058,0,.317,.288,.062,.066,STEEL)
        rim(0,-.087,0,.292,.256,.039,.051,DARK)
        rim(s*.047,-.11,.041,.131,.118,.025,.019,SLATE)
        rim(s*.047,-.125,.041,.116,.099,.009,.012,SCREEN)
        for i in range(4):
            box((s*.045,-.133,.075-i*.021),(.086 if i%2==0 else .046,.007,.008),CYAN if i!=2 else BLUE)
        rim(s*.042,-.119,-.076,.148,.073,.043,.018,INK)
        rim(s*.042,-.147,-.076,.102,.045,.025,.009,FIRE)
        for i in range(3):
            z=.089-i*.074
            x=-s*.084
            for r,y,m in [(.034,-.121,STEEL),(.028,-.143,INK),(.017,-.15,[14,ALLOY,CYAN][i])]:
                pipe((x,-.101,z),(x,y,z),r,m,16)
        box((s*.151,-.053,0),(.016,.034,.128),FIRE)
        for k in range(3):
            box((s*.139,.011,.04-.034*k),(.042,.091,.012),ALLOY)
        for k in (-1,1):
            pipe((s*.101,-.111,k*.111),(s*.101,-.125,k*.111),.007,ALLOY,6)
        for j in range(6):
            box((s*(.011+.014*j),-.133,.038),(.008,.006,.008+j*.003),BLUE)
        tilt(start,-.783,(0,0,.403))
        for i in range(len(V)):
            V[i]=Matrix.Rotation(s*-.147,3,'Y')@V[i]
            V[i].x*=.742
            V[i].y*=.756
        finish(key,.002)
