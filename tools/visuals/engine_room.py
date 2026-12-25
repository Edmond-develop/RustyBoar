"""Continuous companionway and ventral propulsion bay. Local heights above the service grating."""
from orbital_bay import *
from math import atan2

LEVEL=-3.76
def slab(x,z,y,w,d,h,m):
    box((x,-z,LEVEL+y),(w,d,h),m)

def run(points,r,m,n=16):
    for (x,z,y),(u,v,h) in zip(points,points[1:]):
        pipe((x,-z,LEVEL+y),(u,-v,LEVEL+h),r,m,n)

def disc(x,z,y,r,d,m,n=40):
    pipe((x,-z,LEVEL+y),(x,-z+d,LEVEL+y),r,m,n)

def panel(x,z,y,w,h,d,m,c=.055):
    rim(x,-z,LEVEL+y,w,h,d,c,m)

def stairs():
    # 16 separate nosings and open steps, rounded hand rails.
    for i in range(16):
        z=2.08+(i+.5)*3.33/16
        y=.04-(i+1)*3.8/16
        plate(0,-z,y-.043,2.284,.258,.081,.028,STEEL)
        box((0,-z,y-.002),(2.09,.19,.012),INK)
        for t in range(4): box((0,-z+.072-.044*t,y+.007),(2.066,.015,.009),DARK)
        box((0,-z+.116,y-.006),(2.25,.025,.031),ORANGE)
        for s in (-1,1):
            box((s*.928,-z+.131,y-.024),(.201,.013,.022),STRIP if i%2==0 else WHITE)
    for s in (-1,1):
        x=s*1.178
        for z in [2.023,3.151,4.355,5.493]:
            plate(x,-z,.075,.216,.204,.076,.031,BLACK)
            box((x,-z,.535),(.101,.089,.943),DARK)
            box((x,-z,.766),(.116,.113,.121),ORANGE)
            box((x,-z,.996),(.123,.133,.153),ALLOY)
            box((x,-z+.068,1.01),(.068,.008,.033),ICE)
        for h,m in [(.42,STEEL),(.94,BLACK),(1.051,ORANGE)]:
            pipe((x,-1.993,h),(x,-5.51,h),.045,m)
        box((x,-3.75,.113),(.151,3.6,.128),BLACK)
        box((x,-3.75,.19),(.072,3.49,.018),ORANGE)
        for d in [0,.83]:
            pipe((x,-2.02,.04+d),(x,-5.42,-3.82+d),.061 if d else .11,ORANGE if d else DARK)
        for i in range(5):
            z=2.05+.826*i
            h=.04-i*.94
            pipe((x,-z,h-.15),(x,-z,h+.82),.035,STEEL)
        for z in [2.56,3.74,4.92]:
            box((s*1.25,-z,-.443),(.077,1.15,.88),DARK)
            box((s*1.20,-z,-.327),(.028,.864,.043),ICE)
    for h in [.42,1.054]:
        pipe((-1.18,-5.49,h),(1.18,-5.49,h),.045,ORANGE if h>1 else STEEL)
    # Narrow guard across the far lip.
    box((0,-5.561,.12),(2.44,.103,.15),BLACK)
    box((0,-5.538,-.395),(2.56,.069,.86),STEEL)
    for x in (-.81,0,.81):
        box((x,-5.492,-.37),(.681,.037,.056),ICE)

