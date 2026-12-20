// bump_derivative.gdshaderinc - bump mapping from any scalar (a procedural height), no tangent frame and no texture: the screen-space
// derivatives of the value tilt the normal (Mikkelsen, "Bump Mapping Unparametrized Surfaces on the GPU").
//   ez_bump_scalar(h, view_pos, view_normal, strength)   returns the new view-space normal; pass VERTEX, NORMAL.
#ifndef EZ_BUMP_DERIVATIVE_INC
#define EZ_BUMP_DERIVATIVE_INC

vec3 ez_bump_scalar(float h, vec3 view_pos, vec3 view_normal, float strength) {
	vec3 dpdx = dFdx(view_pos);
	vec3 dpdy = dFdy(view_pos);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, view_normal);
	vec3 r2 = cross(view_normal, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * view_normal - strength * grad);
}

#endif
