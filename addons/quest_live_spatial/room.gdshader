shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float cut_height = 10000.0;
uniform int side = 0;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	// The scan contains positions and indices only. Shade the actual triangles
	// with a fixed light so an unlit editor scene is just as readable.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) n = -n;
	vec3 axis = mat3(INV_VIEW_MATRIX) * n;
	if (local_point.y > cut_height || (side == 0 && !FRONT_FACING) || (side == 1 && FRONT_FACING)) discard;
	float sun = max(dot(axis, normalize(vec3(-0.48, 0.84, 0.29))), 0.0);
	float rim = pow(1.0 - max(0.0, dot(n, VIEW)), 3.0);
	vec3 wall = vec3(0.26, 0.42, 0.53);
	vec3 floor_color = vec3(0.36, 0.61, 0.58);
	vec3 paint = mix(wall, floor_color, smoothstep(0.55, 0.93, axis.y));
	ALBEDO = paint * (0.21 + 0.65 * sun + 0.14 * axis.y) + vec3(0.065 * rim);
}
