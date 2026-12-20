// light_phong.gdshaderinc - classic specular highlights from the scene's real lights, for the custom light() of mat.gdshader.
//   Phong        reflect the light about the normal, compare with the view direction: pow(R.V, shininess)
//   Blinn-Phong  compare the normal with the half vector between light and view: pow(N.H, shininess); cheaper, and better at grazing
//                angles. For the same look use about 2-4x the Phong shininess.
// Both return the highlight 0..1 before colour and strength; n, l, v are normalised view-space vectors (NORMAL, LIGHT, VIEW).
#ifndef LIGHT_PHONG_INC
#define LIGHT_PHONG_INC

group_uniforms light_model;
uniform int ls_model : hint_range(0, 2) = 0;                     // 0 off, 1 Blinn-Phong, 2 Phong
uniform float ls_shininess : hint_range(1.0, 512.0) = 32.0;
uniform float ls_strength : hint_range(0.0, 4.0) = 0.5;
uniform vec4 ls_color : source_color = vec4(1.0);
group_uniforms;

float lit_phong(vec3 n, vec3 l, vec3 v, float shininess) {
	vec3 r = reflect(-l, n);
	return pow(max(dot(r, v), 0.0), shininess);
}

float lit_blinn_phong(vec3 n, vec3 l, vec3 v, float shininess) {
	vec3 h = normalize(l + v);
	return pow(max(dot(n, h), 0.0), shininess);
}

float lit_specular(int model, vec3 n, vec3 l, vec3 v, float shininess) {
	if (model == 1) return lit_blinn_phong(n, l, v, shininess);
	if (model == 2) return lit_phong(n, l, v, shininess);
	return 0.0;
}

#endif
