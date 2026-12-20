// noise_value.gdshaderinc - value noise: random values on the lattice, smoothly interpolated (quintic). Soft blobs, cheapest smooth noise.
// nz_value(p)  returns 0..1.
#ifndef NZ_VALUE_INC
#define NZ_VALUE_INC

#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/common.gdshaderinc"

float nz_value(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = mix(mix(ez_hash13(i), ez_hash13(i + vec3(1, 0, 0)), f.x), mix(ez_hash13(i + vec3(0, 1, 0)), ez_hash13(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(ez_hash13(i + vec3(0, 0, 1)), ez_hash13(i + vec3(1, 0, 1)), f.x), mix(ez_hash13(i + vec3(0, 1, 1)), ez_hash13(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

#endif
