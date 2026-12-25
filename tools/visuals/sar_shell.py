"""Generate the exterior only. Python 3, metres, Godot axes (+Z aft).
UV.x stores metalness or lamp strength. Surface groups share the same origin
so a single impact coordinate intersects paint, stiffeners and inner skin.
"""
import json
import struct
from math import cos, sin, sqrt, tau
from pathlib import Path
from collections import defaultdict

# Paint, inset, exposed titanium, rubber, ceramic, safety orange, running lights.
PALETTE = [
    ('babec4', .36), ('384050', .61), ('969ca6', .81), ('10131b', .18),
    ('e5e3db', .33), ('ef8025', .31), ('743c1d', .51), ('f3ba5a', 3),
    ('77ceff', 5), ('eefaff', 6), ('222735', .65), ('606573', .66),
    ('ac5420', .44), ('34343d', .34), ('c32b15', 2.4), ('8199a4', .65), ('2076de', 2.45), ('5baeff', 3.75)
]
parts = defaultdict(bytearray)
part = 'Shell'
X, Y, Z = (1,0,0), (0,1,0), (0,0,1)

def add(a,b): return tuple(i+j for i,j in zip(a,b))
def sub(a,b): return tuple(i-j for i,j in zip(a,b))
def mul(a,s): return tuple(i*s for i in a)
def dot(a,b): return sum(i*j for i,j in zip(a,b))
def cross(a,b):
    x,y,z=a
    u,v,w=b
    return y*w-z*v,z*u-x*w,x*v-y*u
def unit(a): return mul(a,1/max(1e-10,sqrt(dot(a,a))))
def mix(a,b,t): return add(a,mul(sub(b,a),t))

def face(points,c,out=None,normals=None):
    n=unit(cross(sub(points[1],points[0]),sub(points[2],points[0])))
    if dot(n,n)<.9: return
    if out and dot(out,n)<0:
        n=mul(n,-1)
        points=points[::-1]
        if normals: normals=normals[::-1]
    rgb,k=PALETTE[c]
    vertices=[struct.pack('<8f4B',*v,*(normals[j] if normals else n),k,0,
                          *bytes.fromhex(rgb),255) for j,v in enumerate(points)]
    for j in range(1,len(points)-1):
        parts[part].extend(vertices[0]+vertices[j]+vertices[j+1])

def prism(points,axis,h,c,b=.018):
    # Convex panel with chamfered perimeter and a milled, lit edge.
    center=mul(tuple(map(sum,zip(*points))),1/len(points))
    b=min(h*.42,b)
    corners=[]
    for j,p in enumerate(points):
        u,v=(unit(sub(points[i],p)) for i in (j-1,(j+1)%len(points)))
        d=min(sqrt(dot(sub(points[i],p),sub(points[i],p))) for i in (j-1,(j+1)%len(points)))
        corners.append(mul(add(u,v),min(d*.29,b/max(.18,1+dot(u,v)))))
    rings=[[add(add(p,mul(axis,z)),mul(k,f)) for p,k in zip(points,corners)]
           for z,f in [(-h*.5,1),(-h*.5+b,0),(h*.5-b,0),(h*.5,1)]]
    face(rings[0],c,mul(axis,-1))
    face(rings[-1],c,axis)
    for a,d in zip(rings,rings[1:]):
        for i in range(len(points)):
            face([a[i-1],a[i],d[i],d[i-1]],c,sub(mix(points[i-1],points[i],.5),center))

def plate(axis,z,pts,h,c,b=.018):
    prism([((z,a,d),(a,z,d),(a,d,z))[axis] for a,d in pts],(X,Y,Z)[axis],h,c,b)
def rect(axis,p,w,h,depth,c,cut=0,b=.014):
    u,v=[p[i] for i in range(3) if i!=axis]
    a,d=w*.5,h*.5
    k=min(a*.92,d*.92,cut)
    pts=[(-a,-d),(a,-d),(a,d),(-a,d)] if not k else [
        (-a+k,-d),(a-k,-d),(a,-d+k),(a,d-k),(a-k,d),(-a+k,d),(-a,d-k),(-a,-d+k)]
    plate(axis,p[axis],[(u+i,v+j) for i,j in pts],depth,c,b)
