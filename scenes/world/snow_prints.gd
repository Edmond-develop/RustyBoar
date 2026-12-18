extends RefCounted
## High-resolution boot details within 10 m of the camera. The coarse depth
## field handles collision and compaction independently of this visual cache.
const RES := 512
const PPM := 25.
const MAX_MARKS := 144
const DIRECTIONS := 24
const SIZE := 18
var marks: Array[Vector4]=[]
var stamps: Array[Image]=[]
var center:=Vector2.INF
var sheet: Image
var texture: ImageTexture
var dirty:=false
var redraw:=false

func _stamp(index:int)->Image:
	if stamps.is_empty(): stamps.resize(DIRECTIONS)
	if stamps[index]: return stamps[index]
	var image:=Image.create(SIZE,SIZE,false,Image.FORMAT_LA8)
	var angle:=-index*TAU/DIRECTIONS
	for j in SIZE:
		for i in SIZE:
			var p:=((Vector2(i,j)+Vector2(.5,.5)-Vector2.ONE*(SIZE*.5))/PPM).rotated(angle)
			var hw:=.122-.033*(1.-smoothstep(.0,.062,absf(p.y-.05)))
			var q:=(p.abs()-Vector2(hw-.063,.151)).max(Vector2.ZERO)
			var dist:=q.length()-.063
			if dist>.058: continue
			var edge:=smoothstep(-.044,.0,dist)
			var berm:=1.-smoothstep(.0,.046,absf(dist-.012))
			var rib:=smoothstep(-.33,.46,sin((p.y+.048*absf(p.x))*86.))
			var shade:=lerpf(.04+.132*rib,.5,edge)+.24*berm
			image.set_pixel(i,j,Color(shade,shade,shade,1.))
	stamps[index]=image
	return image

func _draw(mark:Vector4):
	var pixel:=Vector2i(((Vector2(mark.x,mark.y)-center)*PPM).round())+Vector2i.ONE*((RES-SIZE)/2)
	var img:=_stamp(int(mark.z))
	sheet.blit_rect_mask(img,img,Rect2i(0,0,SIZE,SIZE),pixel)

func add(at:Vector2,forward:Vector2,clock:float):
	var mark:=Vector4(at.x,at.y,posmod(roundi(Vector2.UP.angle_to(forward)*DIRECTIONS/TAU),DIRECTIONS),clock)
	if marks.size()>=MAX_MARKS:
		var old:Vector4=marks.pop_front()
		if Vector2(old.x,old.y).distance_squared_to(center)<216.: redraw=true
	marks.append(mark)
	if sheet and center.distance_squared_to(at)<215.:
		_draw(mark)
		dirty=true

func update(eye:Vector2,mat:ShaderMaterial):
	if marks.is_empty(): return
	if sheet==null:
		sheet=Image.create(RES,RES,false,Image.FORMAT_LA8)
	if center.distance_squared_to(eye)>25.:
		center=eye.round()
		redraw=true
	if redraw:
		sheet.fill(Color(.5,.5,.5,0.))
		for mark in marks:
			if Vector2(mark.x,mark.y).distance_squared_to(center)<216.:
				_draw(mark)
		redraw=false
		dirty=true
	if not dirty: return
	if texture==null:
		texture=ImageTexture.create_from_image(sheet)
		mat.set_shader_parameter("treads",texture)
	else:
		texture.update(sheet)
	mat.set_shader_parameter("print_window",Vector3(center.x,center.y,PPM/RES))
	dirty=false

func cover(layer):
	for i in range(marks.size()-1,-1,-1):
		var mark:=marks[i]
		var ix:=roundi(layer._ix(mark.x))
		var iz:=roundi(layer._iz(mark.y))
		if ix>=0 and ix<layer.NX and iz>=0 and iz<layer.NZ and layer.tdep[iz*layer.NX+ix]>mark.w:
			marks.remove_at(i)
			redraw=true

func clear(mat:ShaderMaterial):
	marks.clear()
	center=Vector2.INF
	redraw=true
	mat.set_shader_parameter("print_window",Vector3.ZERO)
