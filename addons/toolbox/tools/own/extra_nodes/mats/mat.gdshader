// mat.gdshader - the Mat uber-shader. This file only orchestrates; every feature lives in inc/:
//
//   common     hashes, noise, voronoi
//   mapping    UV transform, atlas, anti-tiling (stochastic), triplanar
//   normal     bump-from-height, detail normal
//   parallax   parallax occlusion mapping (adaptive layers, bisection, ref plane, self-shadow, DEPTH)
//   vat        vertex animation texture (baked waves, wind, morphs)
//   occlusion  ambient occlusion: baked / cavity (height) / curvature (normal) / vertex, multi-bounce
//   matcap     matcap + seamless + cel ramp
//   npr        view-space specular, opal iridescence
//   noise      layered procedural noise (white, value, perlin, voronoi, blue) into colour, emission, bump or cutout;
//              one file per algorithm: noise_white, noise_value, noise_perlin, noise_voronoi, noise_blue
//   bump_derivative   bump from any scalar without tangents
//   light_phong       Phong and Blinn-Phong highlights from the real lights
//
// Standalone shaders that reuse the same modules are in shaders/.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/common.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/mapping.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/normal.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/parallax.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/occlusion.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/matcap.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/npr.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/vat.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/noise.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/bump_derivative.gdshaderinc"
#include "res://addons/toolbox/tools/own/extra_nodes/mats/inc/light_phong.gdshaderinc"

// ─── Base ────────────────────────────────────────────────────────────────────
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 16.0) = 0.0;
uniform bool normal_enabled = false;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_strength : hint_range(0.0, 4.0) = 1.0;

varying vec3 v_world_normal;
varying vec3 v_world_pos;
varying vec3 v_obj_pos;
varying vec3 v_obj_normal;
varying float v_pom_shadow;        // written in fragment(), read by light(): POM self-shadow must dim DIRECT light only

void vertex() {
	// baked animation first, so everything below (normals, world position, POM) sees the moved vertex
	vat_apply(VERTEX, NORMAL, VERTEX_ID, MODEL_MATRIX[3].xyz, TIME);
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_obj_pos = VERTEX;
	v_obj_normal = NORMAL;
}

