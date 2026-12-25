shader_type sky;
#include "res://scenes/flight/nebula.gdshaderinc"
uniform vec3 orbit_center=vec3(811.,-220.,-180.);

uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D horizon : repeat_enable, filter_linear_mipmap;

uniform float orbit=0.;
uniform float night=0.;
uniform float dusk=0.;

float stars(vec3 d,float density) {
	vec3 cell=d*density;
	vec3 tile=floor(cell);
	float n=fract(sin(dot(tile,vec3(127.1,311.7,74.7)))*4375.21);
	vec3 local=fract(cell)-.5;
	float dist=length(local);
	return smoothstep(.972,1.,n)*(1.-smoothstep(.021,.158,dist));
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(0.0, d.y);
	float alt=radians(34.-24.*dusk);
	float az=radians(138.+18.*night);
	vec3 sun_dir=vec3(sin(az)*cos(alt),sin(alt),cos(az)*cos(alt));
	float mu = max(0.0,dot(d,sun_dir));
	vec3 air = mix(vec3(0.82,0.98,1.08), vec3(1.48,1.01,0.63), pow(mu,5.0));
	vec3 c = mix(air,vec3(0.043,0.165,0.36),1.0-exp(-h*3.35));

	air=mix(air,vec3(1.38,.47,.216),dusk*.83);
	c=mix(c,vec3(.69,.136,.065)+air*.5,dusk*exp(-h*4.6));
	vec3 dark=mix(vec3(.051,.092,.17),vec3(.002,.006,.026),1.-exp(-h*5.5));
	if(night>.001){
		float band=exp(-abs(dot(d,normalize(vec3(.34,-.67,.67))))*8.);
		float dust=textureLod(weather,d.xy*.66+d.z*.21,1.).r;
		dark+=vec3(.048,.089,.147)*band*dust*dust;
		dark+=vec3(.84,.9,1.)*(stars(d,86.)*2.35+stars(d,171.)*.93)*smoothstep(.05,.4,h);
		c=mix(c,dark,night);
	}
	// Lose surface landmarks in the cloud deck before the stars come through.
	float visibility=1.-smoothstep(.0,.32,orbit);
	vec3 clear_air=c;
	// A tilted gas giant. Clip the far side of the rings against its disc.
	vec3 axis = normalize(vec3(-0.41,0.371,-1.0));
	vec3 right = normalize(cross(axis,vec3(0,1,0)));
	vec2 q = vec2(dot(d,right), dot(d,cross(right,axis)))/0.123;
	q = mat2(vec2(.95,-.312),vec2(.312,.95))*q;
	float r2 = dot(q,q);
	if (dot(axis,d)>0.93 && r2<6.0) {
		float face = sqrt(max(0.0,1.0-r2));
		float y = q.y + face*.165;
		vec3 belts = textureLod(weather,vec2(q.x*.026,y*.53),1.0).rgb;
		float striae = smoothstep(.3,.72,belts.r*.58+belts.g*.42+belts.b*.22);
		vec3 planet = mix(vec3(.58,.71,.83),vec3(1.0,.76,.53),striae);
		float phase = smoothstep(-.09,.65,dot(vec3(q,face),vec3(.86,.49,-.13)));
		planet = mix(c*.81,planet,phase*.83) + vec3(.24,.38,.48)*pow(1.0-face,4.0);
		planet*=mix(vec3(1.),vec3(.34,.48,.68),night);
		c = mix(c,planet,1.0-smoothstep(.983,1.015,r2));
		float ring = length(q*vec2(1.0,6.0));
		float mask = smoothstep(1.22,1.34,ring)*(1.0-smoothstep(2.07,2.2,ring));
		if (q.y<0.0 && r2<1.0) mask = 0.0;
		mask *= .38+.08*cos(ring*99.0)-.26*(1.0-smoothstep(.025,.055,abs(ring-1.89)));
		c = mix(c,vec3(1.25,1.05,.86)*(1.-night*.59),mask);
	}
	c=mix(clear_air,c,visibility);
	vec2 p = d.xz/max(h+.046,.046)*.087;
	vec3 billow = texture(weather,p*vec2(.64,1.1)).rgb;
	float cloud = smoothstep(.44,.8,dot(billow,vec3(.56,.32,.12)) + .1*texture(weather,p*vec2(.71,4.2)).g);
	vec3 vapor=mix(vec3(.59,.76,.91),air,cloud);
	vapor=mix(vapor,vec3(.028,.052,.098)+.029*billow.g,night);
	c=mix(c,vapor,cloud*.76);
	c += visibility*mix(vec3(1.0,.78,.46),vec3(.14,.28,.46),night)*(.38*pow(mu,12.0)+1.9*pow(mu,120.0)+8.0*smoothstep(.99984,.99994,mu));

	if (d.y<.35) {
		float pitch = h/max(.1,length(d.xz));
		vec3 peak = texture(horizon,vec2(atan(d.x,-d.z)/TAU+.5,clamp(1.0-pitch/.36,.003,.997))).rgb;
		vec3 crag = mix(vec3(.031,.088,.173),vec3(.85,.76,.66),peak.r);
		float haze = clamp(.09+peak.g*.31+.52*exp(-h*12.0),0.0,1.0);
		c = mix(c,mix(crag,air,haze)*mix(vec3(1.),vec3(.024,.043,.08),night),visibility*peak.b*(1.0-smoothstep(.326,.35,pitch)));
		// Merge the lowest part of the strip with the colour of the distant terrain.
		c = mix(vec3(.414,.633,.876)*(1.-.94*night),c,smoothstep(.008,.188,h));
		// The slope can expose sky below eye level. Continue the fog colour downwards.
		c = mix(c,vec3(.395,.596,.825)*(1.-.94*night),smoothstep(.08,.38,-d.y));
	}
	if(orbit>0.){
		// Track the visible limb from the cloud tops to the departure heading.
		float turn=smoothstep(.22,1.,orbit);
		vec3 axis_out=normalize(mix(vec3(0.,-1.,-.08),normalize(orbit_center),turn));
		float ratio=mix(.998,528./length(orbit_center),turn);
		float facing=dot(axis_out,d);
		float edge=facing-sqrt(1.-ratio*ratio);
		vec3 space=nebula(weather,d);
		vec3 normal=normalize(d*(facing-sqrt(max(0.,facing*facing+ratio*ratio-1.)))-axis_out);
		vec3 clouds=texture(weather,normal.xy*.79+normal.z*.13).rgb;
		float ice=smoothstep(.32,.68,clouds.r*.65+clouds.g*.35);
		vec3 sea=mix(vec3(.015,.116,.34),vec3(.73,.88,1.),ice);
		float day=smoothstep(-.23,.86,dot(normal,normalize(vec3(-.84,.49,.26))));
		space=mix(space,sea*(.087+.91*day),smoothstep(-.008,.003,edge));
		space+=vec3(.13,.5,1.21)*exp(-abs(edge)*mix(13.,47.,turn));
		c=mix(c,space,orbit);
	}
	COLOR = c * .79;
}
