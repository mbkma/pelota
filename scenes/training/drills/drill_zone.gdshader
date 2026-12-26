// A thin mat on the court with a border; lit like the court.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 color : source_color = vec4(1.0, 0.714, 0.196, 1.0);
uniform vec2 size = vec2(2.0, 2.0); // m
uniform float border = 0.07; // m
uniform float fill : hint_range(0.0, 1.0) = 0.38;

void fragment() {
	vec2 from_edge = min(UV, 1.0 - UV) * size;
	float edge = min(from_edge.x, from_edge.y);
	float line = 1.0 - smoothstep(border - fwidth(edge), border + fwidth(edge), edge);
	ALBEDO = color.rgb;
	ROUGHNESS = 0.9;
	ALPHA = mix(fill, 0.95, line);
}
