// noise_blue.gdshaderinc - blue noise: random but evenly spread, no clumps and no large patterns (only fine grain). The right noise for
// dithering, dissolve and alpha cutouts: the threshold dots fill in evenly instead of in blotches.
//   nz_blue_ign(pixel)       interleaved gradient noise (Jimenez): a formula, no texture, close to blue, screen space (FRAGCOORD.xy)
//   nz_blue_tex(uv)          a blue noise texture (the baked one in noise/blue_64.png or yours), nearest filtered, tiles
// Both return 0..1 with an even histogram.
#ifndef NZ_BLUE_INC
#define NZ_BLUE_INC

uniform sampler2D noise_blue_tex : filter_nearest, repeat_enable, hint_default_white;

float nz_blue_ign(vec2 pixel) {
	return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}

float nz_blue_tex(vec2 uv) {
	return texture(noise_blue_tex, uv).r;
}

#endif
