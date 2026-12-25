shader_type spatial;
// Object-space projections stay attached as the body tumbles. The coarse
// batches share the rock colour but skip the close-range normal layers.
uniform vec3 tint : source_color;
uniform bool far_mesh = false;
uniform vec3 seed_shift;
uniform float mineral;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rubble : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rubble_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 pos;
varying vec3 axis;
varying float depth;

void vertex() {
	pos=VERTEX+seed_shift;
	axis=NORMAL;
	depth=length(MODELVIEW_MATRIX[3].xyz);
	if (far_mesh) VERTEX*=1.-smoothstep(300.,830.,depth);
}

vec3 tri(sampler2D tex,vec3 p,vec3 w) {
	return texture(tex,p.zy).rgb*w.x+texture(tex,p.xz).rgb*w.y+texture(tex,p.xy).rgb*w.z;
}

// Project the three tangent-space slope fields onto the mesh tangent plane.
vec3 slope(sampler2D tex,vec3 p,vec3 w) {
	vec2 x=texture(tex,p.zy).rg*2.-1.;
	vec2 y=texture(tex,p.xz).rg*2.-1.;
	vec2 z=texture(tex,p.xy).rg*2.-1.;
	return vec3(0.,-x.y,x.x)*w.x+vec3(y.x,0.,-y.y)*w.y+vec3(z.x,-z.y,0.)*w.z;
}

void fragment() {
	vec3 n=normalize(axis);
	vec3 w=pow(abs(n),vec3(4.));
	w/=max(.001,w.x+w.y+w.z);
	vec3 p=pos*1.17;
	vec3 face=tri(stone,p,w);
	vec3 fine=p*4.73+vec3(.17,.61,.41);
	float cavity=COLOR.r;
	float exposed=COLOR.g;
	float powder=COLOR.b;
	float value=dot(face,vec3(.3,.57,.13));
	vec3 grain=vec3(.15);
	if (!far_mesh) grain=tri(rubble,fine,w);
	if (depth<553.) {
		vec3 relief=slope(stone_normal,p,w)*1.34;
		if (!far_mesh) relief+=slope(rubble_normal,fine,w)*(.57-.29*powder);
		relief-=n*dot(n,relief);
		vec3 bumped=normalize(n+relief*(1.-smoothstep(156.,553.,depth)));
		NORMAL=normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*bumped);
	}
	float fleck=dot(grain,vec3(.30,.58,.12));
	vec3 rock=mix(vec3(value),face,.23);
	rock*=mix(.67,1.51,smoothstep(.04,.40,fleck));
	vec3 iron=mix(vec3(.83,.88,1.),vec3(1.19,.94,.79),smoothstep(.35,.76,exposed));
	float ridge=smoothstep(.18,.48,value)*exposed;
	float contrast=smoothstep(.04,.31,value);
	ALBEDO=clamp(rock*tint*iron*(.42+1.45*cavity)*(.76+.41*contrast+.56*ridge),vec3(.009),vec3(.78));
	ROUGHNESS=clamp(.79+.23*powder-.33*ridge-.21*mineral,.4,1.);
	METALLIC=mineral*(.35+.65*ridge);
	AO=clamp(.12+cavity*1.06,.15,1.);
	AO_LIGHT_AFFECT=.48;
}
