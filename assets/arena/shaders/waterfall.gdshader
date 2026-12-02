// waterfall.gdshader
// Distant waterfall: two layers of streak texture scrolling downward,
// fading at the edges. Unshaded and cheap.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform sampler2D streaks : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.95, 0.9, 0.92);
uniform float speed = 0.9;

void fragment() {
	float a1 = texture(streaks, vec2(UV.x, UV.y * 0.7 - TIME * speed)).a;
	float a2 = texture(streaks, vec2(UV.x * 1.3 + 0.3, UV.y * 1.1 - TIME * speed * 1.4)).a;
	float edge = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x);
	ALBEDO = tint;
	ALPHA = clamp((a1 * 0.6 + a2 * 0.5) * edge, 0.0, 0.9);
}
