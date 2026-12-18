shader_type spatial;
varying vec3 local;
void vertex(){ local = VERTEX; }
float grain(vec3 p){
	vec3 q = fract(floor(p)*vec3(.1031,.11369,.13787));
	q += dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z)-.5;
}
void fragment(){
	float noise = grain(local*360.);
	vec3 col = COLOR.rgb;
	if(UV.y<0.){
		float a = local.y*191.+local.z*154.+4.*sin(4.*local.x+local.z)+sin(11.*local.x+local.y);
		float grainline=sin(a+1.6*sin(a*.17))+0.55*sin(a*2.7+sin(a*.13));
		col *= 1.+grainline*.109+noise*.14;
	}
	ALBEDO=col*(.98+noise*.095);
	ROUGHNESS=clamp(abs(UV.y)+noise*.16,.17,.95);
	METALLIC=UV.x;
	EMISSION=col*(UV.y>1. ? 2.4 : .075+UV.x*.09);
}