def side(x,y,z,length,height,depth,c,cut=.04,b=.012):
    rect(0,(x,y,z),height,length,depth,c,cut,b)
def deck(x,y,z,w,l,h,c,cut=.04,b=.015):
    rect(1,(x,y,z),w,l,h,c,cut,b)
def tube(a,d,r,c,n=12,end=None,caps=True):
    end=r if end is None else end
    axis=unit(sub(d,a))
    u=unit(cross(axis,Y if abs(axis[1])<.9 else Z))
    v=cross(axis,u)
    rays=[add(mul(u,cos(tau*i/n)),mul(v,sin(tau*i/n))) for i in range(n)]
    aa=[add(a,mul(k,r)) for k in rays]
    dd=[add(d,mul(k,end)) for k in rays]
    slope=(r-end)/max(1e-6,dot(sub(d,a),axis))
    ns=[unit(add(k,mul(axis,slope))) for k in rays]
    for i in range(n):
        face([aa[i-1],aa[i],dd[i],dd[i-1]],c,rays[i],
             [ns[i-1],ns[i],ns[i],ns[i-1]] if n>=10 else None)
    if caps:
        face(aa,c,mul(axis,-1))
        face(dd,c,axis)
def drum(x,y,z0,z1,r,c,r1=None,n=48,caps=True):
    tube((x,y,z0),(x,y,z1),r,c,n,r1,caps)
def studs(x,y,z,l,h):
    s=1 if x>0 else -1
    for i in (-1,1):
        for j in (-1,1):
            p=(x,y+h*i/2,z+l*j/2)
            tube(p,add(p,(.018*s,0,0)),.033,3,6)
            tube(add(p,(.018*s,0,0)),add(p,(.022*s,0,0)),.018,2,6)
def rail(points,r,c,n=8):
    for a,d in zip(points,points[1:]): tube(a,d,r,c,n)
def mirror(pts,s): return [(x*s,z) for x,z in pts]

def engine(s):
    global part
    x=s*6.79
    y=1.64
    def shell(a,b,r,c,q=None): drum(x,y,a,b,r,c,q,56,False)
    part='Frame'
    drum(x,y,.04,10.06,.78,10,n=40)
    for j in range(18):
        a=tau*j/18
        def at(r,z): return (x+r*cos(a),y+r*sin(a),z)
        tube(at(.86,.95),at(.86,9.81),.09,2 if j%3 else 12,8)
        tube(at(1.13,.77),at(.86,3.8),.044,6,8)
    for j in range(12): shell(1.+j*.68,1.14+j*.68,1.04,11)
    part='Shell'
    # Intake spike, recessed blue ion throat, compressor vanes and cowl.
    drum(x,y,-.782,.17,.054,2,.61)
    shell(-.69,.18,.115,2,.642)
    shell(.18,.22,.644,3)
    shell(.22,.62,.651,2,.8)
    drum(x,y,.65,.76,1.17,10)
    for j in range(30):
        a=tau*j/30
        tube(at(.79,.65), (x+1.23*cos(a+.13),y+1.23*sin(a+.13),.44),.052,11,6)
    shell(.53,.73,.886,16,.95)
    shell(.52,.63,1.037,1,1.17)
    shell(.52,.57,1.067,2,1.2)
    shell(.57,.845,1.2,10,1.33)
    shell(.84,1.11,1.325,11,1.43)
    shell(1.12,2.1,1.433,2,1.5)
    for j in range(32):
        a=tau*j/32
        tube(at(1.231,.659),at(1.372,1.04),.042,10 if j%4 else 2,6)
        if j%4==0: tube(at(1.46,1.39),at(1.485,1.97),.042,10,6)
    shell(2.11,2.75,1.52,5,1.49)
    shell(2.76,8.94,1.387,11,1.315)
    for j in range(20):
        a=tau*j/20
        tube(at(1.412,2.72),at(1.358,8.91),.063,10,8)
        if j%2==0:
            tube(at(1.527,2.26),at(1.532,2.28),.048,3,6)
            tube(at(1.337,7.44),at(1.322,8.12),.069,2,6)
    for i,z in enumerate([1.13,2.04,2.76,3.02,3.85,4.76,5.67,6.58,7.49,8.44,8.95,9.22]):
        r=1.527 if i<3 else 1.49-i*.006
        shell(z,z+.075,r,1 if i%3 else 10)
        shell(z+.075,z+.099,r,2)
    shell(8.96,9.71,1.412,1,1.31)
    shell(9.71,10.,1.31,11,1.18)
    shell(10.,10.12,1.18,3,.99)
    drum(x,y,10.1,10.13,.99,8)
    for j in range(28):
        a=tau*j/28
        tube(at(1.392,9.38),at(1.195,9.98),.058,10,6)
    # Swept vertical stabiliser with inset inspection doors.
    plate(0,x,[(2.8,3.72),(3.3,4.82),(7.22,8.88),(7.22,9.48),(2.8,8.55)],.256,5,.048)
    for t in (-1,1):
        plate(0,x+t*.133,[(3.18,4.63),(6.93,8.97),(6.93,9.21),(3.18,8.41)],.027,12)
        plate(0,x+t*.155,[(3.45,7.93),(6.69,8.98),(6.69,9.14),(3.45,8.52)],.029,1)
    side(x+s*.18,3.65,7.57,.54,.24,.028,10)
    for j in range(4): side(x+s*.202,3.65,7.4+j*.113,.046,.1,.015,2,0)
    rail([(x,3.,3.68),(x,7.22,8.88),(x,7.22,9.51)],.069,5)

