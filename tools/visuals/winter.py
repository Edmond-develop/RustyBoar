"""Blender 5.2 --background --factory-startup --python tools/visuals/winter.py"""
from pathlib import Path
import math,sys
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parent))
from forge import *

R=rng.uniform
up=V((0,1,0))
trees=[("spruce",3.55,.105,1.08,.14,.21,10),("fir",3.86,.095,.99,.12,.08,11),
       ("scots",3.30,.092,1.07,.42,-.22,7),("cedar",3.76,.12,1.23,.22,.11,9),
       ("young",2.4,.078,.69,.08,.19,7),("snag",2.7,.091,.66,.28,.05,5)]
bark=(.145,.066,.029)
frost=(.76,.86,.98)
def tree(idx,key,H,r,spread,start,droop,tiers,lod):
    # The same seed and whorl locations at each LOD prevent silhouette jumps.
    rnd=random.Random(582+idx).uniform
    verts=[]; polys=[]; colors=[]; tex=[]
    def add(points,color,uv=None):
        base=len(verts)
        for x,y,z in points: verts.append((x,-z,y))
        colors.extend([(*color,1)]*len(points))
        tex.extend(uv or [(2.,.5)]*len(points))
        return base
    def tube(a,b,w,end,n,mat):
        v=(b-a).normalized()
        s=v.orthogonal().normalized()
        t=v.cross(s)
        k=add([c+rad*(cos(i*tau/n)*s+sin(i*tau/n)*t) for c,rad in [(a,w),(b,end)] for i in range(n)],mat)
        for i in range(n):
            j=(i+1)%n
            polys.append((k+i,k+j,k+j+n,k+i+n))
        polys.append(tuple(range(k+n,k+n*2)))
    def spray(a,b,side,width,tint,iced=False):
        first=len(tex)
        # Bend the silhouette in two segments along the spine of each twig.
        c=a.lerp(b,.55)-up*(b-a).length*.09
        if lod==0:
            k=add([a-side*width,a+side*width,c-side*width,c+side*width,b-side*width,b+side*width],tint,[(0,0),(1,0),(0,.55),(1,.55),(0,1),(1,1)])
            polys.extend([(k,k+2,k+3,k+1),(k+2,k+4,k+5,k+3)])
        else:
            k=add([a-side*width,a+side*width,b+side*width,b-side*width],tint,[(0,0),(1,0),(1,1),(0,1)])
            polys.append((k,k+3,k+2,k+1))
        if iced:
            for i in range(first,len(tex)):
                tex[i]=(tex[i][0]+3.,tex[i][1])
    lean=V((rnd(-.11,.12),H,rnd(-.07,.07)))
    def stem(f): return lean*f+V((sin(f*6+idx)*.03,0,cos(f*4)*.018))*f
    seg=[-.045,.04,.23,.49,.76,1.] if lod==0 else [-.035,.33,1.]
    for l,h in zip(seg,seg[1:]):
        tube(stem(l),stem(h),r*(1.55 if l<0 else 1.-l*.93),r*(1.-h*.93),[11,6,4][lod],bark)
    if not lod:
        roots=random.Random(idx+190)
        for i in range(8):
            angle=i*.785+roots.uniform(-.24,.24)
            arm=V((cos(angle),0,sin(angle)))
            side=V((-sin(angle),0,cos(angle)))
            turn=side*r*roots.uniform(-.49,.49)
            foot=arm*r*roots.uniform(1.6,2.4)+turn
            elbow=arm*r*1.04+up*r*roots.uniform(.63,.94)
            start_root=stem(roots.uniform(.043,.082))+arm*r*.54
            tube(start_root,elbow,r*.39,r*.52,6,bark)
            tube(elbow,foot,r*.52,r*.31,6,bark)
            tube(foot,foot*1.61-up*r*.65+turn,r*.31,r*.059,5,bark)
        # Snapped limb collars low on mature pines
        if start>.2:
            for i in range(7):
                angle=i*2.39
                a=stem(start*(.38+i*.08))
                b=a+V((cos(angle),roots.uniform(-.3,.52),sin(angle)))*r*roots.uniform(1.58,2.65)
                tube(a,b,r*.255,r*.115,6,bark)
    basecol=[(.56,.78,.72),(.88,.96,1.),(1.05,.95,.73),(.77,.85,.85),(.91,1,.76),(.69,.64,.5)][idx]
    for layer in range(tiers):
        t=layer/tiers
        n=6 if idx!=5 else 3
        phase=layer*2.39+idx*.7
        for j in range(n):
            angle=phase+j*tau/n+rnd(-.21,.21)
            f=start+(1.-start)*(t+rnd(-.028,.028))
            a=stem(f)
            side=V((-sin(angle),0,cos(angle)))
            arm=V((cos(angle),0,sin(angle)))
            length=spread*rnd(.79,1.11)*(1.-t)**(.63 if idx!=2 else .41)
            b=a+(arm+up*(rnd(-.14,.11)-droop+.32*t))*length
            mid=a.lerp(b,.56)-up*length*.085
            snow=rnd(0,1)<.64
            tint=tuple(c*(.76+.25*t) for c in basecol)
            if lod==2:
                if j%2: continue
                if idx==5:
                    tube(a,b,.027,.005,3,bark)
                    continue
                width=length*.86
                k=add([a+up*length*.54,b-side*width-up*.11,b,b+side*width-up*.11,a-up*.13],(.022,.082,.062))
                polys.extend([(k,k+1,k+2),(k,k+2,k+3),(k+4,k+3,k+2),(k+4,k+2,k+1)])
                if snow:
                    colors[k]=(.37,.45,.54,1.)
                    colors[k+2]=(.085,.17,.18,1.)
                continue
            if lod==0 or idx==5:
                tube(a,mid,r*.31*(1.-t*.52),.013,4,bark)
                tube(mid,b,.013,.0035,3,bark)
            if idx==5: continue
            spray(a,b+arm*.07,side,length*.46,tint,snow)
            spray(a,b+up*length*.13,(side*.38+up*.92).normalized(),length*.34,tint)
            if lod==0:
                spray(mid,b+arm*length*.14+up*.026,side,length*.192,tint,snow)
                for s in both:
                    for m in [.25,.54]:
                        anchor=a.lerp(b,m)-up*length*.06
                        tip=anchor+(arm*.27+side*s*.32-up*(.16+droop*.37))*length
                        spray(anchor,tip,(side*.71-arm*s*.70).normalized(),length*.235,tint,snow and m>.4)

    if idx!=5 and lod<2:
        for ax in [V((1,0,0)),V((0,0,1))]:
            spray(stem(.87),stem(1.04),ax,H*.052,basecol)
    name=key+str(lod)
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],polys)
    uv=mesh.uv_layers.new()
    col=mesh.color_attributes.new(name="Finish",type="FLOAT_COLOR",domain="POINT")
    for l in mesh.loops: uv.data[l.index].uv=tex[l.vertex_index]
    for i,c in enumerate(colors): col.data[i].color=c
    mesh.update()
    bpy.context.collection.objects.link(bpy.data.objects.new(name,mesh))
