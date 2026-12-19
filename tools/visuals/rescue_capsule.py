"""SAR-02, rescue skiff in local metres. +Y forward, Z up, zero at docking saddle."""
from rocket_parts import *
from bridge_mk2 import rim
from orbital_bay import plate, side_plate, ORANGE, WHITE, PORCELAIN, ICE, STRIP
from avionics import tilt, BLACK, STEEL, INK, ALLOY, DARK, SEAL, CYAN, BLUE, FIRE, SCREEN, SLATE

def shell(x, sections,mat):
    # Longitudinal loft with four chamfered chines. (station, half beam, keel, roof, chamfer)
    prev=None
    for y,r,b,t,c in sections:
        ring=[]
        for u,v in [(-r+c,b),(r-c,b),(r,b+c),(r,t-c),(r-c,t),(-r+c,t),(-r,t-c),(-r,b+c)]:
            ring.append(len(V))
            V.append(Vector((x+u,y,v)))
        if prev is None: face(ring,mat)
        else:
            for j in range(8):
                face([prev[j-1],ring[j-1],ring[j],prev[j]],mat)
        prev=ring
    face(prev[::-1],mat)

def axial(x,z,a,b,r,m,n=32):
    pipe((x,a,z),(x,b,z),r,m,n)

def stud(x,y,z):
    cyl((x,y,0),.021,z,z+.012,INK,8)
    cyl((x,y,0),.013,z+.011,z+.018,ALLOY,6)

def nozzle(x,y,z,r):
    # Refractory shroud, machined lip, turbine vanes and an inset emitter.
    for a,b,w,m in [(0,1.08,1.01,BLACK),(-.116,.02,.94,ALLOY),(-.19,-.109,.913,INK),
                    (-.24,-.184,.809,BLUE),(-.253,-.234,.742,CYAN),(-.27,-.245,.503,ICE)]:
        axial(x,z,y+a*r,y+b*r,r*w,m,40)
    for i in range(28):
        a=tau*i/28
        p=x+.987*r*cos(a)
        q=z+.987*r*sin(a)
        axial(p,q,y-.072*r,y+.773*r,r*.062,SLATE if i%4 else STEEL,8)
    for i in range(3):
        axial(x,z,y+(.82+.111*i)*r,y+(.88+.111*i)*r,r*1.082,ALLOY if i==0 else BLACK)