def wing(s):
    global part
    def sheet(pts,y,h,c,b=.022): plate(1,y,mirror(pts,s),h,c,b)
    part='Frame'
    sheet([(4.9,1.1),(11.51,7.2),(11.41,8.84),(4.8,8.35)],-.18,.13,10)
    for j in range(8):
        x=s*(5.2+.838*j)
        tube((x,-.043,1.7+j*.765),(x,-.043,8.39+j*.048),.088,11,8)
    part='Shell'
    sheet([(4.81,.56),(11.85,7.02),(11.72,9.15),(4.81,8.56)],.065,.31,0,.043)
    sheet([(5.,.66),(11.85,7.02),(11.8,7.39),(5.,1.31)],.092,.328,5)
    sheet([(5.04,1.46),(11.69,7.53),(11.58,8.98),(5.,8.37)],.228,.06,1)
    for j in range(5):
        a=8.09+j*.69
        sheet([(a,4.4+j*.63),(a+.64,4.99+j*.63),(a+.64,8.6+j*.064),(a,8.54+j*.064)],.267,.034,11 if j%3 else 10)
        deck(s*(a+.2),.337,8.36+j*.065,.23,.49,.108,5)
        for k in range(2): deck(s*(a+.1+k*.39),.299,8.02+j*.059,.044,.061,.025,3)
    tube((11.78*s,.1,9.12),(11.79*s,.1,6.85),.146,2)
    tube((11.79*s,.1,6.85),(11.79*s,.1,6.77),.127,9)
    # Thermal seams and the three triangular thrust bearings on the wing root.
    for j in range(3):
        z=3.588+j*1.41
        deck(s*8.224,.335,z,.478,.54,.094,10)
        tube((s*8.41,.335,z+.21),(s*7.881,.828,z-.17),.083,2,8)
    # Short forward stabiliser, kept below the EVA access corridor.
    sheet([(5.16,-6.79),(8.56,-5.62),(8.69,-4.59),(5.16,-4.32)],-.635,.19,1)
    sheet([(5.18,-6.69),(8.53,-5.59),(8.61,-4.67),(5.19,-4.42)],-.517,.076,5)
    sheet([(5.63,-6.61),(8.53,-5.63),(8.51,-5.43),(5.63,-6.24)],-.481,.035,2)
    deck(8.51*s,-.568,-5.48,.21,.23,.17,9)
    deck(7.7*s,-.454,-4.86,1.27,.063,.029,6)

