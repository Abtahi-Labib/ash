// blossom_clump.gdshader
// Core of the stylized sakura blossom clumps (tools/blender/sakura_tree.py):
// a soft, rounded pink mass. Colour comes from the clump's vertex colour
// (lighter on top, darker underneath), plus a fine pattern of individual
// blossoms so it reads as flowers, not plastic. Soft wrapped lighting, light
// through the blossoms from behind, and the same wind sway as the petal cards
// (blossom.gdshader) so clump and fringe move together.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float flower_scale = 16.0;     // blossoms per metre
uniform float flower_amount = 0.5;     // 0 = smooth, 1 = many light spots
uniform float flower_contrast = 0.12;  // how much the little blossoms stand out
// Soft inner glow so the blossom stays pink on the shaded side (the sunset
// sun is behind the big tree in most gameplay views).
uniform vec3 glow : source_color = vec3(0.95, 0.58, 0.68);
uniform float glow_energy = 0.55;
uniform float backlight = 0.6;
uniform float sway = 0.07;
uniform float sway_speed = 1.2;
uniform vec3 wind_dir = vec3(1.0, 0.0, 0.35);

varying vec3 obj_pos;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	obj_pos = VERTEX;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y / 7.0, 0.0, 1.4);
	float t = TIME * sway_speed + dot(world.xz, vec2(0.37, 0.23));
	float gust = sin(t) * 0.7 + sin(t * 2.31 + 1.7) * 0.3;
	vec3 off = normalize(wind_dir) * gust * sway * h;
	off.y += sin(t * 1.7 + world.x * 0.5) * sway * 0.35 * h;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
}

void fragment() {
	vec3 base = COLOR.rgb * tint;
	// Little blossoms: light round spots on a grid, randomly kept.
	vec3 p = obj_pos * flower_scale;
	vec3 cell = floor(p);
	float keep = step(1.0 - flower_amount, hash(cell));
	float spot = smoothstep(0.38, 0.2, length(fract(p) - 0.5)) * keep;
	// Soft mottling so the surface isn't flat, then the blossom spots on top.
	float mottle = hash(floor(obj_pos * 3.0)) * 0.5 + hash(floor(obj_pos * 7.0)) * 0.5;
	vec3 col = base * (1.0 - flower_contrast + mottle * flower_contrast);
	col = mix(col, col * (1.0 + flower_contrast * 1.5), spot);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	EMISSION = glow * glow_energy * COLOR.rgb;
	BACKLIGHT = vec3(backlight) * col;
}
