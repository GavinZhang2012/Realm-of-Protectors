// v1.2: flowing magical energy (pillars, vortexes, beams). Two layers of scrolling noise make it
// look alive; a fresnel rim and soft top/bottom edges keep it from looking like a solid tube.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float intensity = 2.2;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 scroll = vec2(0.0, -1.2);
uniform float fade = 1.0;
uniform float edge_soft = 0.25;
uniform float rim_pow = 1.6;

void fragment() {
	float n1 = texture(noise_tex, UV * vec2(2.0, 1.0) + scroll * TIME).r;
	float n2 = texture(noise_tex, UV * vec2(3.0, 1.6) + scroll * TIME * 1.7 + vec2(0.37, 0.11)).r;
	float e = clamp(n1 * n2 * 2.4, 0.0, 1.5);
	float vfade = smoothstep(0.0, edge_soft, UV.y) * smoothstep(1.0, 1.0 - edge_soft, UV.y);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), rim_pow);
	ALBEDO = tint.rgb * intensity * (0.45 + e);
	ALPHA = clamp((e * 0.75 + rim * 0.55) * vfade * fade, 0.0, 1.0) * tint.a;
}
