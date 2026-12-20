// Vertex animation texture (VAT): a baked animation read back in vertex().
//
// Layout: one texel per vertex along X (the vertex index), one row per frame along Y.
// vat_pos_tex holds the OFFSET from the rest pose in local units, so a texture that is all zeros leaves the mesh as it is
// and no bounds have to be stored. vat_nor_tex (optional) holds the animated normal, packed as n * 0.5 + 0.5.
// Bake the textures with vat_baker.gd (VatBaker), never by hand: the vertex order must be the order of the Godot mesh.

uniform bool vat_enabled = false;
uniform sampler2D vat_pos_tex : filter_nearest, repeat_disable;
uniform sampler2D vat_nor_tex : filter_nearest, repeat_disable;
uniform bool vat_has_normals = false;
uniform int vat_frames = 1;
uniform float vat_fps = 24.0;
uniform float vat_speed = 1.0;
uniform bool vat_loop = true;
uniform float vat_time_offset = 0.0;
// Instances of one MultiMesh would sway in step. This shifts the start by a hash of the world XZ position, in seconds.
uniform float vat_phase_spread = 0.0;
// Set from code to scrub by hand (Mat.vat_seek); negative = play with time.
uniform float vat_frame_override = -1.0;

float vat_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// The two frames to blend and the weight between them.
void vat_frames_at(float t, out int f0, out int f1, out float w) {
	float f = vat_frame_override >= 0.0 ? vat_frame_override : t * vat_fps * vat_speed;
	int n = max(vat_frames, 1);
	if (vat_loop) {
		f = mod(f, float(n));
	} else {
		f = clamp(f, 0.0, float(n - 1));
	}
	f0 = int(floor(f));
	w = f - float(f0);
	f1 = vat_loop ? (f0 + 1) % n : min(f0 + 1, n - 1);
}

void vat_apply(inout vec3 vertex, inout vec3 normal, int vid, vec3 world_origin, float t) {
	if (!vat_enabled) {
		return;
	}
	int f0; int f1; float w;
	vat_frames_at(t + vat_time_offset + vat_phase_spread * vat_hash(world_origin.xz), f0, f1, w);
	vec3 a = texelFetch(vat_pos_tex, ivec2(vid, f0), 0).xyz;
	vec3 b = texelFetch(vat_pos_tex, ivec2(vid, f1), 0).xyz;
	vertex += mix(a, b, w);
	if (vat_has_normals) {
		vec3 na = texelFetch(vat_nor_tex, ivec2(vid, f0), 0).xyz * 2.0 - 1.0;
		vec3 nb = texelFetch(vat_nor_tex, ivec2(vid, f1), 0).xyz * 2.0 - 1.0;
		normal = normalize(mix(na, nb, w));
	}
}
