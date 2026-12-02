// post_grain_vignette.gdshader
// Cheap full-screen finish (High quality only): warm vignette + subtle film grain.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float vignette = 0.45;
uniform float grain = 0.045;
uniform vec3 vignette_color : source_color = vec3(0.12, 0.03, 0.05);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec2 d = SCREEN_UV - 0.5;
	float v = smoothstep(0.35, 0.95, length(d * vec2(1.0, 0.85)) * 1.25);
	c = mix(c, vignette_color, v * vignette);
	float n = hash(SCREEN_UV * 1000.0 + fract(TIME * 7.3)) - 0.5;
	c += n * grain;
	COLOR = vec4(c, 1.0);
}
