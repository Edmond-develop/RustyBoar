shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_back, shadows_disabled;
varying float axial;

void vertex() {
	axial = (VERTEX.y + 0.5) * length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	// Project radius perpendicular to the ray, including grazing camera angles.
	vec3 axis = normalize((VIEW_MATRIX * MODEL_MATRIX)[1].xyz);
	vec3 across = VIEW-axis*dot(VIEW,axis);
	float r = abs(dot(cross(NORMAL,axis),across))/max(length(across),.001);
	float a = axial*2.7-TIME*12.0;
	float spark = pow(max(0.,cos(axial*1.35-TIME*9.5)),14.);
	float strand = abs(r-.20-.065*sin(a)-.03*sin(a*2.13));
	float halo = exp(-4.6*r)*(1.-smoothstep(.72,1.,r));
	float wire = exp(-strand*90.)*(.22+.16*cos(a*.44));
	float core = 1.-smoothstep(.044,.124,r);
	// Preserve the amber fringe even against sunlit snow.
	ALBEDO = vec3(1.62,.105,.004)*(1.+spark*.46+wire)
			+ vec3(1.,.57,.14)*(core*3.+spark*exp(-r*9.));
	ALPHA = clamp(halo*.83 + core + wire,0.,1.);
}
