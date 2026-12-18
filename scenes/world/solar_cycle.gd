extends Node
## The host already replicates level.elapsed once per second. Sample that clock
## instead of accumulating an independent timer in each weather region.
const HALF_PERIOD:=300.
const TWILIGHT:=12.
var night:=0.
var _sun:DirectionalLight3D
var _env:Environment
var _sky:ShaderMaterial
var _light:Color
var _ambient:float
var _fog:float
var _angles:Vector3
var _previous:=-1.

static func darkness(t:float)->float:
	var phase:=fposmod(t,HALF_PERIOD*2.)
	if t<HALF_PERIOD-TWILIGHT: return 0.
	if phase<TWILIGHT: return 1.-smoothstep(-TWILIGHT,TWILIGHT,phase)
	if phase>HALF_PERIOD+TWILIGHT:
		return 1.-smoothstep(-TWILIGHT,TWILIGHT,phase-HALF_PERIOD*2.)
	return smoothstep(HALF_PERIOD-TWILIGHT,HALF_PERIOD+TWILIGHT,phase)

func _ready():
	add_to_group("solar_cycle")
	_sun=get_node("../Sun")
	var sky_node:WorldEnvironment=get_node("../WorldEnvironment")
	# Do not leave a dark shared resource behind after restarting the level.
	_env=sky_node.environment.duplicate()
	_env.sky=_env.sky.duplicate()
	_sky=_env.sky.sky_material.duplicate()
	_env.sky.sky_material=_sky
	sky_node.environment=_env
	_light=_sun.light_color
	_ambient=_env.ambient_light_energy
	_fog=_env.fog_light_energy
	_angles=_sun.rotation_degrees
	process_priority=32
	apply_time(0.)

func _process(_delta:float):
	apply_time(get_parent().elapsed)

func apply_time(t:float):
	night=darkness(t)
	# Sky radiance maps need updating only during twilight.
	var k:=snappedf(night,.002)
	if k==_previous: return
	_previous=k
	var dusk:=4.*k*(1.-k)
	_sky.set_shader_parameter("night",k)
	_sky.set_shader_parameter("dusk",dusk)
	# Weather owns light energy and local fog density. Tint the key light
	# independently so passing through a storm cannot reset the cycle.
	_sun.light_color=_light.lerp(Color(.29,.415,.635),k).lerp(Color(1.,.559,.306),dusk*.81)
	_sun.rotation_degrees=Vector3(_angles.x+24.*dusk,_angles.y+18.*k,_angles.z)
	_env.fog_light_energy=_fog*lerpf(1.,.063,k)
	_env.ambient_light_energy=_ambient*lerpf(1.,.6,k)
