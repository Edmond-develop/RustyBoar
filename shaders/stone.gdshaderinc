// MultiMesh scales the same segment differently across and along the trail.
// Inverse transpose for orthogonal axes, including non-uniform instance scale.
vec3 surface_normal(mat3 basis, vec3 n) {
	vec3 sq = vec3(dot(basis[0],basis[0]), dot(basis[1],basis[1]), dot(basis[2],basis[2]));
	return normalize(basis * (n / max(sq, vec3(.0000001))));
}

// Triplanar mapping in metres. Only evaluate a plane if it contributes.
// Transform normal slopes back through each projection before blending.
vec3 plane_weights(vec3 n) {
	vec3 w = n*n;
	w = max(w*w - vec3(.004),vec3(0.));
	return w / max(.0001,w.x+w.y+w.z);
}
void strata_plane(sampler2D color_map, sampler2D normal_map, vec2 uv, float near_k,
		float weight, vec2 warp, out vec3 tint, out vec2 slope) {
	tint=vec3(0.);
	slope=vec2(0.);
	if(weight>.0001) {
		vec2 a = uv + warp;
		vec2 b = vec2(.8*uv.x-.6*uv.y,.6*uv.x+.8*uv.y)*3.47+vec2(.17,.61)-warp;
		vec3 rock = texture(color_map,a).rgb;
		if(near_k>.005) {
			vec2 macro = texture(normal_map,a).rg*2.-1.;
			vec3 grit = texture(color_map,b).rgb;
			vec2 fine = texture(normal_map,b).rg*2.-1.;
			fine=vec2(.8*fine.x+.6*fine.y,-.6*fine.x+.8*fine.y);
			rock=mix(rock,grit,.41*near_k);
			slope=(macro*.78+fine*.55)*near_k*weight;
		}
		tint=rock*weight;
	}
}
vec3 exposed_stone(sampler2D color_map, sampler2D normal_map, vec3 point, vec3 n,
		float scale, float near_k, float region, out vec3 pert) {
	vec3 w=plane_weights(n);
	vec3 p=point*scale;
	vec2 warp=vec2(region-.5,.45-region)*.35;
	vec3 cx,cy,cz;
	vec2 nx,ny,nz;
	strata_plane(color_map,normal_map,p.zy,near_k,w.x,warp,cx,nx);
	strata_plane(color_map,normal_map,p.xz,near_k,w.y,-warp,cy,ny);
	strata_plane(color_map,normal_map,p.xy,near_k,w.z,warp.yx,cz,nz);
	pert=vec3(ny.x+nz.x,nx.y+nz.y,nx.x+ny.y);
	pert-=n*dot(n,pert);
	return cx+cy+cz;
}
