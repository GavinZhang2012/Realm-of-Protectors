// Soft dark vignette around the screen edges (drawn between the 3D world and the HUD).
shader_type canvas_item;

uniform float strength = 0.5;
uniform vec3 tint : source_color = vec3(0.02, 0.03, 0.06);

void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.0, 1.15));
	float v = smoothstep(0.38, 0.9, d);
	COLOR = vec4(tint, v * strength);
}
