// The whole ground in one shader. A baked "splat" texture says where lanes, water, stone,
// sand and the outside forest are; everything else (grass patches, pebbles, flagstones,
// ripples, foam, cloud shadows) is procedural so it stays sharp at any zoom.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform sampler2D splat : filter_linear, repeat_disable;    // R lane  G water  B stone  A outside
uniform sampler2D splat2 : filter_linear, repeat_disable;   // R shade(ao)  G sand  B blue plaza  A red plaza
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float world_size = 220.0;
uniform float clouds = 1.0;

uniform vec3 grass_dark : source_color = vec3(0.16, 0.31, 0.11);
uniform vec3 grass_light : source_color = vec3(0.32, 0.50, 0.17);
uniform vec3 grass_dry : source_color = vec3(0.50, 0.52, 0.24);
uniform vec3 forest_a : source_color = vec3(0.07, 0.15, 0.06);
uniform vec3 forest_b : source_color = vec3(0.16, 0.21, 0.08);
uniform vec3 dirt_a : source_color = vec3(0.44, 0.33, 0.21);
uniform vec3 dirt_b : source_color = vec3(0.50, 0.40, 0.26);
uniform vec3 pebble : source_color = vec3(0.52, 0.48, 0.42);
uniform vec3 stone_a : source_color = vec3(0.34, 0.34, 0.37);
uniform vec3 stone_b : source_color = vec3(0.48, 0.46, 0.43);
uniform vec3 sand : source_color = vec3(0.62, 0.55, 0.38);
uniform vec3 wet_sand : source_color = vec3(0.40, 0.37, 0.28);
uniform vec3 water_shallow : source_color = vec3(0.22, 0.60, 0.62);
uniform vec3 water_deep : source_color = vec3(0.05, 0.22, 0.36);
uniform vec3 blue_tint : source_color = vec3(0.55, 0.68, 0.95);
uniform vec3 red_tint : source_color = vec3(0.95, 0.62, 0.55);

varying vec3 wpos;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// x = distance to nearest cell point, y = distance to 2nd nearest, z = random id of the cell
vec3 voronoi(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float md = 8.0;
	float md2 = 8.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash2(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md2 = md;
				md = d;
				id = hash2(n + g + 17.0).x;
			} else if (d < md2) {
				md2 = d;
			}
		}
	}
	return vec3(sqrt(md), sqrt(md2), id);
}

