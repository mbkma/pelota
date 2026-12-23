// Skin: the skin tone texture (tinted), stubble and shaved hair where the vertex colors have them
// (red: their density; green: the lips), fine pores from a tiling normal map, and sweat that makes
// it wet and shiny (see Model.set_sweat). No subsurface scattering: Godot's screen-space blur pulls
// what is behind thin limbs (e.g. a court line behind the legs) into the skin.
shader_type spatial;

uniform sampler2D skin_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
// Hairs cut to the skin: their height, tiling; the denser they grow, the more of them show
uniform sampler2D stubble_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float stubble_scale = 22.0;
uniform vec3 beard_color : source_color = vec3(0.12, 0.08, 0.05);
// How dark the skin gets from the hair in it
uniform float stubble_shadow : hint_range(0.0, 1.0) = 0.7;
// Light coming through the skin where it turns away from the sun
uniform vec3 scatter_color : source_color = vec3(0.20, 0.06, 0.035);
uniform vec3 lip_tint : source_color = vec3(0.80, 0.73, 0.74);
uniform sampler2D pores_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Pore tiles per UV unit, and how strongly they show
uniform float pore_scale = 24.0;
uniform float pore_strength : hint_range(0.0, 1.0) = 0.35;
// Dry skin is fairly rough and reflects less than most dielectrics (F0 about 0.028)
uniform float roughness : hint_range(0.0, 1.0) = 0.7;
uniform float specular : hint_range(0.0, 1.0) = 0.35;
// How much the player sweats, in [0, 1]: the skin gets smoother and gets a wet film
uniform float sweat : hint_range(0.0, 1.0) = 0.0;
uniform float wet_roughness : hint_range(0.0, 1.0) = 0.25;
uniform float wet_clearcoat : hint_range(0.0, 1.0) = 0.6;

void fragment() {
	vec3 skin = texture(skin_texture, UV).rgb * tint;
	skin *= mix(vec3(1.0), lip_tint, COLOR.g);
	float density = clamp(COLOR.r, 0.0, 1.0);
	float hairs = texture(stubble_texture, UV * stubble_scale).r;
	float stubble = smoothstep(0.85 - density * 0.85, 1.1 - density * 0.75, hairs) * step(0.01, density);
	// From afar the single hairs blur into a shadow
	stubble = max(stubble * 0.85, density * 0.32 + density * density * 0.35);
	vec3 shadow = skin * mix(vec3(1.0), vec3(0.52, 0.52, 0.56), density * stubble_shadow);
	ALBEDO = mix(shadow, beard_color, stubble);
	BACKLIGHT = skin * scatter_color;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(pores_texture, UV * pore_scale).rgb, pore_strength);
	ROUGHNESS = mix(roughness - COLOR.g * 0.2, wet_roughness, sweat);
	SPECULAR = specular;
	CLEARCOAT = wet_clearcoat * sweat;
	CLEARCOAT_ROUGHNESS = 0.2;
}
