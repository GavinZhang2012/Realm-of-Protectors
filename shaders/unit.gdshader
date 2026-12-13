// Characters, structures and props built by Mesher.
// Albedo = vertex colour (already linear). Vertex alpha < 1 means "glows" (emission).
// A soft rim light makes units pop out from the ground.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform float rim_strength = 0.35;
uniform float rim_power = 2.6;
uniform vec3 rim_color : source_color = vec3(0.85, 0.92, 1.0);
uniform float rough = 0.6;
uniform float spec = 0.35;
uniform float glow = 1.0;

void fragment() {
	vec3 c = COLOR.rgb;
	float e = (1.0 - COLOR.a) * 8.0;
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, rim_power);
	EMISSION = c * e * glow + rim_color * rim * rim_strength;
}
