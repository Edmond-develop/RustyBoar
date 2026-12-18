"""Blender 5.2 --background --factory-startup --python tools/visuals/ascent.py
Borea expedition lander. All coordinates in metres, Z up.
"""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
from rocket_parts import *

# Reusable pressure vessel with heat shield, upper module and ceramic fairing.
o=(0,0,0)
lathe(o,[(1.36,1.22),(1.72,1.58),(2.3,1.61),(2.4,1.56),(11.6,1.56),(12.3,1.49),
        (13.65,1.19),(14.6,.89),(15.59,.48),(16.21,.09)],0,56)
for a,b,r,m in [(1.48,2.38,1.615,1),(2.38,2.55,1.59,4),(2.55,3.72,1.58,2),(4.1,4.23,1.58,3),
                 (8.31,8.52,1.58,1),(9.05,9.7,1.59,2),(10.46,10.59,1.58,3),(10.58,11.38,1.59,1),
                 (11.4,11.53,1.575,2),(11.54,11.59,1.57,4),(12.31,12.38,1.495,1)]:
    cyl(o,r,a,b,m,48)
lathe(o,[(14.74,.866),(15.6,.515),(16.24,.095)],2,40)
cyl(o,.033,16.17,16.93,3,10)
cyl(o,.055,16.83,16.96,6,10)
for j in range(16):
    a=j*tau/16
    panel(a,1.566,6.27,.021,3.98,3,.018)
    panel(a,1.59,2.99,.16,.76,1)
    panel(a,1.622,1.9,.13,.8,3)
    panel(a,1.59,8.42,.091,.11,4)
    for z in [4.37,8.1,10.31]:
        panel(a,1.565,z,.16,.039,3)
    if j%2==0:
        panel(a,1.578,5.24,.52,.71,3)
        panel(a,1.602,5.24,.465,.64,0)
        for k in range(4): panel(a,1.627,5.02+.089*k,.285,.031,1)
    for z,r,m in [(1.54,.38,3),(1.615,.322,7),(1.634,.263,5)]:
        lathe((0,0,10.985),[(z,r),(z+.026,r)],m,16,polar(a,1,0))
for i in range(8):
    a=i*tau/8
    for j in range(3): panel(a,1.58,9.86+j*.115,.33,.06,1)
    if i%2:
        for j in (-1,1):
            b=a+j*.069
            pipe(polar(b,1.61,3.65),polar(b,1.61,8.46),.055,3,9)
        for h in range(4,9): panel(a,1.685,h,.35,.112,1)
# Cargo iris, guide rails and viewport frames.
a=0
for r,w,h,m in [(1.57,1.54,2.3,1),(1.62,1.37,2.11,4),(1.67,1.18,1.95,7)]:
    panel(a,r,6.88,w,h,m,.09)
for j in (-1,1): box((1.735,.56*j,6.88),(.054,.046,1.87),5)
for i in range(4):
    a=tau*i/4+pi/4
    x,y,_=polar(a,1.84,0)
    q=(x,y,0)
    lathe(q,[(1.11,.46),(1.62,.585),(6.35,.585),(7.22,.39),(8.12,.069)],0,22)
    lathe(q,[(6.33,.594),(7.22,.408),(8.15,.082)],2,22)
    for z,m in [(1.33,1),(1.59,3),(2.07,2),(2.39,2),(5.4,3),(6.14,1)]:
        cyl(q,.602,z,z+.146,m,24)
    lathe(q,[(.24,.39),(.35,.38),(.91,.215),(1.23,.32)],1,20)
    cyl(q,.302,.23,.26,6,18)
    for j in range(4): cyl(q,.39-.034*j,.32+.1*j,.36+.1*j,3,18)
lathe(o,[(.12,.96),(.22,.94),(.86,.59),(1.46,.73)],1)
for j in range(5): cyl(o,.96-.068*j,.21+j*.124,.25+j*.124,3)
cyl(o,.81,.11,.14,6)
save("Ship")
for i in range(4):
    a=tau*i/4+pi/4
    for j in (-1,1):
        pipe(polar(a+j*.12,2.26,3.69),polar(a,3.,.24),.108,3)
        pipe(polar(a+j*.19,2.,1.5),polar(a,2.87,.63),.072,2)
    cyl(polar(a,3.,0),.35,.04,.235,1,12)
save("Skids")
for j in (-1,1):
    box((1.734,.26*j,6.88),(.042,.509,1.88),0)
    box((1.77,.26*j,6.88),(.042,.474,1.74),3)
    for k in range(7):
        box((1.80,.26*j,6.19+k*.226),(.056,.41,.13),2 if k in (0,6) else 1)
    box((1.83,.042*j,6.88),(.06,.029,1.76),5)
    save('HatchLeft' if j<0 else 'HatchRight')
# Launch table. Mechanics remain on the mountain.
for r,z1,z2,m in [(4.18,-.46,.04,1),(4.14,.04,.125,3),(3.98,.125,.18,2),(3.88,.18,.21,1),
                  (2.62,.21,.23,3),(2.31,.23,.25,1)]:
    cyl(o,r,z1,z2,m,64)
for j in range(36):
    a=tau*j/36
    panel(a,3.63,.233,.31,.045,0 if j%3 else 6,.32)
    panel(a,4.11,.05,.22,.186,1,.36)
    for k in range(3): panel(a,2.84+.16*k,.24,.25,.035,3,.055)
for y in [-.81,.81]:
    for x in [-4.3,-3.23]: box((x,y,5.44),(.182,.182,11.1),1)
    for j in range(7):
        z=j*1.53
        pipe((-4.3,y,z),(-3.23,y,z+1.53),.08,2)
        pipe((-3.23,y,z),(-4.3,y,z+1.53),.08,2)
        box((-3.77,y,z),(1.3,.22,.131),3)
    for x in [-4.3,-3.23]: cyl((x,y,0),.093,11.,11.25,6,10)
for j in range(4): box((-3.82,0,1.54+j*3.),(1.43,2.01,.18),3)
for j in range(19): box((-4.42,0,.5+j*.55),(.12,1.41,.054),4)
save("Deck")
for side in [-1,1]:
    for z in [3.38,8.58]:
        box((-2.34,side*1.02,z),(2.88,.21,.24),2)
        for j in range(5):
            box((-3.31+j*.45,side*1.02,z+.17),(.11,.26,.1),1)
        pipe((-3.41,side*1.02,z-.8),(-1.23,side*1.02,z),.075,3)
        box((-1.15,side*1.15,z),(.64,.42,.51),1)
        box((-1.15,side*1.37,z),(.36,.09,.19),6)
    save('Port' if side<0 else 'Starboard')
for j in range(24):
    a=tau*j/24
    panel(a,2.26,.072,.46,.115,1,.39)
    panel(a,2.29,.135,.38,.032,3,.19)
    panel(a,2.53,.1,.36,.065,5,.06)
    if j%4==0:
        panel(a,2.86,.223,.43,.45,2,.34)
        panel(a,2.86,.49,.28,.11,3,.25)
save('Receiver')
bpy.ops.export_scene.gltf(filepath=str(root/'assets/expedition/ascent.glb'),export_format='GLB',export_yup=True,export_materials='EXPORT')
bpy.data.objects['Receiver'].location=(10,0,0)
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_suffix('.blend')),compress=True)