for idx,args in enumerate(trees):
    for lod in range(3): tree(idx,*args,lod)

oak=(.24,.099,.037,0,.81)
pine=(.41,.219,.091,0,.81)
cedar=(.16,.057,.024,0,.81)
trim=(.74,.65,.41,0,.81)
char=(.065,.024,.016,0,.81)
pane=(1,.44,.093,1.79,.24)
slate=(.13,.14,.17,0,.96)
red=(.335,.044,.019,0,.81)
def house(key,w,d,wins,paint,small=False):
    # Local +Z faces the entrance. The inside plane stays flush with the furniture.
    ht=2.3 if key=="Met" else 3.
    slope=.57 if w<=4 else (.46 if w<7 else .39)
    ridge=ht+slope*w+.45
    outer=d+.73
    for s in both:
        box((s*w,ht+.187,0),(.3,.412,2*d),char)
        # Weatherboard returns, stepped baulks and corner saddles
        for row in range(round(ht/.2)):
            y=.10+row*.2
            c=tuple(x*rng.uniform(.85,1.15) for x in oak[:3])+(0,.81) if not small else paint
            if s==1 and y<2.4 and not small:
                for side in both:
                    box((side*(w+.95)/2,y,d),(w-.95,.2,.308),c,.026)
            else:
                box((0,y,d*s),(2*w+.42,.2,.302),c,.026)
            holes=wins if 1.0<y<2.2 else []
            last=-d-.2
            for z in holes+[d+.90]:
                end=z-.7
                box((s*w,y,(last+end)*.5),(.31,.2,end-last),c,.024)
                last=z+.7
        for t in both:
            box((s*w,ht/2,t*d),(.425,ht,.425),char,.036)
            for y in [.21,ht*.52,ht-.25]:
                box((s*w,y,t*d),(.45,.118,.45),iron,.009)
                rod((s*w,y,t*d),(s*w,y,t*(d+.239)),.04,brass,6)
        for z in wins:
            box((s*w,1.6,z),(.047,1.22,1.43),pane)
            box((s*(w-.036),1.6,z),(.012,1.22,1.43),(.13,.31,.43,1.35,.2))
            for t in both:
                box((s*w,1.6,z+t*.75),(.45,1.41,.131),trim,.014)
                box((s*w,1.6+t*.632,z),(.46,.13,1.64),trim,.014)
                box((s*(w+.204),1.6,z+t*1.038),(.083,1.34,.436),paint,.018)
                for dy in [-.44,.44]:
                    box((s*(w+.25),1.6+dy,z+t*1.038),(.026,.06,.47),iron)
            box((s*w,1.6,z),(.27,.057,1.4),char)
            box((s*w,1.6,z),(.27,1.24,.055),char)
            box((s*(w+.19),2.34,z),(.27,.085,1.89),white,.037)
        # Snow-retaining metal roof, bargeboards, exposed rafter ends.
        ang=-s*math.atan(slope)
        extent=w+.61
        length=extent*math.sqrt(1+slope*slope)
        height=ridge-extent*slope*.5
        for dz,th,c in [(0,.18,cedar),(.105,.058,paint),(.217,.19,white)]:
            box((s*extent*.5,height+dz,0),(length+.08,th,2*outer),c,.025,ang,'Z')
        for k in range(int(outer*2/.51)+1):
            z=-outer+k*.51
            box((s*(extent-.16),ridge-(extent-.16)*slope+.14,z),(.61,.089,.08),iron,.017,ang,'Z')
            if k%2==0:
                box((s*(w+.22),ridge-slope*(w+.22)-.169,z),(.83,.22,.128),char,.021,ang,'Z')
            box((s*(extent-.29),ridge-slope*(extent-.29)+.305,z),(.7,.14,R(.45,.63)),white,.058,ang,'Z')
        for t in both:
            box((s*extent*.5,height,t*(outer+.028)),(length+.22,.31,.13),paint,.022,ang,'Z')
            box((s*extent*.5,height-.09,t*(outer+.11)),(length+.18,.049,.043),trim,.008,ang,'Z')
            for k in range(int(w*4)):
                x=(k+.5)*.25
                h=ridge-ht-slope*x
                box((s*x,ht+h*.5,t*d),(.248,h,.23),paint if k%5 else char)
            rod((0,ht+.08,t*(d+.19)),(s*w*.49,ht+w*slope*.47,t*(d+.19)),.088,oak,6)
        box((0,ht-.035,s*(d+.137)),(w*2,.18,.17),char,.018)
        box((0,ht+(ridge-ht)*.52,s*(d+.187)),(.19,ridge-ht,.17),oak,.016)
    rod((0,ridge+.333,-outer-.128),(0,ridge+.333,outer+.128),.132,iron,10)
    if small:
        box((w*.38,1.02,d+.18),(.93,2.1,.081),char,.025)
        for x in [-.38,-.16]:
            box((x*w,1.43,d+.17),(.204*w,.86,.06),pane)
        for y in [.25,.8,1.3,1.8]:
            box((w*.38,y,d+.24),(.89,.053,.05),brass)
    else:
        for i in range(round(2*w/.25)):
            x=-w+i*.25+.125
            box((x,.023,0),(.248,.062,2*d),rng.choice([oak,pine,cedar]),.007)
        box((0,ht,0),(w*2,.094,d*2),cedar)
        for z in range(-int(d),int(d)+1,2):
            box((0,ht-.13,z),(2*w,.22,.19),oak,.028)
        for s in both:
            box((s*1.027,1.2,d),(.155,2.4,.51),pine,.023)
            box((s*1.03,1.2,d+.259),(.071,2.39,.033),paint)
            box((s*1.36,1.41,d+.27),(.144,2.84,.177),char,.018)
            rod((s*1.36,2.04,d+.29),(s*1.36,2.87,d+.94),.077,oak,6)
        box((0,2.49,d),(2.21,.18,.48),trim,.022)
        box((0,2.88,d+.56),(3.25,.134,1.25),paint,.026,-.074)
        box((0,2.99,d+.56),(3.27,.125,1.28),white,.051,-.074)
        box((0,3.54,d+.33),(3.75,.78,.149),char,.028)
        for y in [3.19,3.89]:
            box((0,y,d+.407),(3.73,.038,.03),brass)
        for x in [-1.57,1.57]:
            box((x,2.43,d+.31),(.212,.32,.197),pane,.024)
            for dy in [-.16,.16]: box((x,2.43+dy,d+.31),(.31,.061,.252),ink,.016)
            for dx in [-.074,0,.074]: box((x+dx,2.43,d+.414),(.017,.32,.022),ink)
        # Recessed six-light casements with a drip cap, hinges and sills.
        bays={4.:[2.68],6.:[3.66],9.:[3.53,6.91]}[w]
        for side in both:
            for cx in bays:
                x=cx*side
                z=d+.209
                box((x,1.61,z),(1.54,1.53,.145),char,.025)
                box((x,1.61,z+.08),(1.32,1.29,.033),(.84,.317,.057,1.44,.2))
                for t in both:
                    box((x+t*.728,1.61,z+.105),(.155,1.5,.15),trim,.018)
                    box((x,1.61+t*.701,z+.105),(1.65,.134,.15),trim,.017)
                    box((x+t*.224,1.61,z+.114),(.05,1.34,.067),char)
                    if w>4:
                        for k in range(3):
                            box((x+t*(.92+k*.157),1.61,z),(.15,1.5,.093),paint,.011)
                        for dy in [-.5,.5]:
                            box((x+t*1.073,1.61+dy,z+.064),(.52,.063,.029),iron)
                            rod((x+t*1.22,1.61+dy,z+.061),(x+t*1.22,1.61+dy,z+.096),.024,brass,6)
                    box((x+t*.63,.75,z+.07),(.125,.33,.23),oak,.017)
                box((x,1.61,z+.124),(1.35,.052,.054),char)
                box((x,.824,z+.08),(1.86,.118,.41),char,.021)
                box((x,.91,z+.22),(1.74,.092,.146),white,.037)
                box((x,2.457,z+.067),(1.97,.112,.43),paint,.019,.16)
                box((x,2.56,z+.088),(1.98,.131,.45),white,.052,.16)
            for x in [w-.26]+([5.19] if w==9 else []):
                box((side*x,1.52,d+.18),(.135,3.,.123),cedar,.015)
                rod((side*x,2.17,d+.24),(side*(x-.65),2.87,d+.24),.076,char,6)
        box((0,.176,-d-.17),(w*2,.24,.14),cedar,.017)
        # Open plank door on its iron straps.
        for i in range(8):
            box((1.14+.217*i,1.19,d-.257),(.215,2.31,.089),paint,.012)
        for y in [.32,1.14,2.05]:
            box((1.9,y,d-.31),(1.72,.092,.032),iron,.013)
        for i in range(5):
            box((0,ridge-.48+.229*i,-d+.5),(.813,.226,.804),slate,.031)
        box((0,ridge+.65,-d+.5),(1,.123,.97),iron,.025)
        for x in both:
            for z in both:
                cyl(x*.31,ridge+.84,-d+.5+z*.31,.041,.33,iron,8)
        box((0,ridge+1.,-d+.5),(.991,.12,.97),ink,.026)
        box((0,ridge+1.09,-d+.5),(.99,.1,.97),white,.039)
    finish(key)
