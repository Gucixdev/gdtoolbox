// noise_perlin.gdshaderinc - Perlin gradient noise (Ken Perlin's improved noise, 12 edge gradients from a hash). No blocky look of
// value noise, features are the same size everywhere, zero at the lattice points.
// nz_perlin(p)  returns 0..1 (the raw -1..1 value is remapped).
#ifndef NZ_PERLIN_INC
#define NZ_PERLIN_INC

#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/common.gdshaderinc"

float _nz_grad(vec3 cell, vec3 d) {
	int h = int(ez_hash13(cell) * 12.0) % 12;
	// the 12 edge directions of a cube: (+-1,+-1,0) (+-1,0,+-1) (0,+-1,+-1)
	vec3 g;
	if (h == 0) g = vec3(1, 1, 0);
	else if (h == 1) g = vec3(-1, 1, 0);
	else if (h == 2) g = vec3(1, -1, 0);
	else if (h == 3) g = vec3(-1, -1, 0);
	else if (h == 4) g = vec3(1, 0, 1);
	else if (h == 5) g = vec3(-1, 0, 1);
	else if (h == 6) g = vec3(1, 0, -1);
	else if (h == 7) g = vec3(-1, 0, -1);
	else if (h == 8) g = vec3(0, 1, 1);
	else if (h == 9) g = vec3(0, -1, 1);
	else if (h == 10) g = vec3(0, 1, -1);
	else g = vec3(0, -1, -1);
	return dot(g, d);
}

float nz_perlin(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float n000 = _nz_grad(i, f);
	float n100 = _nz_grad(i + vec3(1, 0, 0), f - vec3(1, 0, 0));
	float n010 = _nz_grad(i + vec3(0, 1, 0), f - vec3(0, 1, 0));
	float n110 = _nz_grad(i + vec3(1, 1, 0), f - vec3(1, 1, 0));
	float n001 = _nz_grad(i + vec3(0, 0, 1), f - vec3(0, 0, 1));
	float n101 = _nz_grad(i + vec3(1, 0, 1), f - vec3(1, 0, 1));
	float n011 = _nz_grad(i + vec3(0, 1, 1), f - vec3(0, 1, 1));
	float n111 = _nz_grad(i + vec3(1, 1, 1), f - vec3(1, 1, 1));
	float v = mix(mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y), mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y), u.z);
	return clamp(v * 0.7 + 0.5, 0.0, 1.0);   // the raw range of this gradient set is about +-0.7
}

#endif
