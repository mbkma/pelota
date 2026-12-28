// A flag hung by its upper edge, rippling gently.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D flag : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	VERTEX.z += sin(UV.y * 7.0 - TIME * 1.6 + UV.x * 4.0) * 0.1 * UV.y;
}

void fragment() {
	ALBEDO = texture(flag, UV).rgb * 0.85;
	ROUGHNESS = 0.8;
}