def spine(s):
    global part
    part='Shell'
    # Roll-over cage and reinforced keel. The skylight stays clear.
    side(s*5.14,4.288,.88,14.95,1.34,.69,10,.23,.069)
    side(s*5.14,-.095,.84,14.95,1.686,.67,10,.21,.066)
    deck(s*3.48,4.755,.94,3.54,14.53,.61,1,.28,.044)
    deck(s*2.35,5.08,.94,.18,14.27,.13,2)
    for i in range(6):
        z=7.02-i*2.35
        deck(s*1.937,5.151,z,.364,2.319,.365,11,.04)
        for t in (-1,1):
            tube((s*1.933,5.337,z+.91*t),(s*1.933,5.373,z+.91*t),.047,2,6)
        side(s*5.46,4.35,z,2.32,1.06,.22,0,.117,.037)
        side(s*5.58,4.33,z,1.945,.684,.08,11,.16)
        side(s*5.625,4.33,z,1.85,.58,.058,3,.12)
        for k in range(9): side(s*5.664,4.37,z-.717+k*.179,.045,.36,.046,1,.012)
        side(s*5.68,4.102,z,1.554,.121,.072,12)
        studs(s*5.58,4.35,z,2.075,.73)
        side(s*5.54,-.728,z,2.28,.27,.25,1)
        if i<3:
            side(s*5.38,1.972,z,2.32,3.24,.39,0,.23,.04)
            side(s*5.59,1.966,z,2.164,2.81,.078,11,.21)
            for k in range(3): side(s*5.65,1.77,z-.42+.42*k,.22,1.72,.091,10)
    for x in (2.947,4.43):
        for a,b,r,c,q in [(-6.3,-4.41,.2,1,.68),(-4.4,-1.02,.68,5,.73),
                          (-1.,7.53,.705,1,.705),(7.54,9.,.702,11,.55),(9.,9.33,.55,10,.53)]:
            drum(s*x,5.368,a,b,r,c,q,32)
        for z in (-4.2,-1.,-.74,1.36,3.94,6.12,7.53,7.84,8.2,8.69):
            r=.738 if z<8. else .66
            drum(s*x,5.368,z,z+.08,r,2 if z<0 or z>7 else 10,n=32)
        drum(s*x,5.368,9.33,9.37,.415,8,n=28)
    for j in range(4):
        side(s*5.129,5.3,1.76+j*1.78,1.675,.243,.16,2 if j!=2 else 5)
    for j in range(12):
        deck(s*3.69,5.753,-.43+j*.235,.463,.109,.13,10)
    # Three independent maintenance bays. A real plenum sits under the skin.
    for i in range(3):
        z=-5.62+i*2.23
        c=(5,1,1)[i]
        part='Frame'
        side(s*5.485,.142,z,2.21,1.214,.286,3,.13)
        for k in range(5):
            y=-.328+k*.215
            tube((s*5.638,y,z-.89),(s*5.638,y,z+.89),.084,6 if k%2 else 11)
        part='Shell'
        side(s*5.731,.14,z,2.125,1.12,.213,c,.127,.039)
        side(s*5.843,.14,z,1.937,.963,.038,c,.12)
        studs(s*5.863,.14,z,1.752,.725)
        for k in (-1,1):
            side(s*5.726,.14,z+k*1.071,.048,1.024,.139,2,.014)
        side(s*5.876,-.144,z+.58,.404,.125,.02,6 if i==0 else 10)
        for k in range(4): side(s*5.891,-.14,z+.46+.069*k,.023,.084,.013,2,.004)
    # Recessed anchor, dry-break coupling and hatch jambs.
    for z in (-3.48,-1.044):
        side(s*5.38,2.117,z,.198,2.97,.575,1)
        side(s*5.696,2.117,z,.155,2.824,.107,5)
    for j in range(4):
        r=(.225,.17,.126,.075)[j]
        a=5.52+j*.069
        tube((s*a,2.38,-1.25),(s*(a+.078),2.38,-1.25),r,(3,2,10,5)[j],24)
    # Reinforced aft fairing conceals the engineering deck, feet retracted.
    plate(0,s*4.68,[(-.74,1.06),(-3.89,2.83),(-4.19,7.36),(-2.44,9.27),(-.74,8.52)],.365,10,.06)
    for j in range(4):
        side(s*4.885,-2.445,2.53+j*1.401,1.365,2.8,.1,0 if j%3 else 11,.175)
        side(s*4.951,-3.527,2.53+j*1.401,1.067,.36,.098,1)
        for k in range(6): side(s*5.01,-3.528,2.111+j*1.401+k*.168,.092,.259,.034,3)
    # Keel rails, recessed maintenance doors, pin pairs and structural knee.
    for j in range(4):
        z=2.53+j*1.401
        side(s*4.954,-2.16,z,1.17,1.815,.068,1,.168)
        side(s*5.003,-2.16,z,1.085,1.713,.055,11 if j==0 else 0,.136)
        studs(s*5.033,-2.16,z,.803,1.455)
        side(s*5.042,-2.676,z,.527,.12,.028,10)
        side(s*5.064,-2.676,z,.265,.043,.027,12)
        side(s*4.978,-1.147,z,.657,.064,.045,10)
    side(s*4.803,-3.897,4.633,5.87,.228,.436,10)
    side(s*5.061,-1.068,4.633,5.964,.081,.099,2)
    plate(0,s*4.916,[(-.86,-.77),(-.86,2.369),(-3.872,2.04),(-3.781,1.201)],.224,10,.03)
    plate(0,s*5.05,[(-1.021,-.384),(-1.021,2.214),(-3.517,1.806),(-3.516,1.275)],.12,1)
    tube((s*5.067,-.97,-.627),(s*5.067,-3.783,1.265),.107,11)
    for k in range(6):
        tube((s*(.437+.74*k),-1.026,-.32),(s*(.437+.74*k),-3.853,1.651),.31,1,8)
    for z in (4.,-5.8):
        y=-2.62 if z>0 else 0.
        tube((s*3.,y-.51,z),(s*3.,y-1.621,z),.513,10,28,.768)
        tube((s*3.,y-1.621,z),(s*3.,y-1.66,z),.619,8,28)

