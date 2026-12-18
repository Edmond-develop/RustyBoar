shader_type spatial;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool mineral = false;
uniform bool meadow = false;
uniform sampler2D moss : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 model_pos;
varying vec3 model_n;
#include "res://shaders/stone.gdshaderinc"

void vertex() {
	// Static outcrops keep a common grain scale across different instance sizes.
	model_pos = mineral ? (MODEL_MATRIX*vec4(VERTEX,1.)).xyz : VERTEX;
	model_n = mineral ? surface_normal(mat3(MODEL_MATRIX), NORMAL) : NORMAL;
}

void fragment() {
	// Blender UV carries the finish. Projection stays attached to moving props.
	vec3 weights = abs(model_n);
	weights *= weights;
	weights *= weights;
	weights /= max(.001,weights.x+weights.y+weights.z);
	vec3 p = model_pos * (mineral ? vec3(.34,.49,.34) : vec3(.87));
	vec3 a = texture(patina,p.zy).rgb;
	vec3 b = texture(patina,p.xz).rgb;
	vec3 c = texture(patina,p.xy).rgb;
	float dirt = dot(weights,vec3(a.r,b.r,c.r));
	vec3 n = (a.bbg-.5)*vec3(0,1,1)*weights.x + (b.ggb-.5)*vec3(1,0,1)*weights.y + (c.gbg-.5)*vec3(1,1,0)*weights.z;
	vec3 base = COLOR.rgb;
	float wear = smoothstep(.59,.82,dirt);
	float exposed = smoothstep(.18,.35,UV.y);
	if (mineral) {
		float snow = smoothstep(.48,.84,model_n.y + (dirt-.5)*.8);
		vec3 cap = vec3(.75,.86,.93);
		if (meadow) {
			cap = texture(moss,p.xz).rgb*vec3(.68,1.08,1.21);
			snow = smoothstep(.18,.67,model_n.y + dirt-.5);
		}
		base = mix(vec3(.051,.079,.102)*(dirt*1.94+.26),cap,snow);
	} else {
		base = mix(base,vec3(.174,.089,.045),wear*exposed*.58);
		base += (1.0-smoothstep(.04,.275,dirt))*.31*exposed;
	}
	ALBEDO = base*(.61+.82*dirt);
	ROUGHNESS = mineral ? .87 : clamp(UV.y+(dirt-.5)*.46,.1,.97);
	METALLIC = mineral ? .0 : clamp(UV.x,0.0,1.0)*(1.0-wear);
	EMISSION = COLOR.rgb*max(0.0,UV.x-1.0)*2.1;
	NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(mineral ? n : MODEL_NORMAL_MATRIX*n,0.0)).xyz*(mineral?1.12:.45));
}
