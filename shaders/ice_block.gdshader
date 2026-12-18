shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;
// Глыба льда, в которую вмёрз дрон. Похожа на настоящий лёд:
//  * сквозь неё видно скафандр — с преломлением (картинка позади чуть искажена гранями);
//  * толща голубеет, края и рёбра светлее;
//  * белёсые пятна инея и наледи, у основания лёд мутнее;
//  * внутри — пузырьки воздуха и плоскости трещин, блики на гранях;
//  * cracks 0..1 — трещины от ударов (растут, пока раскалываешь);
//  * crush 0..1 — глыба на дне: лёд мутнеет и трескается от давления.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float cracks : hint_range(0.0, 1.0) = 0.0;
uniform float crush : hint_range(0.0, 1.0) = 0.0;
uniform float inner_view : hint_range(0.0, 1.0) = 0.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
varying vec3 lp;

vec3 hash33(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

float hash13(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x),
			mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x),
			mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// x — расстояние до ребра ячейки (трещина), y — до центра ячейки (пузырёк), z — id
vec3 cells(vec3 p) {
	vec3 ip = floor(p);
	vec3 fp = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	float id = 0.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 h = hash33(ip + g);
				vec3 r = g + h - fp;
				float d = dot(r, r);
				if (d < f1) {
					f2 = f1;
					f1 = d;
					id = h.x;
				} else if (d < f2) {
					f2 = d;
				}
			}
		}
	}
	return vec3(sqrt(f2) - sqrt(f1), sqrt(f1), id);
}

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec3 n=normalize(NORMAL);
	float cosine=clamp(dot(n,VIEW),0.,1.);
	float rim=pow(1.-cosine,2.4);
	float core=smoothstep(.22,.91,cosine);
	// A fixed surface with a moving crystallisation front keeps the suit in place.
	vec2 frost_uv=vec2(lp.x*.79+lp.z*.61,lp.y-.28*lp.z);
	vec2 relief_xy=texture(relief,frost_uv*.59).rg*2.-1.;
	float grain=noise3(lp*14.);
	float drift=noise3(lp*3.2);
	float front=mix(-1.36,1.93,grow)-lp.y+.30*(drift-.5)+.095*(grain-.5);
	if(front<-.05) discard;
	float band=1.-smoothstep(.0,.11,abs(front));
	float basal=1.-smoothstep(-.95,-.47,lp.y);
	float frost=clamp(.51*basal+smoothstep(.53,.83,drift)*(.24+.54*rim)+.13*grain*rim,0.,1.);
	vec3 view_obj=transpose(mat3(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX)*VIEW;
	vec3 sub=lp-normalize(view_obj)*(.055+.09*drift);
	vec3 veins=cells(sub*2.15+vec3(3.1,.4,1.1));
	float width=max(.003,.58*fwidth(veins.x));
	float hair=(1.-smoothstep(.002,.006+width,veins.x))*smoothstep(.49,.74,grain);
	vec3 air=cells(sub*vec3(9.,6.5,9.)+23.);
	float bubbles=(1.-smoothstep(.014,.059,air.y))*step(.59-.25*basal,air.z);
	float fracture=0.;
	if(cracks+crush>.001){
		vec3 damage=cells(lp*3.22+drift*.25+vec3(relief_xy,grain-.5)*.064);
		float opening=max(crush,cracks);
		float active=smoothstep(damage.z*.86,damage.z*.86+.13,opening);
		fracture=active*(1.-smoothstep(.002,.009+.039*opening,damage.x));
	}
	float glint=pow(max(0.,dot(reflect(-VIEW,n),normalize(vec3(-.54,.72,.44)))),23.);
	float fleck=.48*hair+.74*fracture+.57*bubbles;
	float edge=clamp(rim*.83+frost+band*.66+fleck+crush*.08,0.,1.);
	// Preserve the faceplate and chest through the centre. Refract mostly at grazing angles.
	vec2 wiggle=vec2(grain-.5,drift-.5);
	vec2 offset=(n.xy+wiggle*.18+relief_xy*.19)*mix(.003,.022,1.-core)*mix(1.,.50,inner_view);
	vec3 scene=textureLod(screen_tex,clamp(SCREEN_UV-offset,vec2(.002),vec2(.998)),.68*frost).rgb;
	vec3 transmission=exp(-vec3(.38,.123,.052)*(.36+.83*(1.-core)+.44*crush));
	vec3 scatter=mix(vec3(.13,.41,.58),vec3(.81,.95,1.),clamp(edge+.3*grain,0.,1.));
	float veil=clamp(.06+.72*edge+.08*(1.-core)+.08*crush,0.,.86);
	if(inner_view>.5) veil*=.36+.44*rim;
	NORMAL=normalize(n+vec3(relief_xy,0.)*.132);
	ALBEDO=scatter*veil*.48;
	EMISSION=scene*transmission*(1.-veil)+scatter*(veil*.46+fleck*.31+band*.34)+vec3(.45,.71,.88)*glint*(1.-inner_view)*.54;
	ROUGHNESS=mix(.115,.53,frost);
	SPECULAR=.38+.21*rim;
	ALPHA=smoothstep(-.05,.01,front)*mix(.65,.99,clamp(edge*1.7+.13,0.,1.));
}