def bow():
    global part
    # Match the existing companionway opening between the two pressure decks.
    for s in (-1,1):
        deck(s*3.225,-.565,.8,3.91,14.62,.72,1,.03,.021)
    for a,b in [(-6.51,1.98),(5.52,8.11)]:
        deck(0,-.565,(a+b)*.5,2.54,b-a,.72,1,0)
    # Hollow prow with two decks, longerons, high temperature baffles.
    part='Frame'
    for s in (-1,1):
        for i in range(5):
            x=s*(.346+i*.864)
            tube((x,-.416,-6.29),(x*.71,-.416,-11.477+i*.154),.14,11,8)
    for z in (-7.79,-8.51,-9.41,-10.51,-11.19):
        x=4.64-(-z-7.5)*.54
        tube((-x,-.488,z),(x,-.488,z),.143,1,8)
        tube((-x,-.413,z+.27),(x,-.413,z+.27),.066,12,8)
    part='Shell'
    shape=[(-5.3,-6.04),(5.3,-6.04),(4.78,-9.865),(2.77,-11.81),(-2.77,-11.81),(-4.78,-9.865)]
    for y,r,h,c in [(-.814,1.,.213,10),(-.668,.989,.083,2),(-.542,1.,.144,1),
                    (-.327,.966,.245,4),(-.158,.911,.112,10),(-.013,.891,.192,5)]:
        plate(1,y,[(x*r,(z+6.04)*r-6.04) for x,z in shape],h,c,.04)
    for s in (-1,1):
        for j in range(4):
            x=s*(.495+j*1.054)
            for k in range(3 if j<2 else 2):
                z=-7.342-k*1.17
                deck(x,.095,z,1.026,1.136,.072,1 if (j+k)%3 else 10,.051)
                for t in (-1,1):
                    tube((x+t*.423,.132,z+.452),(x+t*.423,.148,z+.452),.029,3,6)
            deck(s*(.55+j*.979),.093,-10.02+(j*.16),.018,1.57,.026,6,0)
        plate(1,.128,mirror([(2.073,-9.054),(4.084,-8.948),(3.16,-10.441),(2.073,-10.836)],s),.052,5)
        for j in range(3):
            side(s*4.96,-.54,-8.413+j*.164,.087,.044,.086,7)
        for j in range(3): rect(2,(s*(1.9+j*.21),-.537,-11.83),.124,.043,.045,7)
    rect(2,(0,4.183,-6.445),10.298,1.186,.6,10,.19,.04)
    rect(2,(0,.148,-6.612),10.481,.779,.581,1,.17,.043)
    for s in (-1,1):
        # The lower flight deck has a double rim around the slanted glass.
        perimeter=[(3.915,-3.55),(3.915,-6.29),(.558,-7.883),(.558,-5.431),(2.214,-3.55)]
        for x,r,c in [(5.191,.191,10),(5.323,.099,2),(5.373,.069,3)]:
            points=[(s*x,y,z) for y,z in perimeter]
            rail(points+[points[0]],r,c)
        plate(0,s*5.147,[(.641,-3.476),(.641,-5.62),(2.603,-3.476)],.292,1,.037)
        plate(0,s*5.307,[(.801,-3.669),(.801,-5.106),(2.223,-3.669)],.079,10)
        plate(0,s*5.189,[(3.83,-6.253),(4.825,-6.318),(4.057,-7.294),(1.205,-7.608)],.181,1,.029)
        tube((s*5.18,3.76,-6.38),(s*5.18,.556,-7.891),.149,1,10)
        tube((s*5.18,.519,-7.869),(0,.519,-7.869),.145,1,10)
        tube((s*5.18,3.81,-6.33),(0,3.81,-6.33),.165,1,10)
        for x in (2.98,5.01):
            tube((s*x*.905,3.778,-6.39),(s*x,.546,-7.887),.116,10,10)
        part='Canopy'
        face([(s*5.27,y,z) for y,z in perimeter],1,(s,0,0))
        face([(0,3.814,-6.338),(s*5.19,3.814,-6.338),(s*5.19,.558,-7.88),(0,.558,-7.88)],1,(0,.42,-1))
        part='Shell'
        rect(2,(s*4.648,4.116,-6.783),.873,.391,.174,5,.094)
        rect(2,(s*4.648,4.116,-6.881),.331,.084,.077,9,.03)