def body(finish):
    shell(0,[(-1.788,.506,-.29,.772,.164),(-1.28,.738,-.487,.925,.218),(-.622,.817,-.607,.884,.193),
             (.806,.817,-.607,.884,.193),(1.228,.728,-.398,.794,.151),(1.576,.433,-.145,.546,.102)],DARK)
    for y,l in [(-.767,.74),(.029,.783),(.839,.738)]:
        shell(0,[(y-l/2,.83,-.579,.859,.193),(y+l/2,.83,-.579,.859,.193)],WHITE)
        for s in (-1,1):
            side_plate(s*.833,y,.194,l-.084,.702,.042,.084,PORCELAIN)
            for k in (-1,1):
                pipe((s*.844,y+k*.212,.429),(s*.867,y+k*.212,.429),.021,BLACK,6)
            side_plate(s*.857,y,.041,l*.56,.087,.021,.022,BLACK)
            for k in range(6):
                box((s*.871,y-.132+.053*k,.04),(.014,.028,.052),STEEL)
    # Reactor fairing, lifeboat spine and aft air intake
    shell(0,[(-1.844,.535,-.287,.753,.147),(-1.579,.602,-.382,.91,.168),(-1.167,.812,-.522,.961,.181)],WHITE)
    shell(0,[(-1.477,.558,.623,.964,.128),(-1.048,.715,.627,1.21,.117),(-.719,.71,.618,1.247,.135)],ORANGE)
    plate(0,-1.029,1.222,.862,.441,.08,.063,BLACK)
    for i in range(6): box((0,-1.197+i*.065,1.267),(.746,.033,.036),ALLOY)
    rim(0,-1.843,.348,1.119,1.087,.153,.197,BLACK)
    nozzle(0,-2.208,.324,.488)
    rim(0,-1.699,.929,.726,.26,.267,.082,ORANGE)
    rim(0,-1.858,.93,.579,.161,.08,.046,INK)
    for i in range(7):
        box((-.216+i*.072,-1.905,.936),(.043,.024,.024),CYAN if i<5 else ALLOY)
    # Paired outboard thrusters sit on telescopic rails.
    for s in (-1,1):
        x=s*1.194
        shell(x,[(-2.01,.188,.041,.396,.063),(-1.65,.204,-.004,.468,.074),(-.571,.213,-.032,.518,.091),
                 (.967,.211,-.014,.487,.069),(1.295,.177,.024,.414,.058)],BLACK)
        nozzle(x,-2.103,.226,.194)
        for k in (-1,1):
            axial(x+.113*k,.422,-1.881,1.112,.045,STEEL,14)
            axial(x+.113*k,.034,-1.812,1.129,.048,DARK,14)
        for y in (-1.823,-.956,.688,1.011):
            rim(x,y,.228,.451,.542,.119,.084,ORANGE if y<1. else ALLOY)
            for t in (-1,1): stud(x+t*.129,y,.5)
        for y in (-1.411,.668):
            rim(s*.886,y,.254,.785,.354,.432,.071,BLACK)
            rim(s*.935,y,.276,.719,.331,.277,.056,WHITE)
            box((s*.938,y,.46),(.452,.124,.058),STEEL)
        shell(x,[(-.86,.237,-.096,.546,.082),(.501,.237,-.096,.546,.082),(.966,.212,-.042,.496,.073)],SLATE)
        side_plate(s*1.447,-.21,.247,1.222,.471,.053,.069,DARK)
        for j in range(3):
            y=-.667+j*.451
            plate(x,y,.558,.363,.41,.057,.043,WHITE if j==2 else BLACK)
            for t in (-1,1): stud(x+t*.115,y,.59)
            side_plate(s*1.483,y,.243,.31,.267,.038,.034,9)
            for k in range(4):
                box((s*1.509,y-.091+.061*k,.251),(.018,.028,.182),INK)
        # Maneuvering jets and running lights on both flanks.
        rim(s*1.431,-.494,.203,.508,.569,.702,.088,ORANGE)
        side_plate(s*1.699,-.494,.221,.606,.464,.08,.079,BLACK)
        for r,d,m in [(.197,.076,STEEL),(.17,.115,INK),(.126,.133,BLUE),(.078,.149,CYAN)]:
            pipe((s*1.711,-.493,.228),(s*(1.71+d),-.493,.228),r,m,24)
        plate(s*1.454,-.494,.507,.348,.574,.054,.039,BLACK)
        plate(s*1.454,-.664,.542,.246,.112,.026,.016,ICE)
        shell(s*.777,[(-1.981,.105,.262,.486,.044),(-1.048,.213,.179,.809,.086),(-.697,.147,.289,.811,.063)],WHITE)
        axial(s*.87,.412,-2.019,-.847,.085,BLACK)
        for k in range(3): axial(s*.87,.412,-1.87+k*.12,-1.82+k*.12,.105,ORANGE,16)
        for k in range(4):
            box((s*.84,.559-.206*k,.668),(.041,.074,.222),ORANGE)
        axial(s*.621,.337,1.018,1.551,.123,BLACK)
        axial(s*.621,.337,1.542,1.573,.092,ICE)
        side_plate(s*.832,-1.141,.732,.763,.193,.067,.039,BLACK)
        box((s*.877,-1.173,.732),(.034,.457,.037),CYAN)
        for y in (-.644,.734):
            rim(s*.665,y,.847,.261,.323,.196,.059,SLATE)
            stud(s*.722,y,1.011)
        box((s*.459,.033,-.586),(.198,1.716,.121),BLACK)
        side_plate(s*.848,.03,.881,.583,.161,.033,.023,INK)
        for k in (-1,1):
            pipe((s*.86,.03+k*.254,.881),(s*.874,.03+k*.254,.881),.016,STEEL,8)
    # Flexible whip and blue running marks along the beacon pedestal.
    for z,r,h,m in [(.708,.086,.34,BLACK),(1.045,.061,.084,ORANGE),(1.126,.034,.283,ALLOY),
                    (1.408,.013,.788,BLACK),(2.193,.022,.041,FIRE)]:
        cyl((-.641,-1.376,0),r,z,z+h,m,12)
    finish("Tug",.006)

