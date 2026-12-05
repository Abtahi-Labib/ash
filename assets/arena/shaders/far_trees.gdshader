// far_trees.gdshader
// The distant tree line: flat cards showing photos of the real stylized trees
// (assets/arena/textures/far_trees.png, made by tools/bake_tree_impostors.gd,
// 3 columns x 2 rows). Each card turns around its upright axis to face the
// camera, picks its photo from the MultiMesh custom data (r = cell 0..5),
// is tinted by the instance colour and sways a little at the top.
// Unshaded: the photo already has its lighting; scene fog still applies.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_cut : hint_range(0.05, 0.95) = 0.5;
uniform float sway = 0.12;
uniform float brightness = 0.92;

varying float cell;

void vertex() {
	cell = INSTANCE_CUSTOM.r;
	// Face the camera around the vertical axis (cylindrical billboard).
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	to_cam.y = 0.0;
	to_cam = normalize(to_cam);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float top = VERTEX.y + 0.5;                       // 0 at the base, 1 at the top
	vec3 world = origin + right * VERTEX.x * sx + vec3(0.0, 1.0, 0.0) * top * sy;
	world += right * sin(TIME * 0.9 + origin.x * 0.13) * sway * top * top;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	float c = floor(cell + 0.5);
	vec2 cell_uv = vec2(mod(c, 3.0), floor(c / 3.0));
	vec2 uv = (UV + cell_uv) / vec2(3.0, 2.0);
	vec4 tex = texture(atlas, uv);
	ALBEDO = tex.rgb * COLOR.rgb * brightness;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
}
