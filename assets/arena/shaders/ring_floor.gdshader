// ring_floor.gdshader
// The ground of the sakura courtyard, drawn procedurally (no textures):
//  - the 14 m dueling ring: concentric stone bands cut into blocks, a central
//    medallion, polished slightly darker stone
//  - the courtyard around it: irregular flagstones fading to dark earth
//  - pink fallen-petal patches everywhere (denser near the big tree)
// Works on the GL Compatibility renderer (plain math, no extra textures).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float ring_radius = 7.1;
uniform float band_width = 0.85;
uniform vec3 ring_stone : source_color = vec3(0.36, 0.33, 0.31);
uniform vec3 ring_groove : source_color = vec3(0.12, 0.1, 0.1);
uniform vec3 court_stone : source_color = vec3(0.3, 0.27, 0.25);
uniform vec3 earth : source_color = vec3(0.13, 0.1, 0.09);
uniform vec3 petal_pink : source_color = vec3(0.92, 0.6, 0.68);
uniform float petal_amount : hint_range(0.0, 1.0) = 0.55;
// World position (x, z) where fallen petals pile up most (under the big tree).
uniform vec2 petal_focus = vec2(-11.0, -6.0);

varying vec3 world_pos;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * a;
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

// Distance to the nearest cell edge in a jittered grid (flagstones).
vec2 cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash(i + g), hash(i + g + 17.0)) * 0.8 + 0.1;
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; id = hash(i + g + 3.0); }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec2(d2 - d1, id);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float r = length(p);
	vec3 col;
	float rough = 0.9;

	if (r < ring_radius) {
		// --- Dueling ring: concentric bands of stone blocks.
		float band = floor(r / band_width);
		float in_band = fract(r / band_width);
		float blocks = max(6.0, floor(band * 6.0 + 6.0));
		float ang = atan(p.y, p.x) / 6.28318 + 0.5;
		float in_block = fract(ang * blocks + band * 0.37);
		float block_id = hash(vec2(band, floor(ang * blocks + band * 0.37)));
		float groove = smoothstep(0.035, 0.0, min(in_band, 1.0 - in_band)) * 0.9;
		groove = max(groove, smoothstep(0.04, 0.0, min(in_block, 1.0 - in_block) * band_width * 6.28 * r / blocks / band_width) * 0.8);
		col = ring_stone * (0.82 + block_id * 0.3) * (0.85 + fbm(p * 3.0) * 0.3);
		// Central medallion: a darker disc with a thin ring.
		if (r < 1.3) {
			col *= 0.8;
			groove = max(groove, smoothstep(0.03, 0.0, abs(r - 1.25)));
			groove = max(groove, smoothstep(0.025, 0.0, abs(r - 0.55)));
		}
		col = mix(col, ring_groove, groove);
		rough = 0.7;
	} else {
		// --- Courtyard flagstones, fading into earth far away.
		vec2 c = cells(p * 0.62);
		float edge = smoothstep(0.0, 0.08, c.x);
		vec3 stone = court_stone * (0.75 + c.y * 0.45) * (0.8 + fbm(p * 2.0) * 0.4);
		col = mix(earth * 0.8, stone, edge);
		float far_k = smoothstep(18.0, 34.0, r + fbm(p * 0.15) * 8.0);
		col = mix(col, earth * (0.8 + fbm(p * 0.5) * 0.4), far_k);
	}

	// --- Fallen petals: patchy pink, more under the big tree and at the ring edge.
	float focus = exp(-length(p - petal_focus) / 9.0);
	float edge_pile = exp(-abs(r - ring_radius - 0.6) * 1.2) * 0.6;
	float patches = smoothstep(0.45, 0.75, fbm(p * 0.9) + focus * 0.5 + edge_pile * 0.4);
	float fine = smoothstep(0.55, 0.8, vnoise(p * 7.0) * 0.6 + vnoise(p * 15.0) * 0.4 + focus * 0.2);
	float petals = clamp(patches * 0.8 + fine * 0.45, 0.0, 1.0) * petal_amount;
	col = mix(col, petal_pink * (0.75 + vnoise(p * 11.0) * 0.35), petals);

	ALBEDO = col;
	ROUGHNESS = mix(rough, 0.95, petals);
	SPECULAR = 0.35;
}
