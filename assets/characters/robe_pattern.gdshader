// robe_pattern.gdshader
// Placeholder kimono fabric: base colour with a gold seigaiha (overlapping
// wave arcs) pattern, drawn in object space so it works on simple shapes.
shader_type spatial;
render_mode diffuse_burley;

uniform vec3 base_color : source_color = vec3(0.62, 0.08, 0.07);
uniform vec3 pattern_color : source_color = vec3(0.9, 0.65, 0.3);
uniform float scale = 9.0;
uniform float flash = 0.0;   // white hit flash (0..1), set by the body script

varying vec3 obj_pos;

void vertex() {
	obj_pos = VERTEX;
}

void fragment() {
	// Wrap around the body: angle around Y and height.
	vec2 p = vec2(atan(obj_pos.x, obj_pos.z) * 0.32, obj_pos.y) * scale;
	vec2 cell = floor(p);
	vec2 f = fract(p) - vec2(0.5, 0.0);
	if (mod(cell.y, 2.0) > 0.5) {
		f.x = fract(p.x + 0.5) - 0.5;
	}
	float r = length(f);
	float rings = abs(fract(r * 3.0) - 0.5);
	float arc = smoothstep(0.1, 0.03, rings) * step(r, 0.95);
	vec3 col = mix(base_color, pattern_color, arc * 0.55);
	ALBEDO = col;
	ROUGHNESS = 0.8;
	EMISSION = vec3(flash) * 0.6;
}