def cockpit(finish):
    # Recessed pilot chair, padded harness and headrest.
    rim(0,-.55,1.219,1.366,1.066,.262,.171,DARK)
    rim(0,-.689,1.502,1.068,.388,.096,.073,BLACK)
    rim(0,-.738,1.51,.895,.293,.051,.056,STEEL)
    rim(0,-.766,1.51,.813,.249,.031,.04,INK)
    for k in range(13):
        box((-.339+.0565*k,-.791,1.557),(.027,.02,.066),ALLOY)
    for k in range(5): box((-.24+k*.12,-.789,1.457),(.074,.018,.02),CYAN if k!=2 else FIRE)
    for s in (-1,1):
        axial(s*.472,1.51,-.749,-.725,.026,STEEL,6)
    rim(0,-.408,1.229,1.162,.913,.167,.141,SLATE)
    rim(0,-.328,1.228,.891,.732,.155,.118,SEAL)
    rim(0,-.298,1.516,.651,.233,.186,.08,BLACK)
    plate(0,-.048,.856,.877,.691,.143,.098,SEAL)
    for s in (-1,1):
        pipe((s*.206,-.208,1.478),(s*.342,-.197,.913),.046,ORANGE,12)
        box((s*.277,-.134,1.147),(.109,.041,.135),ALLOY)
        side_plate(s*.725,-.106,.887,1.23,.331,.223,.086,WHITE)
        plate(s*.681,-.034,1.017,.241,1.13,.122,.042,DARK)
        plate(s*.663,.017,1.083,.116,.78,.025,.024,STEEL)
        box((s*.656,.041,1.102),(.021,.531,.017),CYAN)
        box((s*.656,.411,1.102),(.021,.127,.017),FIRE)
        side_plate(s*.767,-.04,1.075,.98,.128,.156,.036,ORANGE)
        for j in range(6): stud(s*.732,-.326+j*.165,1.084)
        # Tilt auxiliary instruments toward the pilot.
        start=len(V)
        for y,w,h,d,m in [(.064,.375,.327,.137,WHITE),(-.002,.341,.306,.068,BLACK),(-.034,.305,.25,.034,ALLOY),
                          (-.054,.283,.221,.025,INK),(-.07,.248,.18,.014,SCREEN)]:
            rim(0,y,0,w,h,d,.036,m)
        if s>0:
            # Schematic of the centre motor and outboard propulsors.
            for j in (-1,0,1):
                x=j*.072
                d=.067 if j==0 else .045
                for t in (-1,1):
                    box((x+t*.02,-.081,0),(.003,.007,d*2),BLUE)
                    box((x,-.081,d*t),(.041,.007,.003),CYAN)
                    box((x+.012*t,-.081,-d-.008),(.008,.007,.011),CYAN)
                for k in range(5): box((x,-.081,.013*k-.026),(.024,.006,.003),CYAN if k<3 else BLUE)
            box((0,-.08,0),(.199,.005,.003),CYAN)
        else:
            for k in range(8):
                x=-.091+.026*k
                box((x,-.081,-.046),(.013,.006,.034+.027*sin(k*.82)),BLUE if k>4 else CYAN)
            for k in range(3):
                box((-.053,-.081,.027+.018*k),(.087-.017*k,.008,.006),CYAN)
            for k in range(18):
                a=tau*k/18
                box((.061+.041*cos(a),-.081,.037+.039*sin(a)),(.007,.006,.006),CYAN)
        box((0,-.041,-.131),(.184,.011,.013),FIRE)
        tilt(start,-.616,(0,0,0))
        for i in range(start,len(V)): V[i]=Vector((s*.694,.764,1.117))+Matrix.Rotation(-s*.41,3,'Z')@V[i]
    # Central glass, perimeter seals, illuminated snap-fit corners.
    start=len(V)
    for y,w,h,d,c,m in [(.118,1.199,.478,.172,.088,SLATE),(.062,1.183,.458,.106,.08,BLACK),
                        (.038,1.129,.423,.064,.071,ALLOY),(.029,1.103,.405,.051,.056,INK),
                        (.017,1.064,.379,.027,.039,SCREEN)]:
        rim(0,y,0,w,h,d,c,m)
    for s in (-1,1):
        for t in (-1,1):
            box((s*.443,.003,t*.207),(.111,.021,.008),CYAN if t==1 else FIRE)
            axial(s*.539,t*.137,-.009,.03,.011,STEEL,6)
    tilt(start,-.427,(0,.771,1.082))
    # Thrust quadrant and double safety rails around the mode keys.
    plate(0,.204,.861,1.046,.788,.155,.104,BLACK)
    plate(0,.269,.956,.338,.541,.096,.061,SLATE)
    for r,z,m in [(.152,1.026,INK),(.126,1.039,ALLOY),(.115,1.045,FIRE),(.103,1.051,BLACK),
                  (.068,1.057,CYAN),(.061,1.062,SCREEN)]:
        cyl((0,.321,0),r,.984,z,m,36)
    for j in range(24):
        a=tau*j/24
        cyl((.137*cos(a),.321+.137*sin(a),0),.005,1.026,1.031,STEEL if j%3 else ICE,8)
    for s in (-1,1):
        plate(s*.237,.266,.948,.121,.442,.165,.029,WHITE)
        plate(s*.237,.21,1.04,.101,.164,.036,.023,DARK)
        for k in range(4):
            box((s*.238,.152+k*.039,1.062),(.074,.015,.013),ALLOY)
        plate(s*.399,.359,.947,.231,.431,.091,.051,SLATE)
        plate(s*.399,.372,1.004,.197,.304,.033,.033,INK)
        for j in range(2):
            box((s*.478,.311+j*.104,1.028),(.014,.046,.017),FIRE if s<0 else CYAN)
    finish("Seat",.0028)
    for s,name in [(-1,"BurnKey"),(1,"TrimKey")]:
        plate(0,0,0,.139,.176,.053,.029,BLACK)
        plate(0,0,.027,.113,.141,.029,.019,ORANGE if s<0 else BLUE)
        for k in range(3):
            box((0,-.038+k*.038,.044),(.082,.012,.008),FIRE if s<0 else CYAN)
        finish(name,.002)

