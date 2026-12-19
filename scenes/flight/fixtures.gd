extends Node3D
## Shared batched hardware and emissive materials for the ship interiors.
const HULL:=0
const INK:=1
const PLATE:=2
const IVORY:=3
const STRIPE:=4
const COPPER:=5
const ICE:=6
const GOLD:=7
const MINT:=8
const RED:=9
const PALETTE:=["223751","091829","436281","b7d6e2","ef7822","a24a24","81dfff","ff972b","45ffd2","ff391d"]
var mats:Array[StandardMaterial3D]=[]
var groups:={}
var lights:=[]
var cube:=BoxMesh.new()
var cyl:=CylinderMesh.new()

func _init():
	cube.size=Vector3.ONE
	cyl.radial_segments=24
	cyl.height=1.
	for i in PALETTE.size():
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(PALETTE[i])
		mat.metallic=.32
		mat.roughness=.39
		if i>=ICE:
			mat.emission_enabled=true
			mat.emission=mat.albedo_color
			mat.emission_energy_multiplier=2.2
		mats.append(mat)

func _part(p:Vector3,d:Vector3,m:int,round_shape:=false,rot:=Vector3.ZERO,parent:Node3D=null):
	var tr:=Transform3D(Basis.from_euler(rot).scaled_local(d),p)
	if parent:
		var mesh:=MeshInstance3D.new()
		mesh.mesh=cyl if round_shape else cube
		mesh.material_override=mats[m]
		mesh.transform=tr
		parent.add_child(mesh)
		return mesh
	var key:=m+(100 if round_shape else 0)
	if not groups.has(key): groups[key]=[]
	groups[key].append(tr)

func _box(x:float,y:float,z:float,w:float,h:float,d:float,m:int):
	_part(Vector3(x,y,z),Vector3(w,h,d),m)

func _batch():
	for k in groups:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=cyl if k>=100 else cube
		mm.instance_count=groups[k].size()
		for i in mm.instance_count: mm.set_instance_transform(i,groups[k][i])
		var inst:=MultiMeshInstance3D.new()
		inst.multimesh=mm
		inst.material_override=mats[k%100]
		add_child(inst)
	groups.clear()

func _lamp(p:Vector3,m:int,r:float)->OmniLight3D:
	var bulb:=OmniLight3D.new()
	bulb.omni_range=r
	bulb.light_energy=3.2
	bulb.light_color=mats[m].albedo_color
	bulb.position=p
	add_child(bulb)
	lights.append(bulb)
	return bulb

