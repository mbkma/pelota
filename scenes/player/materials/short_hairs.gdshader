// Eyebrows and beards: single hairs on cards lying on the skin (see
// pelota-files/tools/blender/head_sculptor.py), blended softly over it. All hairs of one have the
// same color, so their order does not matter. Vertex colors as in strand_hair.gdshader.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_lambert_wrap;

uniform sampler2D hairs_texture : filter_linear_mipmap_anisotropic;
uniform vec3 hair_color : source_color = vec3(0.12, 0.08, 0.05);
uniform float opacity : hint_range(0.0, 1.0) = 0.9;
uniform float roughness : hint_range(0.0, 1.0) = 0.7;
uniform float specular : hint_range(0.0, 1.0) = 0.1;

void fragment() {
	vec4 hairs = texture(hairs_texture, UV);
	ALBEDO = hair_color * COLOR.r * hairs.r / 0.72 * (0.85 + COLOR.b * 0.3);
	ALPHA = hairs.a * opacity;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