def upper():
    # Keep the starboard dock open for the separate Tug and Cradle meshes.
    deck(0,4.67,-4.659,10.45,3.19,.71,10,.29,.068)
    for s in (-1,1):
        pts=[(0,-3.01),(s*4.943,-3.01),(s*5.326,-6.49),(s*3.3,-9.304),(s*1.67,-9.957),(0,-9.957)]
        plate(1,4.511,pts,.558,1,.076)
        plate(1,4.875,[(x*.98,z*.99) for x,z in pts],.168,4,.041)
        side(s*5.12,4.106,-5.68,3.016,.512,.41,0,.146)
        side(s*5.36,4.132,-5.786,2.235,.112,.12,10)
        rail([(s*5.2,4.42,-6.48),(s*3.21,4.42,-9.38),(s*1.5,4.42,-9.925),(0,4.42,-9.925)],.132,10)
        tube((s*3.734,4.56,-8.842),(s*3.399,4.56,-9.301),.084,5)
        tube((s*3.334,4.464,-9.369),(s*3.156,4.464,-9.464),.083,9)
        tube((s*1.17,4.464,-9.989),(s*.738,4.464,-9.989),.069,8)
        # Glazed upper wheelhouse above a white cheek with service louvres.
        front=[(s*4.036,4.93,-6.123),(s*2.81,4.935,-9.18),(s*2.218,6.24,-7.09),(s*3.667,6.41,-5.815)]
        face(front,10,(s,.35,-.3))
        rail(front+[front[0]],.112,2)
        rail([front[1],front[2],front[3]],.093,10)
        tube(mix(front[0],front[1],.54),mix(front[3],front[2],.54),.055,11)
        screen=[front[1],front[2],(0,6.465,-7.264),(0,4.942,-9.65)]
        face(screen,1,(0,1,-1))
        rail(screen+[screen[0]],.086,10)
        tube(mix(screen[0],screen[3],.38),mix(screen[1],screen[2],.38),.044,2)
        side(s*4.163,5.553,-3.512,5.1,1.537,1.01,0,.328,.085)
        side(s*4.45,6.21,-3.358,4.697,.433,.885,5,.19,.049)
        side(s*4.702,5.641,-3.32,2.16,.543,.124,10,.129,.024)
        for j in range(5):
            side(s*4.812,5.1,-4.78+j*.452,.19,.75,.22,12,.061)
        for j in range(2):
            x=s*(2.99+j*.62)
            tube((x,5.902,-1.26),(x,7.22+j*.58,-1.26),.023,2)
            tube((x,5.876,-1.26),(x,6.55,-1.26),.067,10)
    plate(1,6.338,[(-3.79,-2.),(-3.79,-5.881),(-2.33,-7.18),(2.33,-7.18),(3.79,-5.881),(3.79,-2.)],.18,10,.051)
    deck(0,5.643,-4.012,8.124,4.17,1.32,1,.36)
    deck(0,6.49,-4.132,6.67,3.532,.142,11,.33)
    for j in range(9):
        deck(0,6.598,-4.91+j*.187,3.96,.091,.132,3)
    deck(2.42,6.71,-4.912,.705,1.146,.32,0,.159)
    drum(2.42,6.75,-6.64,-5.294,.078,10,n=12)

