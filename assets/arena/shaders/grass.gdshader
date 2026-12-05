// grass.gdshader
// Grass tufts on the rolling ground around the courtyard (one MultiMesh,
// arena_sakura.gd). Alpha-scissor blades, tinted per tuft, lit as if facing up
// (no dark backsides), tips sway in the wind; fade out up close is not needed
// because the grass starts outside the courtyard.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D blades : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_cut : hint_range(0.05, 0.95) = 0.5;
uniform float sway = 0.12;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);

void vertex() {
	float top = 1.0 - UV.y;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.6 + world.x * 0.3 + world.z * 0.2;
	vec3 off = vec3(sin(t), 0.0, cos(t * 0.8)) * sway * top * top;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
}

void fragment() {
	vec4 tex = texture(blades, UV);
	ALBEDO = tex.rgb * COLOR.rgb * tint;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}
