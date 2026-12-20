// noise_voronoi.gdshaderinc - cellular (Worley) noise in 3D: one random feature point per cell, values from the distance to the nearest ones.
//   nz_voronoi(p).x  F1: distance to the nearest point (cells like bubbles, dark in the centre)
//   nz_voronoi(p).y  F2: distance to the second nearest
//   nz_voronoi(p).z  F2 - F1: bright at cell borders and cracks (dry mud, cracked stone, scales)
//   nz_voronoi(p).w  a random value per cell (flat colour per cell, for tinting tiles or stones)
// Distances are scaled to about 0..1. 27 cells are visited, so it is the dearest noise here.
// (inc/common has a cheaper seamless 2D voronoi for matcap blending; this one is for the noise layers.)
#ifndef NZ_VORONOI_INC
#define NZ_VORONOI_INC

#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/common.gdshaderinc"

vec3 _nz_point(vec3 cell) {
	return vec3(ez_hash13(cell), ez_hash13(cell + 17.31), ez_hash13(cell + 91.7));
}

vec4 nz_voronoi(vec3 p) {
	vec3 ip = floor(p);
	vec3 fp = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	float id = 0.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 o = vec3(float(x), float(y), float(z));
				vec3 d = o + _nz_point(ip + o) - fp;
				float dd = dot(d, d);
				if (dd < f1) {
					f2 = f1;
					f1 = dd;
					id = ez_hash13(ip + o + 5.5);
				} else if (dd < f2) {
					f2 = dd;
				}
			}
		}
	}
	f1 = sqrt(f1);
	f2 = sqrt(f2);
	return vec4(clamp(f1, 0.0, 1.0), clamp(f2 * 0.7, 0.0, 1.0), clamp((f2 - f1) * 1.4, 0.0, 1.0), id);
}

#endif
