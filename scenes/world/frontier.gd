extends RefCounted
## Physical footprint of Borea. Width is measured across the old terrain and
## both of its wings. Latitude cuts are snapped to the 1.5 m central grid.
const Z := [2615., 1940., 534.5, -3389.5, -4259.5, -5459.5]
const OLD_HALF := [270., 990., 2634., 516., 452.]
const FACTOR := 3.
const MAX_X := 2634. * FACTOR
const CENTER_Z := (2615. - 5459.5) * .5
const HILL := preload("res://scenes/world/snow_hill_layout.gd")

# Pairs of supply shelters, away from the mandatory route. The coordinates
# are also used by the paper atlas and the deterministic metal registry.
const CAMPS := [
	Vector2(452,2432), Vector2(-533,2491),
	Vector2(1182,1650), Vector2(-1701,1238), Vector2(2302,740),
	Vector2(-3310,328), Vector2(5145,-974), Vector2(-6468,-1412),
	Vector2(2884,-1980), Vector2(-6140,-2966), Vector2(4380,-2770),
	Vector2(993,-3714), Vector2(-1144,-3940),
	Vector2(-894,-4656), Vector2(1022,-5002)
]

static func half_width(z: float) -> float:
	if z > Z[0] or z < Z[-1]: return 0.
	for i in OLD_HALF.size():
		if z >= Z[i+1]: return OLD_HALF[i] * FACTOR
	return 0.

static func inside(x: float, z: float) -> bool:
	var w := half_width(z)
	return w > 0. and absf(x) <= w

# Non-overlapping rectangles describing the entire outer perimeter.
static func rim_distance(ax: float, z: float) -> float:
	var d := minf(half_width(z) - ax, minf(Z[0]-z, z-Z[-1]))
	d = minf(d, Vector2(maxf(810.-ax,0.),1940.-z).length())
	d = minf(d, Vector2(maxf(2970.-ax,0.),534.5-z).length())
	d = minf(d, Vector2(maxf(1548.-ax,0.),z+3389.5).length())
	d = minf(d, Vector2(maxf(1356.-ax,0.),z+4259.5).length())
	return maxf(0., d)

# Cache nearby latitudes. Each camp has a gentle east-west approach,
# then a level pad larger than the coarsest triangle.
var _near := {}
var _pads := {}
var relief := FastNoiseLite.new()
var detail := FastNoiseLite.new()

func _init(world_seed: int):
	relief.seed = world_seed+381
	relief.frequency = .00086
	relief.fractal_octaves = 2
	detail.seed = world_seed+218
	detail.frequency = .004
	detail.fractal_octaves = 2
	for site in CAMPS:
		_pads[site] = _base(site.y)+relief.get_noise_2d(site.x, site.y)*6.
		for band in range(floori((site.y-240.)/256.),floori((site.y+240.)/256.)+1):
			if not _near.has(band): _near[band]=[]
			_near[band].append(site)

# Keep the original route, ice beds and scripted heights. Cut traversable
# passes across the old retaining ridges rather than sealing the new land off.
func influence(ax: float, z: float) -> float:
	if z > 230.:
		var margin := IceRiver.hw_at(z)
		var shore := smoothstep(margin+1., margin+62., ax)
		var lake := smoothstep(274., 498., ax)
		var tundra := lerpf(lake,smoothstep(48.,70.,ax),smoothstep(2315.,2350.,z))
		var field := lerpf(shore,tundra,smoothstep(1918.,1936.,z))
		return lerpf(smoothstep(760.,1330.,ax),field,smoothstep(230.,300.,z))
	if z > -220.: return lerpf(smoothstep(760.,1330.,ax),smoothstep(495.,920.,ax),smoothstep(-60.,-220.,z))
	if z > -2230.: return smoothstep(495., 920., ax)
	if z > -3428.:
		var waste := lerpf(smoothstep(495.,920.,ax),smoothstep(218.,285.,ax),smoothstep(-2230.,-2354.,z))
		return lerpf(waste,smoothstep(354.,540.,ax),smoothstep(-3360.,-3428.,z))
	if z > -4288.:
		var pass_cut := 1. - smoothstep(28., 84., minf(absf(z+3700.), absf(z+3940.)))
		var cut := smoothstep(lerpf(354., 74., pass_cut), lerpf(540., 112., pass_cut), ax)
		return lerpf(cut,smoothstep(288.,366.,ax),smoothstep(-4200.,-4288.,z))
	return smoothstep(288., 366., ax)

func _base(z: float) -> float:
	var alt := lerpf(9.,1.,smoothstep(1860.,2380.,z))
	if z<245. and z> -2420.:
		var alpine := smoothstep(245.,-320.,z)*(1.-smoothstep(-1840.,-2420.,z))
		alt=lerpf(alt,HILL.slope_y(z),alpine)
	if z < -2250.: alt=lerpf(alt,2.,smoothstep(-2250.,-2470.,z))
	if z < -3310.: alt=lerpf(alt,AvalancheLayout.floor_y(AvalancheLayout.s_of(z)),smoothstep(-3310.,-3500.,z))
	return alt

func elevation(x: float, z: float) -> float:
	var ax := absf(x)
	var n := relief.get_noise_2d(x,z)
	var fine := detail.get_noise_2d(x,z)
	var roll := relief.get_noise_2d(x*.56+734.,z*.48-360.)
	var base := _base(z)
	var alpine := smoothstep(245.,-320.,z)*(1.-smoothstep(-1840.,-2420.,z))
	var lowland := smoothstep(-2250.,-2470.,z)
	var glacier := smoothstep(-3310.,-3500.,z)
	var peak := smoothstep(-4190.,-4510.,z)
	var height := lerpf(125., 27., smoothstep(1650.,2370.,z))
	height = lerpf(lerpf(height,220.,alpine),122.,lowland)
	height = lerpf(lerpf(height,155.,glacier),206.,peak)
	var spine := lerpf(1100.+roll*320.,3650.+roll*1380.,alpine)
	spine=lerpf(spine,1520.+roll*550.,lowland)
	spine=lerpf(spine,865.+roll*290.,glacier)
	spine=lerpf(spine,756.+roll*350.,peak)
	var valley := 1.-smoothstep(65.,280.+145.*alpine,absf(ax-spine))
	var ridge := pow(maxf(0.,1.-absf(n+.3*roll)),3.) * smoothstep(-.41,.4,roll+fine*.22)
	var plateau := 1. - .9*valley
	var approach := smoothstep(34., 460., ax)
	var h := base + fine*3.1 + (height*ridge + 14.*n + 4.*fine)*plateau*approach
	var sector := floori(z/256.)
	if _near.has(sector):
		var floodplain := 0.
		var target := base + n*6. + fine*1.1
		var bend := 22.*sin(ax*.008) + roll*18.
		for p:Vector2 in _near[sector]:
			var dz := absf(z-p.y-bend)
			floodplain=maxf(floodplain,1.-smoothstep(62.,184.,dz))
			var distance := maxf(absf(p.x-x),absf(p.y-z))
			if distance < 95.:
				target=lerpf(target,_pads[p],1.-smoothstep(38.,95.,distance))
				floodplain=1.
		h=lerpf(h,target,floodplain)
	if z>300. and z<1918. and ax<680.:
		h = lerpf(8.,h,smoothstep(565.,680.,ax))
	var rim := 1.-smoothstep(0., 140., rim_distance(ax,z))
	return h + rim * rim * (174. + 59.*n + 19.*fine)