house('Refuge',4.,3.2,[0],teal)
house('Homestead',6.,4.5,[-1.8,1.8],red)
house('Lodge',9.,6.5,[-3.6,0.,3.6],(.04,.137,.17,0,.81))
house('Met',1.6,1.5,[0],teal,True)
house('Dispatch',2.39,1.775,[0],red,True)
# Freestanding brazier with rolled hoops, fire basket, rivets and tripod feet.
hot=(1,.105,.006,2.4,.51)
def ring(y,r,thick,c,n=24):
    for i in range(n):
        a,b=i*tau/n,(i+1)*tau/n
        rod((r*cos(a),y,r*sin(a)),(r*cos(b),y,r*sin(b)),thick,c,6)
for i in range(3):
    d=V((cos(tau*i/3),0,sin(tau*i/3)))
    rod(d*.426-up*.026,d*.263+up*.58,.043,iron,8)
    cyl(d.x*.426,0,d.z*.426,.086,.051,ink,8)
    rod(d*.41+up*.105,d*.083+up*.323,.024,brass,6)
cyl(0,.334,0,.29,.135,ink,20,.344)
cyl(0,.399,0,.324,.08,hot,20)
for i in range(20):
    a=tau*i/20
    d=V((cos(a),0,sin(a)))
    rod(d*.293+up*.34,d*.435+up*.793,.03,iron,6,.037)
    rod(d*.431+up*.75,d*.481+up*.75,.024,brass,7)
