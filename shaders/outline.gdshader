// v1.5.3: cartoon outline for characters and structures (an "inverted hull").
// Runs as the next_pass of the unit material: the model is drawn again, pushed out along its
// normals, with only its BACK faces visible - so a thin dark shell shows around the edges.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform float thickness = 0.045;
uniform vec3 outline_color : source_color = vec3(0.06, 0.05, 0.08);

void vertex() {
	// CUSTOM0 = smoothed normal from Mesher (box faces share their corners, so the shell stays closed)
	vec3 n = length(CUSTOM0.xyz) > 0.01 ? normalize(CUSTOM0.xyz) : NORMAL;
	VERTEX += n * thickness;
}

void fragment() {
	// glowing parts (vertex alpha < 1) get a coloured outline instead of a dark one, so they still glow
	float glow = 1.0 - COLOR.a;
	ALBEDO = mix(outline_color, COLOR.rgb * 0.6, clamp(glow * 3.0, 0.0, 1.0));
}
