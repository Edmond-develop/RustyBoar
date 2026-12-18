shader_type spatial;
render_mode unshaded, cull_back;
uniform float charge : hint_range(0,1) = 1.0;
uniform float firing = 0.0;
varying vec2 disc;
void vertex() { disc = VERTEX.xy / .079; }
float band(float r, float at, float width, float aa) {
	return 1.0-smoothstep(width,width+aa,abs(r-at));
}
void fragment() {
	vec2 p = disc;
	float r = length(p);
	float a = atan(p.y,p.x+.00001);
	float aa = max(fwidth(r),.002);
	float blade = smoothstep(.19,.42,cos(12.*a+5.0*r-TIME*(.45+firing*3.)));
	float slits = smoothstep(-.8,-.52,cos(18.*a));
	float rotor = band(r,.505,.108,aa)*(.15+.65*blade);
	float dial = band(r,.826,.072,aa)*slits+band(r,.681,.012,aa);
	float pin = 1.-smoothstep(.17,.335+firing*.065,r);
	float energy = charge*charge*(.97+.03*sin(TIME*3.3));
	vec3 ice = vec3(.042,.72,1.0);
	vec3 steel = vec3(.006,.025,.042)+vec3(.02,.044,.061)*(rotor+dial);
	ALBEDO = steel;
	ALBEDO += energy * (ice*(2.25*rotor+2.6*dial+band(r,.34,.023,aa)*3.0)
		+ vec3(.64,.99,1.)*pin*5.2 + ice*.27*(1.-r))*(1.+firing*1.35);
}
