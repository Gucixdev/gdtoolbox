// noise.gdshaderinc - the noise layers: picks an algorithm, stacks octaves and applies the result where the layer says.
// The algorithms themselves are one file each: noise_white, noise_value, noise_perlin, noise_voronoi, noise_blue.
//
//   nz_eval(kind, p, pixel, scale, octaves, lacunarity, gain)   one noise value 0..1 with fractal octaves (pixel = FRAGCOORD.xy, for blue)
//
// Up to NZ_MAX layers (Mat packs NoiseLayer resources into the arrays below):
//   noise_a = (kind, scale, octaves, gain)   noise_b = (lacunarity, contrast, bias, speed)   noise_c = (target, strength, space, seed)
//   noise_d = (invert, 0, 0, 0)              noise_col_a / noise_col_b = the two colours of the layer
#ifndef NZ_INC
#define NZ_INC

#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/noise_white.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/noise_value.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/noise_perlin.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/noise_voronoi.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/noise_blue.gdshaderinc"

#define NZ_MAX 4

group_uniforms noise_layers;
uniform int noise_count = 0;
uniform vec4 noise_a[NZ_MAX];
uniform vec4 noise_b[NZ_MAX];
uniform vec4 noise_c[NZ_MAX];
uniform vec4 noise_d[NZ_MAX];
uniform vec4 noise_col_a[NZ_MAX];
uniform vec4 noise_col_b[NZ_MAX];
group_uniforms;

// kinds: 0 white, 1 value, 2 perlin, 3 voronoi F1, 4 voronoi F2, 5 voronoi edge (F2-F1), 6 voronoi cell id, 7 blue (formula), 8 blue (texture)
float nz_single(int kind, vec3 p) {
	if (kind == 0) return nz_white(p);
	if (kind == 1) return nz_value(p);
	if (kind == 2) return nz_perlin(p);
	if (kind >= 3 && kind <= 6) {
		vec4 v = nz_voronoi(p);
		return kind == 3 ? v.x : (kind == 4 ? v.y : (kind == 5 ? v.z : v.w));
	}
	if (kind == 7) return nz_blue_ign(p.xy);
	return nz_blue_tex(p.xy);
}

float nz_eval(int kind, vec3 p, vec2 pixel, float scale, float octaves, float lacunarity, float gain) {
	if (kind >= 7) {
		// blue noise has no scale in the fractal sense: the grain is the pixel (formula) or the texel (texture)
		return nz_single(kind, kind == 7 ? vec3(pixel, 0.0) : vec3(p.xy * scale, 0.0));
	}
	float sum = 0.0;
	float amp = 1.0;
	float norm = 0.0;
	vec3 q = p * scale;
	int n = int(octaves);
	for (int i = 0; i < 8; i++) {
		if (i >= n) break;
		sum += amp * nz_single(kind, q);
		norm += amp;
		amp *= gain;
		q = q * lacunarity + vec3(31.7, 17.3, 5.1);
	}
	return sum / max(norm, 0.0001);
}

#endif
