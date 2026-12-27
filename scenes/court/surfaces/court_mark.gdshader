// A mark on a clay court (see CourtMarks): an oval, soft towards its edge, in the instance's color.
shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

void fragment() {
	vec2 from_middle = UV * 2.0 - 1.0;
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * smoothstep(1.0, 0.65, length(from_middle));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