for y,r,rad,c in [(.33,.31,.043,rust),(.52,.357,.024,ink),(.739,.429,.027,brass),(.8,.439,.046,ink)]:
    ring(y,r,rad,c)
for side in both:
    for z in [-.11,.11]:
        rod((side*.39,.69,z),(side*.56,.75,z),.023,iron,6)
    rod((side*.56,.75,-.13),(side*.56,.75,.13),.033,brass,8)
finish("Brazier")
for i in range(29):
    a,r=R(0,tau),R(.06,.269)
    box((cos(a)*r,R(.006,.068),sin(a)*r),(.11,.087,.134),hot if i%3 else ink,.034,a,'Y')
for i in range(6):
    a=tau*i/6
    rod((cos(a)*.31,.064,sin(a)*.31),(cos(a+.98)*.1,.328,sin(a+.98)*.1),.061,char,8)
finish("Embers")
# Enamelled iron stove. Front aperture is illuminated separately in game.
box((0,.52,0),(.75,.65,.6),ink,.042)
for y in [.22,.83]:
    box((0,y,0),(.819,.079,.676),iron,.029)
for s in both:
    for t in both:
        rod((s*.35,.011,t*.269),(s*.27,.221,t*.209),.058,iron,7,.035)
    for k in range(7):
        box((s*.385,.509,k*.08-.248),(.041,.44,.038),iron,.01)
    box((.219*s,.51,.324),(.044,.358,.091),brass,.009)
    box((0,.51+s*.161,.324),(.464,.051,.094),brass,.008)
    rod((.29*s,.39,.33),(.29*s,.66,.33),.028,iron,7)
