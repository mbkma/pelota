// The racket's frame: painted and lacquered graphite with a fine metallic grain, and the overgrip on
// the handle (the strip along the top of the texture), which is dull. The mesh shows the same part of
// the texture on both faces, so the back takes its own texture, whose lettering is not mirrored.
shader_type spatial;

uniform sampler2D front_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D back_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
// A point in the plane of the strings and the direction the front looks in (in the mesh)
uniform vec3 middle = vec3(-0.13126, 0.065617, 0.05207);
uniform vec3 front = vec3(0.23, -0.31, 0.92);
// Rows of the texture the overgrip is on
uniform float grip_end = 0.036;
uniform float roughness : hint_range(0.0, 1.0) = 0.42;
uniform float grip_roughness : hint_range(0.0, 1.0) = 0.9;
uniform float metallic : hint_range(0.0, 1.0) = 0.15;
uniform float lacquer : hint_range(0.0, 1.0) = 0.8;

varying float ahead;

void vertex() {
	ahead = dot(VERTEX - middle, front);
}

void fragment() {
	vec3 front_color = texture(front_texture, UV).rgb;
	vec3 back_color = texture(back_texture, UV).rgb;
	float grip = step(fract(UV.y), grip_end);
	ALBEDO = ahead >= 0.0 ? front_color : back_color;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = mix(roughness, grip_roughness, grip);
	METALLIC = metallic * (1.0 - grip);
	SPECULAR = mix(0.5, 0.25, grip);
	CLEARCOAT = lacquer * (1.0 - grip);
	CLEARCOAT_ROUGHNESS = 0.08;
}