void fragment() {
	bool tri = mapping_mode == 1 || mapping_mode == 2;
	bool planar = mapping_mode == 3;
	vec3 pl_u = vec3(1, 0, 0);
	vec3 pl_v = vec3(0, 0, 1);
	vec3 pl_n = vec3(0, 1, 0);
	vec2 uv;
	if (planar) {
		ez_planar_frame(v_world_normal, pl_u, pl_v, pl_n);
		uv = ez_map_uv(ez_planar_uv(v_world_pos, v_world_normal));
	} else {
		uv = ez_map_uv(UV);
	}

	// Triplanar projection (no UVs). Parallax needs a tangent frame, so it is skipped in this mode.
	vec3 tri_n = normalize(mapping_mode == 2 ? v_obj_normal : v_world_normal);
	vec3 tri_p = (mapping_mode == 2 ? v_obj_pos : v_world_pos) * tri_scale;
	vec3 tri_w = ez_tri_weights(tri_n);

	v_pom_shadow = 1.0;
	if (pom_mode > 0 && !tri) {
		vec3 view_w = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		vec3 v_ts = planar ? normalize(vec3(dot(view_w, pl_u), dot(view_w, pl_v), dot(view_w, pl_n))) : pom_view_tangent(VIEW, TANGENT, BINORMAL, NORMAL);
		PomResult pom = pom_apply(uv, v_ts, length(VERTEX), pom_mode == 2 ? max(pom_refine, 4) : pom_refine);
		uv = pom.uv;
		if (pom_shadow_strength > 0.0) {
			vec3 l_view = normalize((VIEW_MATRIX * vec4(normalize(pom_light_dir), 0.0)).xyz);
			vec3 l_world = normalize(pom_light_dir);
			v_pom_shadow = pom_self_shadow(pom, planar ? vec3(dot(l_world, pl_u), dot(l_world, pl_v), dot(l_world, pl_n)) : vec3(dot(l_view, TANGENT), dot(l_view, BINORMAL), dot(l_view, NORMAL)));
		}
		if (pom_clip_edges && !atlas_enabled && pom_outside(uv, uv_tiling)) {
			discard;
		}
	}

	// View-space normal (needed for matcap UV and NPR specular)
	vec3 view_n = mat3(VIEW_MATRIX) * v_world_normal;

	// Base albedo
	vec4 base = albedo_color * (tri ? ez_tri_sample(albedo_texture, tri_p, tri_w) : ez_tex(albedo_texture, uv));
	if (detail_albedo_strength > 0.0) {
		vec3 det = texture(detail_albedo, uv * detail_tiling).rgb;
		base.rgb = mix(base.rgb, base.rgb * det * 2.0, detail_albedo_strength);     // overlay-ish: 0.5 grey = no change
	}

	// Normal
	if (normal_enabled) {
		if (tri) {
			vec3 nm = ez_tri_normal(normal_texture, tri_p, tri_n, tri_w, normal_strength);
			NORMAL = mapping_mode == 2 ? normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(nm, 0.0))).xyz) : normalize((VIEW_MATRIX * vec4(nm, 0.0)).xyz);
		} else {
			vec3 nm = ez_tex(normal_texture, uv).rgb;
			if (detail_normal_strength > 0.0) {
				nm = ez_blend_normal(nm, texture(detail_normal, uv * detail_tiling).rgb, detail_normal_strength);
			}
			if (planar) {
				NORMAL = ez_planar_normal(nm, normal_strength, pl_u, pl_v, pl_n, VIEW_MATRIX);
			} else {
				NORMAL_MAP = nm;
				NORMAL_MAP_DEPTH = normal_strength;
			}
		}
	} else if (bump_strength > 0.0 && !tri) {
		vec3 nm = ez_bump_normal(pom_texture, uv, bump_strength, bump_texel);
		if (detail_normal_strength > 0.0) {
			nm = ez_blend_normal(nm, texture(detail_normal, uv * detail_tiling).rgb, detail_normal_strength);
		}
		if (planar) {
			NORMAL = ez_planar_normal(nm, 1.0, pl_u, pl_v, pl_n, VIEW_MATRIX);
		} else {
			NORMAL_MAP = nm;
			NORMAL_MAP_DEPTH = 1.0;
		}
	}

	// Noise layers: colour, emission, bump (relief height in metres) and cutout, each layer from its own noise
	vec3 nz_emission = vec3(0.0);
	bool nz_cut = false;
	if (noise_count > 0) {
		float bump_h = 0.0;
		bool bump_on = false;
		for (int i = 0; i < NZ_MAX; i++) {
			if (i >= noise_count) {
				break;
			}
			vec4 a = noise_a[i];
			vec4 b = noise_b[i];
			vec4 c = noise_c[i];
			int space = int(c.z);
			vec3 np = space == 0 ? vec3(uv, 0.0) : (space == 1 ? v_world_pos : v_obj_pos);
			np += vec3(c.w * 13.7, c.w * 7.1, c.w * 3.3 + b.w * TIME);
			float m = nz_eval(int(a.x), np, FRAGCOORD.xy, a.y, a.z, b.x, a.w);
			m = clamp((m - 0.5) * b.y + 0.5 + b.z, 0.0, 1.0);
			if (noise_d[i].x > 0.5) {
				m = 1.0 - m;
			}
			int tgt = int(c.x);
			if (tgt == 0) {
				base.rgb = mix(base.rgb, base.rgb * mix(noise_col_a[i].rgb, noise_col_b[i].rgb, m), c.y);
			} else if (tgt == 1) {
				nz_emission += noise_col_b[i].rgb * m * c.y;
			} else if (tgt == 2) {
				bump_h += m * c.y * 0.02;     // strength 1 = 2 cm of relief
				bump_on = true;
			} else if (m < c.y) {
				nz_cut = true;
			}
		}
		if (bump_on) {
			NORMAL = ez_bump_scalar(bump_h, VERTEX, NORMAL, 1.0);
		}
	}

	// Ambient occlusion: baked texture x cavity (height) x curvature (normal) x vertex colour
	float ao_val = 1.0;
	if (ao_enabled) {
		float baked = tri ? ez_tri_sample(ao_texture, tri_p, tri_w).r : ez_tex(ao_texture, uv).r;
		ao_val = mix(1.0, baked, ao_strength);
	}
	if (!tri) {
		if (ao_cavity_strength > 0.0) {
			ao_val *= ao_from_height(pom_texture, uv, ao_cavity_radius, ao_cavity_strength, 0.01, 1.0);
		}
		if (ao_curvature_strength > 0.0 && normal_enabled) {
			ao_val *= ao_from_normal(normal_texture, uv, ao_cavity_radius, ao_curvature_strength);
		}
	}
	if (ao_vertex_strength > 0.0) {
		ao_val *= mix(1.0, ao_vertex(COLOR.r, 1.0), ao_vertex_strength);
	}
	if (ao_mode != 1) {
		base.rgb *= ao_val;                                  // legacy: occlusion painted into albedo (visible without any light)
	}
	if (ao_mode != 0) {
		AO = ao_multibounce_on ? ao_multibounce(ao_val, base.rgb).g : ao_val;
		AO_LIGHT_AFFECT = ao_light_affect;
	}

	// Matcap
	if (matcap_enabled && matcap_count > 0) {
		base.rgb = ez_apply_matcap(base.rgb, view_n, v_world_normal);
	}

	// NPR specular in view space - works without scene lights
	if (specular_mode > 0) {
		base.rgb = ez_npr_specular(base.rgb, view_n);
	}

	// Opal iridescence
	if (opal_enabled) {
		base.rgb = ez_opal(base.rgb, NORMAL, VIEW);
	}

	// Emission additive to ALBEDO - visible without bloom (also in the Compatibility renderer)
	vec3 em = emission.rgb * emission_strength + nz_emission;
	if (nz_cut) {
		discard;
	}
	ALBEDO = base.rgb + em;
	EMISSION = em;  // also set EMISSION for bloom when WorldEnvironment has glow
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	ALPHA = base.a;
}

void light() {
	float NdotL = max(dot(NORMAL, LIGHT), 0.0);
	vec3 lc = LIGHT_COLOR * ATTENUATION * v_pom_shadow;
	DIFFUSE_LIGHT += ALBEDO * lc * NdotL;
	if (ls_model > 0 && NdotL > 0.0) {
		SPECULAR_LIGHT += ls_color.rgb * lc * ls_strength * lit_specular(ls_model, NORMAL, LIGHT, VIEW, ls_shininess);
	}
}