def structure():
    # Pressure casing and heat shield, also seen from EVA.
    slab(0,5.22,-.147,8.94,7.48,.285,BLACK)
    slab(0,1.62,1.44,8.89,.23,3.06,STEEL)
    slab(0,8.76,1.44,8.89,.33,3.1,BLACK)
    slab(0,8.48,2.934,8.87,.95,.32,BLACK)
    for s in (-1,1):
        slab(s*4.34,5.23,1.39,.31,7.32,3.1,STEEL)
        for j in range(6):
            z=2.2+j*1.205
            side_plate(4.5*s,-z,LEVEL+1.328,1.178,2.674,.143,.135,WHITE if j!=4 else ORANGE)
            slab(4.589*s,z,.462,.079,1.109,.25,DARK)
            for k in range(5): slab(4.64*s,z+.37-.185*k,.45,.045,.099,.156,STEEL)
            slab(4.532*s,z,2.635,.122,1.102,.097,ORANGE)
        for j in range(4):
            plate(s*2.15,-3.-j*1.567,LEVEL-.304,4.21,1.5,.086,.128,STEEL)
        for k in range(3):
            run([(s*4.,1.79,1.91+k*.17),(s*4.,8.58,1.91+k*.17)],.077,[4,STEEL,ORANGE][k])
        for z in [1.894,3.49,5.1,6.7,8.301]:
            slab(s*3.961,z,1.216,.366,.155,2.371,DARK)
            run([(s*3.97,z,2.13),(s*3.41,z,2.68)],.157,ALLOY,8)
            slab(s*3.754,z,1.334,.041,.044,1.16,STRIP)
        for j in range(4):
            z=2.63+j*1.602
            side_plate(s*4.07,-z,LEVEL+1.018,1.516,1.519,.123,.114,WHITE)
            for k in range(11): slab(s*3.986,z-.41+k*.082,1.375,.034,.047,.39,BLACK)
            slab(s*3.58,z,2.591,.52,1.54,.244,STEEL)
            slab(s*3.581,z,2.459,.195,1.244,.031,ICE)
            slab(s*3.478,z,.223,.989,1.532,.426,DARK)
            slab(s*3.42,z,.453,.851,1.455,.072,ALLOY)
            for k in range(6): slab(s*3.32,z-.51+k*.188,.493,.438,.104,.01,INK)
        for x,m in [(1.477,STEEL),(1.716,4),(2.719,STEEL),(2.899,DARK)]:
            run([(s*x,1.84,2.611),(s*x,8.477,2.611)],.084,m)
            for z in [2.6,4.1,5.6,7.1,8.45]: run([(s*x,z,2.611),(s*x,z+.09,2.611)],.115,BLACK)
        for z in (2.55,4.05,5.55,7.05):
            slab(s*2.211,z+.63,2.702,.622,1.23,.149,DARK)
            slab(s*2.211,z+.63,2.618,.072,1.09,.02,BLUE)
    for j in range(6):
        z=2.351+j*1.108
        for i in range(-3,4):
            x=i*1.113
            plate(x,-z,LEVEL-.002,1.102,1.092,.047,.043,DECK if i%2 else DARK)
            if abs(i)==2 or i==0:
                plate(x,-z,LEVEL+.028,.827,.682,.013,.064,INK)
                for k in range(12):
                    slab(x,z-.311+k*.056,.039,.791,.021,.015,STEEL)
                for k in [-1,1]: slab(x+k*.198,z,.044,.027,.69,.012,BLACK)
            for u in (-1,1):
                for v in (-1,1): cyl((x+u*.48,-z+v*.47,0),.023,LEVEL+.018,LEVEL+.025,BLACK,8)
        for s in (-1,1):
            slab(s*1.574,z,.025,.055,1.062,.014,ORANGE)
            slab(s*.623,z,.026,.018,1.064,.014,ALLOY)
    for z in [5.684,7.211]:
        slab(0,z,2.715,2.785,.274,.15,BLACK)
        slab(0,z,2.624,1.933,.111,.032,ICE)


def ring(x,z,y,r,w,d,m,n=72):
    # Annular collar profile. Keep the centre open to expose the impeller.
    for j in range(n):
        start=len(V)
        for i in [j,j+1]:
            a=i*tau/n
            for radius,offset in [(r,-d),(r,0),(r-w,0),(r-w,-d)]:
                V.append(Vector((x+radius*cos(a),-z+offset,LEVEL+y+radius*sin(a))))
        for k in range(4):
            q=(k+1)%4
            face([start+k,start+q,start+q+4,start+k+4],m,k%2==0)

