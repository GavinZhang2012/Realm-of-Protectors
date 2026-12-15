// Trees, bushes, grass tufts, flowers and reeds. Vertex colour (x instance tint) is the albedo.
// The top of each plant sways in the wind; "soft_normal" bends normals upward so foliage is
// lit evenly like painted leaves instead of showing every facet.
// v1.5: ground shading (ao_height), large-scale colour patches across the forest (variation)
// and a little light through the leaves when the sun is behind them (translucency).
shader_type spatial;
render_mode diffuse_lambert_wrap, cull_disabled, specular_schlick_ggx;

uniform float sway = 0.06;
uniform float sway_start = 0.0;
uniform float soft_normal = 0.35;
uniform float rough = 0.85;
uniform float rim_strength = 0.12;
uniform float ao_height = 0.0;     // 0 = off; plants get darker below this local height
uniform float ao_min = 0.55;
uniform float variation = 0.0;     // strength of world-space colour patches
uniform float translucency = 0.0;

varying float local_h;
varying vec3 world_p;

void vertex() {
	local_h = VERTEX.y;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_p = wp;
	float h = max(VERTEX.y - sway_start, 0.0);
	float t = TIME * 1.35 + wp.x * 0.11 + wp.z * 0.08;
	float w = sin(t) * 0.7 + sin(t * 2.63 + wp.x * 0.31) * 0.3;
	VERTEX.x += w * sway * h;
	VERTEX.z += w * sway * h * 0.55;
}

void fragment() {
	vec3 col = COLOR.rgb;
	if (variation > 0.0) {
		float n = sin(world_p.x * 0.061 + 1.7) * sin(world_p.z * 0.053 - 0.4) + 0.5 * sin((world_p.x + world_p.z) * 0.13);
		// warmer/yellower in some patches, deeper blue-green in others
		col *= mix(vec3(0.86, 0.95, 1.04), vec3(1.12, 1.06, 0.86), clamp(n * 0.5 + 0.5, 0.0, 1.0) * variation + (1.0 - variation) * 0.5);
	}
	if (ao_height > 0.0) {
		col *= mix(ao_min, 1.0, smoothstep(0.0, ao_height, local_h));
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.2;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(mix(n, up, soft_normal));
	BACKLIGHT = col * translucency;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = col * rim * rim_strength;
}