def canopy(finish):
    # The complete canopy travels aft as a single piece, including hand grips.
    for s in (-1,1):
        for x,y,z,u,v,h,r,m in [
                (.739,-.613,.947,.584,-.423,1.951,.073,BLACK),
                (.584,-.423,1.951,.579,.777,1.891,.053,BLACK),
                (.579,.777,1.891,.761,1.114,1.053,.066,BLACK),
                (.761,1.114,1.053,.739,-.613,.947,.059,SLATE),
                (.626,.79,1.884,.801,1.119,1.08,.034,WHITE),
                (.602,.79,1.708,.702,.991,1.23,.014,FIRE)]:
            pipe((x*s,y,z),(u*s,v,h),r,m,10)
        rim(s*.574,.775,1.866,.148,.152,.172,.037,SLATE)
        box((s*.569,.679,1.871),(.061,.034,.014),FIRE)
        pipe((s*.636,.846,1.704),(s*.514,.767,1.636),.032,ALLOY,12)
        pipe((s*.514,.767,1.636),(s*.572,.888,1.302),.038,SEAL,14)
        pipe((s*.572,.888,1.302),(s*.726,1.061,1.215),.031,ALLOY,12)
        axial(s*.678,1.027,-.584,.967,.023,INK)
        for y in (-.542,.818):
            side_plate(s*.751,y,1.02,.148,.203,.093,.032,DARK)
            pipe((s*.784,y,1.041),(s*.818,y,1.041),.029,STEEL,6)
    for y,z in [(-.421,1.951),(.776,1.89)]:
        pipe((-.585,y,z),(.585,y,z),.047,BLACK,14)
        pipe((-.54,y+.014,z+.036),(.54,y+.014,z+.036),.014,ALLOY,12)
    rim(0,.77,1.808,.523,.122,.163,.039,STEEL)
    rim(0,.692,1.808,.481,.105,.112,.032,INK)
    for k in range(6):
        x=(-.18+k*.062 if k<3 else .056+(k-3)*.062)
        box((x,.632,1.808),(.052,.014,.025),SLATE)
    for s in (-1,1):
        pipe((s*.018,.62,1.79),(0,.62,1.825),.0035,ICE,8)
        pipe((s*.009,.62,1.79),(0,.62,1.802),.003,ICE,8)
    finish("Canopy",.003)
    # Padded moving arms, hydraulic collar and latch.
    axial(0,0,0,1.424,.076,STEEL,16)
    for y,l,m in [(.033,.355,DARK),(.387,.091,ORANGE),(.517,.601,WHITE),(1.122,.13,BLACK),(1.269,.168,ORANGE)]:
        rim(0,y+l*.5,0,.191,.19,l,.041,m)
    axial(.087,.077,.321,1.364,.02,ALLOY,10)
    for j in range(3): box((.09,.657+j*.128,0),(.026,.049,.112),BLACK)
    pipe((0,1.426,0),(-.28,1.68,0),.086,SLATE,12)
    cyl((0,1.424,0),.085,-.106,.108,BLACK,16)
    cyl((0,1.424,0),.061,.107,.116,ALLOY,16)
    rim(-.28,1.681,0,.146,.414,.216,.041,WHITE)
    side_plate(-.37,1.681,0,.243,.384,.064,.043,SEAL)
    for z in (-.138,.138): box((-.408,1.681,z),(.018,.161,.033),CYAN)
    finish("Grab",.004)

def build(finish):
    body(finish)
    cockpit(finish)
    canopy(finish)
