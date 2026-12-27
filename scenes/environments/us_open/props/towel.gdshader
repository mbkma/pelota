// A terry towel: the print of the towel by UV, the loops of the cloth as a fine normal map, and the
// soft bright rim that the loops standing up at its edges make.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D print : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D loops : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D loops_roughness : hint_roughness_r, filter_linear_mipmap, repeat_enable;
// How often the loops repeat across the towel's width and along its length
uniform vec2 loops_repeat = vec2(5.0, 11.0);
uniform float loops_depth : hint_range(0.0, 2.0) = 1.1;
uniform float fuzz : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec3 color = texture(print, UV).rgb;
	vec2 cloth = UV * loops_repeat;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = color * (1.0 + rim * fuzz * 2.0) + rim * fuzz * 0.03;
	NORMAL_MAP = texture(loops, cloth).rgb;
	NORMAL_MAP_DEPTH = loops_depth;
	ROUGHNESS = mix(0.85, 1.0, texture(loops_roughness, cloth).r);
	SPECULAR = 0.15;
}
