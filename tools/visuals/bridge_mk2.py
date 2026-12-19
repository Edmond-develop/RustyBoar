"""Orbital courier. Milled console shells, cabin vault, maintenance bays and lifeboat."""
from rocket_parts import *

def palette():
    mats.extend([
        material("Mint",(.025,.89,.53),.14,.28,1.42),
        material("Signal",(.98,.024,.044),.16,.22,1.55),
        material("Honey",(1.,.51,.053),.16,.24,1.45),
        material("Cobalt",(.045,.26,1.),.15,.22,1.54),
        material("Bone",(.74,.69,.56),.27,.46),
        material("Ocean",(.017,.113,.132),.35,.35),
        material("Graphite matt",(.013,.021,.034),.24,.48),
        material("Leather",(.197,.058,.019),.04,.68)])

def rim(x,y,z,w,h,d,r,m):
    # Octagonal cast housing, bevel modifier rolls the machined edges.
    pts=[(-w/2+r,-h/2),(w/2-r,-h/2),(w/2,-h/2+r),(w/2,h/2-r),
         (w/2-r,h/2),(-w/2+r,h/2),(-w/2,h/2-r),(-w/2,-h/2+r)]
    k=len(V)
    for a in (-1,1):
        for u,v in pts: V.append(Vector((x+u,y+a*d/2,z+v)))
    face([k+i for i in range(8)],m)
    face([k+8+i for i in reversed(range(8))],m)
    for i in range(8):
        j=(i+1)%8
        face([k+i,k+8+i,k+8+j,k+j],m)

def dispatch_frame(start):
    # Rotate the keyboard, display and plinth against the port bulkhead.
    for i in range(start,len(V)):
        x,y,z=V[i]
        V[i]=Vector((-3.65-y,x+2.46,z))

def service(finish):
    # Moving service trays are built by orbital_bay.
    for s in (-1,1):
        pipe((0,s*.276,0),(.27,s*.276,0),.06,3)
    pipe((.27,-.354,0),(.27,.354,0),.098,2,18)
    finish("Breaker",.006)
    for j in range(28):
        def pt(i): return (0,.396*cos(i*tau/28),.396*sin(i*tau/28))
        pipe(pt(j),pt(j+1),.049,2,12)
        if j%7==0: pipe((0,0,0),pt(j),.031,3)
    pipe((-.2,0,0),(.061,0,0),.113,1,16)
    box((.05,.34,0),(.075,.104,.067),11)
    finish("Valve",.004)
    for r,x,d,m in [(.534,0,.1,3),(.47,.08,.14,19),(.377,.193,.055,2),(.328,.241,.074,1),(.146,.29,.068,3)]:
        pipe((-x,0,0),(-x-d,0,0),r,m,36)
    for j in range(28):
        a=tau*j/28
        for r,m in [(.439,15 if j%4 else 10),(.27,4)]:
            x=-.234 if r>.4 else -.312
            pipe((x,r*cos(a),r*sin(a)),(x-.026,r*cos(a),r*sin(a)),.03,m,8)
    for i in range(36):
        a=tau*i/36
        y,z=.495*cos(a),.495*sin(a)
        pipe((-.092,y,z),(-.157,y,z),.023,1 if i%3 else 3,8)
    finish("Reel",.004)
    for s in (-1,1):
        pipe((0,0,s*.124),(0,.291,s*.106),.034,3)
        pipe((0,.291,s*.106),(0,.374,s*.03),.037,2)
    pipe((0,0,-.124),(0,0,.124),.047,1)
    finish("Clip",.004)
