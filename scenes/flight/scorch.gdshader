shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool torn;
uniform float front = 1.0;
uniform float glow = 0.0;

// Draw the lip down onto the backing as the weld advances along local Z.
void vertex() {
	float closed = smoothstep(front - .045, front + .055, UV2.x);
	VERTEX.x *= 1.0 - .78 * closed;
}

void fragment() {
	float soot = texture(grain, UV2 * 1.8).r;
	float grit = texture(grain, UV2 * 9.0).r;
	float lip = smoothstep(.25, .34, UV.x) * (1.0 - smoothstep(.41, .56, UV.x));
	float wear = UV.x + (soot - .5) * .32 + (grit - .5) * .22;
	ALPHA = 1.0 - smoothstep(.57, .98, wear);
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * (.29 + .83 * grit);
	SPECULAR = .04 + lip * .56;
	ROUGHNESS = .94 - lip * .52;
	METALLIC = .69 * lip;
	if (torn) {
		float hot_edge = 1.0 - smoothstep(.0, .04, abs(UV.x - .318));
		float z = UV2.x;
		float behind = z - front;
		float closed = smoothstep(-.04,.045,behind);
		float axis = UV2.y + .006*sin(34.0*z) + .008*(grit-.5);
		float ripple = .5 + .5*cos(161.0*(z + 11.0*axis*axis));
		float seam = (1.0 - smoothstep(.016,.033,abs(axis) + .005*ripple)) * closed;
		float fill = (1.0 - smoothstep(.27,.53,wear)) * closed;
		ALBEDO = mix(ALBEDO, vec3(.14,.16,.22)*(.36+grit),fill);
		ALBEDO = mix(ALBEDO, vec3(.39,.45,.51)*(.52+.65*ripple),seam);
		ROUGHNESS = mix(ROUGHNESS,.35,seam);
		METALLIC = max(METALLIC,.68*seam);
		EMISSION = vec3(.54,.116,.017) * hot_edge * soot * smoothstep(.44,.62,grit) * (1.0-closed);
		EMISSION += vec3(3.0,.48,.06)*seam*glow*exp(-max(behind,0.0)*6.0);
	}
}