for k in range(6):
    box((.069*k-.17,.303,.332),(.044,.024,.035),brass)
cyl(0,1.96,-.129,.091,2.23,iron,14)
for y in [1.,1.26,2.66,2.91]: cyl(0,y,-.129,.118,.053,brass,12)
cyl(.18,.964,.128,.136,.185,rust,14,.11)
cyl(.18,1.064,.128,.13,.033,iron,12)
rod((.27,.95,.13),(.392,1.052,.13),.039,brass,8,.021)
finish("Stove")
# Compact control room. Clear span of the opening is 1.20 x 2.10 m.
def booth():
    coat=(.047,.139,.174,.32,.49)
    for k in range(13):
        y=.1+k*.2
        mat=orange if k==4 else coat
        box((0,y,-1.5),(3.2,.2,.118),mat,.012)
        for s in both:
            box((s*1.1,y,1.5),(1.,.2,.12),mat,.011)
            if 1.2<y<2.2:
                for t in both:
                    box((s*1.6,y,t*1.061),(.12,.2,.878),mat,.012)
            else:
                box((s*1.6,y,0),(.12,.2,3.),mat,.012)
    box((0,2.35,1.5),(1.2,.5,.13),coat,.011)
    for s in both:
        for t in both:
            box((s*1.6,1.3,t*1.5),(.188,2.61,.189),ink,.017)
            for y in [.16,1.32,2.44]:
                rod((s*1.6,y,t*1.58),(s*1.6,y,t*1.62),.031,bare,6)
            box((s*1.61,1.7,t*.63),(.22,1.11,.105),trim,.01)
            box((s*1.61,1.7+t*.51,0),(.22,.11,1.38),trim,.01)
        box((s*1.6,1.7,0),(.04,1.,1.24),pane)
        box((s*1.57,1.7,0),(.014,1.,1.24),(.08,.26,.34,1.39,.2))
        box((s*1.6,1.7,0),(.18,1.,.06),ink)
        box((s*1.6,1.7,0),(.18,.05,1.24),ink)
        box((s*1.7,1.17,0),(.18,.104,1.42),iron,.009)
        box((s*.65,1.05,1.51),(.1,2.1,.23),orange,.01)
        box((s*1.11,1.58,1.58),(.46,.51,.06),ink,.021)
        for j in range(6):
            box((s*1.11,1.41+.067*j,1.62),(.419,.039,.045),iron,.005,-.36)
        for y in [.61,1.13]:
            rod((s*.78,y,1.56),(s*.78,y,1.72),.025,brass,8)
        rod((s*.78,.61,1.72),(s*.78,1.13,1.72),.028,brass,8)
    box((0,2.14,1.5),(1.39,.08,.23),orange)
    box((0,2.39,1.58),(.68,.104,.11),light,.025)
    box((0,2.51,1.65),(.88,.064,.344),ink,.02,.1)
    box((0,.02,0),(3.2,.04,3.),ink)
    box((0,2.65,0),(3.66,.14,3.52),ink,.022)
    box((0,2.753,0),(3.68,.072,3.54),orange,.012)
    box((0,2.844,0),(3.69,.13,3.57),white,.052)
    for k in range(13):
        box((-1.68+k*.28,2.822,-1.777),(.24,.114,R(.095,.239)),white,.046)
    finish("ControlRoom")
booth()
house('Mill',2.1,2.3,[-1.,1.],(.302,.094,.035,0,.81),True)
out=root/"assets/expedition/winter.glb"
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",export_yup=True,export_vertex_color="ACTIVE",export_materials="EXPORT")
for i,obj in enumerate(bpy.context.scene.objects):
    obj.location=((i%5)*23,(i//5)*17,0)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=="VIEW_3D": area.spaces.active.shading.color_type="VERTEX"
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name("winter.blend")),compress=True)
