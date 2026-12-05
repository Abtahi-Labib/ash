// blossom.gdshader
// Sakura canopy cards (tools/blender/sakura_tree.py): blossom atlas with alpha
// scissor (cheap on phones), tinted by the card's vertex colour (darker inside
// the crown, lighter on top), a gentle wind sway that grows with height, a warm
// sunset glow and some light shining through the petals from behind.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_cut : hint_range(0.05, 0.95) = 0.45;
// Warm glow inside the canopy (sunset).
uniform vec3 glow : source_color = vec3(0.95, 0.58, 0.68);
uniform float glow_energy = 0.55;
// Wind: how far the top of the crown moves (metres), how fast, which way.
uniform float sway = 0.07;
uniform float sway_speed = 1.2;
uniform vec3 wind_dir = vec3(1.0, 0.0, 0.35);
// Light through the petals when the sun is behind them (0 = off).
uniform float backlight = 0.6;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y / 7.0, 0.0, 1.4);          // higher = moves more
	float t = TIME * sway_speed + dot(world.xz, vec2(0.37, 0.23));
	float gust = sin(t) * 0.7 + sin(t * 2.31 + 1.7) * 0.3;
	vec3 off = normalize(wind_dir) * gust * sway * h;
	off.y += sin(t * 1.7 + world.x * 0.5) * sway * 0.35 * h;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
}

void fragment() {
	// Cards of a clump share ball-shaped normals (sakura_tree.py). Godot flips
	// the normal of a card's back side; undo that so the whole clump shades
	// like one soft ball whichever side of a card we see.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 tex = texture(atlas, UV);
	ALBEDO = tex.rgb * COLOR.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	EMISSION = glow * glow_energy * COLOR.rgb;
	BACKLIGHT = vec3(backlight) * tex.rgb;
	ROUGHNESS = 1.0;
}
