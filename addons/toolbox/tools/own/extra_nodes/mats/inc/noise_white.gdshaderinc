// noise_white.gdshaderinc - white noise: every cell of the grid gets an independent random value, no correlation between cells.
// nz_white(p)  p in cell units (floor(p) picks the cell); returns 0..1. Use fract/scale in the caller to size the grain.
#ifndef NZ_WHITE_INC
#define NZ_WHITE_INC

#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/common.gdshaderinc"

float nz_white(vec3 p) {
	return ez_hash13(floor(p));
}

#endif