def drive():
    # Thrust bearing, clamping dogs, coolant return and field coils.
    panel(0,8.52,1.36,3.257,2.77,.28,STEEL,.29)
    disc(0,8.495,1.357,1.325,.46,INK,72)
    for z,r,w,d,m in [(8.024,1.324,.338,.15,BLACK),(7.965,1.298,.07,.084,ALLOY),
                      (7.931,1.209,.09,.13,WHITE),(7.846,1.139,.063,.17,STEEL),
                      (7.844,1.08,.054,.14,STRIP),(7.808,1.035,.112,.22,INK),
                      (7.835,.963,.027,.154,ALLOY),(7.939,.927,.018,.112,BLUE)]:
        ring(0,z,1.357,r,w,d,m)
    for i in range(36):
        a=tau*i/36
        x=1.252*cos(a)
        y=1.357+1.252*sin(a)
        disc(x,7.931,y,.038,.03,BLACK,8)
        disc(x,7.906,y,.023,.02,STEEL,6)
        if i%3==0:
            start=len(V)
            box((1.213,-7.836,0),(.253,.239,.151),DARK)
            box((1.233,-7.705,0),(.148,.044,.123),ORANGE)
            box((1.236,-7.673,0),(.058,.024,.044),INK)
            for k in range(start,len(V)):
                V[k]=Vector((0,0,LEVEL+1.357))+Matrix.Rotation(-a,3,'Y')@V[k]
    for s in (-1,1):
        for j in range(3):
            y=.38+j*.91
            run([(s*1.11,8.119,y),(s*1.524,7.79,y),(s*1.645,7.553,y),(s*1.645,7.553,y+.307)],.094,4 if j==1 else STEEL)
            run([(s*1.645,7.553,y+.088),(s*1.645,7.553,y+.224)],.119,BLACK)
        # Recessed junction boxes and heat exchanger pipes
        x=s*2.675
        panel(x,8.291,1.36,1.932,2.571,.653,BLACK,.181)
        panel(x,7.932,1.34,1.82,2.497,.213,WHITE,.146)
        panel(x,7.802,1.36,1.661,2.241,.111,STEEL,.109)
        panel(x,7.738,1.36,1.561,2.137,.085,INK)
        for t in (-1,1):
            for h in (.42,2.28): disc(x+t*.787,7.724,h,.041,.087,BLACK,8)
            for h in (.74,1.93):
                run([(x+t*.804,7.695,h),(x+t*.804,7.671,h+.274)],.038,ORANGE)
        for j in range(11): slab(x-.54+j*.108,7.661,.481,.068,.087,.211,STEEL)
        slab(x,7.68,2.345,1.09,.162,.061,ICE)
    # Fuse cassette on the left; two buses with a spare cartridge.
    for j in range(3):
        x=-3.13+j*.455
        panel(x,7.665,1.515,.392,1.02,.148,STEEL)
        panel(x,7.576,1.515,.325,.905,.061,BLACK)
        for h in (1.21,1.81):
            slab(x,7.484,h,.281,.21,.157,4)
            disc(x,7.396,h,.048,.041,ALLOY,6)
        for h in (.974,2.096):
            run([(x,7.798,h),(x,7.559,h),(x,7.48,1.21 if h<1. else 1.81)],.047,ORANGE)
    panel(-2.675,7.57,.832,1.28,.378,.235,DARK)
    for x in [-3.08,-2.27]: disc(x,7.455,.832,.047,.03,STEEL,8)
    # Cooling manifold, blue return and copper hot feed.
    for s in (-1,1):
        x=2.675+s*.573
        for a,b,r,m in [(.29,.92,.087,STEEL),(.91,2.23,.094,4 if s==1 else ALLOY),
                        (1.31,1.6,.118,DARK),(.866,1.,.112,BLUE if s<0 else STRIP),
                        (2.12,2.202,.128,ALLOY),(.421,.55,.13,BLACK)]:
            cyl((x,-7.54,0),r,LEVEL+a,LEVEL+b,m,24)
        run([(2.675,7.478,1.14),(x,7.478,1.14)],.102,STEEL)
    disc(2.675,7.733,1.14,.309,.282,ALLOY)
    disc(2.675,7.441,1.14,.232,.13,BLACK)
    disc(2.675,7.356,1.14,.111,.16,4)
    panel(2.675,7.57,1.96,.955,.593,.21,STEEL)
    panel(2.675,7.449,1.96,.896,.533,.052,BLACK)

def build(finish):
    stairs()
    finish("Companionway",.004)
    structure()
    finish("EngineCasing",.006)
    drive()
    finish("MainDrive",.0035)