def stern():
    for z in (8.76,9.17):
        deck(0,4.402,z,9.887,.34,.264,10,.104)
        for j in range(21):
            deck(-4.52+j*.452,4.561,z,.244,.248,.076,11)
    rect(2,(0,1.98,8.345),10.47,5.578,.948,1,.468,.092)
    for x in (-3.6,0,3.6):
        for z,r,q,c in [(8.68,1.437,1.211,10),(9.311,1.211,1.511,11),(9.96,1.511,1.483,1)]:
            drum(x,1.93,z,min(10.36,z+.68),r,c,q)
        drum(x,1.93,10.355,10.386,1.239,8)
        drum(x,1.93,10.386,10.403,.788,9)
        for j in range(24):
            a=tau*j/24
            tube((x+1.553*cos(a),1.93+1.553*sin(a),10.3),(x+1.232*cos(a),1.93+1.232*sin(a),9.32),.059,10 if j%4 else 2,7)

def export():
    scene={'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':[]}],
           'nodes':[],'meshes':[],'bufferViews':[],'accessors':[]}
    data=bytearray()
    for i,(name,raw) in enumerate(parts.items()):
        scene['scenes'][0]['nodes'].append(i)
        scene['nodes'].append(dict(name=name,mesh=i))
        attr={}
        scene['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=len(raw),byteStride=36,target=34962))
        for key,offset,kind in [('POSITION',0,'VEC3'),('NORMAL',12,'VEC3'),('TEXCOORD_0',24,'VEC2'),('COLOR_0',32,'VEC4')]:
            attr[key]=len(scene['accessors'])
            a=dict(bufferView=i,byteOffset=offset,componentType=5126,count=len(raw)//36,type=kind)
            if key=='POSITION':
                coords=list(zip(*struct.iter_unpack('<3f24x',raw)))
                a.update(min=list(map(min,coords)),max=list(map(max,coords)))
            if key=='COLOR_0': a.update(componentType=5121,normalized=True)
            scene['accessors'].append(a)
        scene['meshes'].append(dict(name=name,primitives=[dict(attributes=attr)]))
        data.extend(raw)
    scene['buffers']=[dict(byteLength=len(data))]
    js=json.dumps(scene,separators=(',',':')).encode()
    js+=b' '*(-len(js)%4)
    path=Path(__file__).resolve().parents[2]/'assets/expedition/sar_shell.glb'
    path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,len(js)+len(data)+28,len(js),b'JSON')+js+
                     struct.pack('<I4s',len(data),b'BIN\0')+data)

if __name__=='__main__':
    for s in (-1,1):
        engine(s)
        wing(s)
        spine(s)
    bow()
    upper()
    stern()
    export()