float nz(vec2 p) {
	return texture(noise, p).r;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz / world_size + 0.5;
	vec4 s = texture(splat, uv);
	vec4 s2 = texture(splat2, uv);
	vec2 p = wpos.xz;
	float n1 = nz(p * 0.011);
	float n2 = nz(p * 0.05 + 0.3);
	float n3 = nz(p * 0.31 + 0.7);
	float n4 = nz(p * 1.1);

	// ---- grass: big light/dark patches, dry spots, fine blade noise
	vec3 col = mix(grass_dark, grass_light, smoothstep(0.32, 0.72, n1));
	col = mix(col, grass_dry, smoothstep(0.62, 0.82, n2) * 0.45);
	col *= 0.82 + 0.3 * n3 + 0.1 * n4;

	// ---- dark forest floor outside the play area
	vec3 forest = mix(forest_a, forest_b, n2) * (0.75 + 0.4 * n3);
	col = mix(col, forest, smoothstep(0.2, 0.8, s.a + (n2 - 0.5) * 0.3));

	// ---- sandy river banks (wetter close to the water)
	float sandm = smoothstep(0.25, 0.6, s2.g + (n3 - 0.5) * 0.25);
	vec3 sandc = mix(sand * (0.85 + 0.25 * n4), wet_sand, smoothstep(0.15, 0.6, s.g));
	col = mix(col, sandc, sandm);

	// ---- dirt lanes with scattered pebbles and stones
	float lane = smoothstep(0.38, 0.62, s.r + (n2 - 0.5) * 0.35 + (n4 - 0.5) * 0.08);
	if (lane > 0.001) {
		vec3 dirt = mix(dirt_a, dirt_b, smoothstep(0.3, 0.7, n2)) * (0.85 + 0.25 * n3);
		vec3 vo = voronoi(p * 0.9);
		float stone_here = step(0.86, vo.z) * smoothstep(0.32, 0.18, vo.x);
		dirt = mix(dirt, pebble * (0.8 + 0.3 * vo.z), stone_here * 0.6);
		float peb = smoothstep(0.7, 0.74, nz(p * 2.3));
		dirt = mix(dirt, pebble, peb * 0.35);
		// darker worn edge
		dirt *= 0.82 + 0.18 * smoothstep(0.4, 0.9, s.r);
		col = mix(col, dirt, lane);
	}

	// ---- flagstone plazas (bases, fountains, tower footprints)
	float stone = smoothstep(0.4, 0.6, s.b + (n3 - 0.5) * 0.2);
	if (stone > 0.001) {
		vec3 vo = voronoi(p * 0.55);
		float grout = 1.0 - smoothstep(0.03, 0.1, vo.y - vo.x);
		vec3 st = mix(stone_a, stone_b, vo.z * 0.7 + n3 * 0.3) * (0.9 + 0.15 * n4);
		vec3 tint = vec3(1.0);
		tint = mix(tint, blue_tint, s2.b * 0.35);
		tint = mix(tint, red_tint, s2.a * 0.35);
		st *= tint;
		st = mix(st, st * 0.45, grout);
		// moss creeping into the cracks near the edge
		st = mix(st, grass_dark, grout * smoothstep(0.75, 0.45, s.b) * 0.8);
		col = mix(col, st, stone);
	}

	// ---- river
	float water = smoothstep(0.32, 0.62, s.g + (n3 - 0.5) * 0.12);
	float rough = 0.95;
	float spec = 0.25;
	if (water > 0.001) {
		vec2 flow = vec2(TIME * 0.035, TIME * 0.028);
		float w1 = nz(p * 0.06 + flow);
		float w2 = nz(p * 0.11 - flow * 1.4 + 0.5);
		float depth = smoothstep(0.45, 1.0, s.g);
		// v1.5: clear teal shallows by the banks, deep blue-green in the middle
		vec3 wc = mix(vec3(0.3, 0.68, 0.62), vec3(0.04, 0.24, 0.34), depth);
		wc *= 0.9 + 0.2 * (w1 + w2 - 1.0);
		// v1.5: soft caustics - two small, noise-warped layers (no visible cell grid any more)
		vec2 warp = vec2(nz(p * 0.08 + flow), nz(p * 0.08 - flow + 0.37)) * 3.0;
		vec3 vc = voronoi(p * 0.7 + warp + vec2(TIME * 0.15, TIME * 0.09));
		vec3 vc2 = voronoi(p * 1.1 - warp * 0.7 + vec2(-TIME * 0.11, TIME * 0.13));
		float caustic = (1.0 - smoothstep(0.0, 0.12, vc.y - vc.x)) * (1.0 - smoothstep(0.0, 0.16, vc2.y - vc2.x));
		caustic += 0.35 * (1.0 - smoothstep(0.0, 0.08, vc.y - vc.x));
		wc += vec3(0.35, 0.55, 0.5) * caustic * (1.0 - depth * 0.75) * 0.22;
		// flow streaks running down the river (it flows along x = z)
		vec2 along = vec2(0.7071, 0.7071);
		float sx = dot(p, along);
		float sy = dot(p, vec2(-0.7071, 0.7071));
		float streak = nz(vec2(sx * 0.02 - TIME * 0.04, sy * 0.12));
		wc += vec3(0.06, 0.1, 0.1) * smoothstep(0.55, 0.85, streak) * (0.3 + depth * 0.7);
		// sun glints
		float gl = nz(p * 0.9 + flow * 6.0) * nz(p * 1.3 - flow * 5.0);
		wc += vec3(1.0, 0.98, 0.9) * smoothstep(0.5, 0.56, gl) * 0.35;
		// foam along the shore
		float edge = abs(s.g - 0.42 + (w1 - 0.5) * 0.18);
		float foam = (1.0 - smoothstep(0.0, 0.07, edge)) * smoothstep(0.3, 0.7, nz(p * 0.25 + flow * 3.0));
		wc = mix(wc, vec3(0.86, 0.94, 0.95), foam * 0.75);
		col = mix(col, wc, water);
		rough = mix(rough, 0.22, water);
		spec = mix(spec, 0.55, water);
		// ripples in the normal
		float e = 0.6;
		float hx = nz((p + vec2(e, 0.0)) * 0.12 + flow) - nz((p - vec2(e, 0.0)) * 0.12 + flow);
		float hz = nz((p + vec2(0.0, e)) * 0.12 - flow) - nz((p - vec2(0.0, e)) * 0.12 - flow);
		vec3 nm = normalize(vec3(-hx * 0.7, -hz * 0.7, 1.0));
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), nm * 0.5 + 0.5, water);
	}

	// ---- soft shading near walls, structures and the forest edge
	col *= 1.0 - s2.r * 0.6;

	// ---- slow cloud shadows
	float cl = nz(p * 0.0045 + vec2(TIME * 0.0035, TIME * 0.002));
	col *= mix(1.0, 0.8, smoothstep(0.52, 0.68, cl) * clouds);

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
