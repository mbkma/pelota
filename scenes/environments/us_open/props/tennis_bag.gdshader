// A tennis bag: printed polyester in the paint of its design, with the seams, zips and creases all bags share
// (pelota-files/bag/make_bags.py).
shader_type spatial;

uniform sampler2D paint_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
// How light the seams, zips and folds are, 1.5 times as light at most
uniform sampler2D shade_texture : filter_linear_mipmap_anisotropic;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.62;
uniform float specular : hint_range(0.0, 1.0) = 0.4;

void fragment() {
	float shade = texture(shade_texture, UV).r * 1.5;
	ALBEDO = texture(paint_texture, UV).rgb * shade;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	AO = min(shade, 1.0);
}
