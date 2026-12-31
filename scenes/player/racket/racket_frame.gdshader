// The racket's frame: painted and lacquered graphite, metallic with fine flakes where the paint's alpha says
// so, and the overgrip on the handle, which is white in the paint, dull and may be tinted.
shader_type spatial;

uniform sampler2D paint_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
// The handle's part of the texture (left, top, right, bottom)
uniform vec4 grip_area = vec4(0.149, 0.72, 0.81, 0.985);
uniform vec3 grip_tint : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.45;
uniform float metallic_roughness : hint_range(0.0, 1.0) = 0.32;
uniform float grip_roughness : hint_range(0.0, 1.0) = 0.88;
uniform float metallic : hint_range(0.0, 1.0) = 0.6;
uniform float lacquer : hint_range(0.0, 1.0) = 0.7;

void fragment() {
	vec4 paint = texture(paint_texture, UV);
	float grip = float(all(greaterThan(UV, grip_area.xy)) && all(lessThan(UV, grip_area.zw)));
	ALBEDO = paint.rgb * mix(vec3(1.0), grip_tint, grip);
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = mix(mix(roughness, metallic_roughness, paint.a), grip_roughness, grip);
	METALLIC = metallic * paint.a * (1.0 - grip);
	SPECULAR = mix(0.5, 0.25, grip);
	CLEARCOAT = lacquer * (1.0 - grip);
	CLEARCOAT_ROUGHNESS = 0.08;
}
