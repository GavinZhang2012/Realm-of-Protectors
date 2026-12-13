// Trees, bushes, grass tufts, flowers and reeds. Vertex colour (x instance tint) is the albedo.
// The top of each plant sways in the wind; "soft_normal" bends normals upward so foliage is
// lit evenly like painted leaves instead of showing every facet.
shader_type spatial;
render_mode diffuse_lambert_wrap, cull_disabled, specular_schlick_ggx;

uniform float sway = 0.06;
uniform float sway_start = 0.0;
uniform float soft_normal = 0.35;
uniform float rough = 0.85;
uniform float rim_strength = 0.12;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(VERTEX.y - sway_start, 0.0);
	float t = TIME * 1.35 + wp.x * 0.11 + wp.z * 0.08;
	float w = sin(t) * 0.7 + sin(t * 2.63 + wp.x * 0.31) * 0.3;
	VERTEX.x += w * sway * h;
	VERTEX.z += w * sway * h * 0.55;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = rough;
	SPECULAR = 0.2;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(mix(n, up, soft_normal));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = COLOR.rgb * rim * rim_strength;
}
