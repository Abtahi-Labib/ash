// banner.gdshader
// Tall red clan banner that sways in the wind (vertex shader, no cloth sim).
// UV.y = 0 at the top (fixed to the crossbar), 1 at the free bottom edge.
// The white clan crest (mon) is drawn from crest.png in the upper half.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec3 cloth_color : source_color = vec3(0.58, 0.06, 0.05);
uniform vec3 crest_color : source_color = vec3(0.95, 0.93, 0.88);
uniform sampler2D crest_texture : source_color, filter_linear_mipmap;
uniform float sway_strength = 0.22;
uniform float sway_speed = 1.6;
// Different per banner so they don't move in sync (set by the arena script).
uniform float phase = 0.0;

void vertex() {
	float hang = UV.y;                 // 0 at the top, 1 at the bottom
	float t = TIME * sway_speed + phase;
	float wave = sin(t + hang * 3.2 + UV.x * 1.5) * 0.7 + sin(t * 1.7 + hang * 5.0) * 0.3;
	// The cloth hangs in the X/Y plane (Y up). Bend it out of the plane (Z)
	// and swing it a little sideways (X); the top edge stays fixed.
	VERTEX.z += wave * sway_strength * hang * hang;
	VERTEX.x += sin(t * 0.8 + hang * 2.0) * sway_strength * 0.25 * hang;
	NORMAL = normalize(NORMAL + vec3(0.0, 0.0, wave * 0.3 * hang));
}

void fragment() {
	vec3 col = cloth_color;
	// Darker trim along the edges and the bottom.
	float edge = min(min(UV.x, 1.0 - UV.x), 1.0 - UV.y);
	col *= mix(0.55, 1.0, smoothstep(0.0, 0.06, edge));
	// Crest: a square area in the upper part of the banner.
	// The cloth is 1.2 m wide and 4.4 m tall, so scale V to keep the crest round.
	vec2 cuv = vec2((UV.x - 0.5) * 1.15 + 0.5, (UV.y - 0.1) * (4.4 / 1.2) * 1.15);
	if (cuv.y >= 0.0 && cuv.y <= 1.0 && cuv.x >= 0.0 && cuv.x <= 1.0) {
		float a = texture(crest_texture, cuv).a;
		col = mix(col, crest_color, a);
	}
	ALBEDO = col;
	ROUGHNESS = 0.9;
	// Cloth glows a little when the low sun shines through it.
	BACKLIGHT = col * 0.5;
}
