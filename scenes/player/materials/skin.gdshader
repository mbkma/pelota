// Skin: the skin tone texture (tinted), stubble and shaved hair where the vertex colors have them
// (red: their density; green: the lips), fine pores from a tiling normal map, and sweat that makes
// it wet and shiny, with the dirt of the court on the shins (see Model.exert_after_match_time). No subsurface scattering: Godot's screen-space blur pulls
// what is behind thin limbs (e.g. a court line behind the legs) into the skin.
shader_type spatial;

#include "res://scenes/player/exertion.gdshaderinc"

uniform sampler2D skin_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
// The face painted from photos, already in the skin's tint, on its part of the UV map (left, top, size)
uniform sampler2D face_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_transparent;
const vec3 FACE_RECT = vec3(0.645, 0.3425, 0.35);
uniform float face_relief : hint_range(0.0, 4.0) = 0.5;
// Hairs cut to the skin: their height, tiling; the denser they grow, the more of them show
uniform sampler2D stubble_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float stubble_scale = 22.0;
uniform vec3 beard_color : source_color = vec3(0.12, 0.08, 0.05);
// The scalp under the hair is as dark as the roots, so no skin shows between the locks: from the
// first density to the second it goes over from stubble
uniform vec3 hair_color : source_color = vec3(0.12, 0.08, 0.05);
uniform float root_shade : hint_range(0.0, 1.0) = 0.5;
uniform vec2 scalp_density = vec2(0.88, 0.97);
// How dark the skin gets from the hair in it
uniform float stubble_shadow : hint_range(0.0, 1.0) = 0.7;
// Light coming through the skin where it turns away from the sun
uniform vec3 scatter_color : source_color = vec3(0.20, 0.06, 0.035);
uniform vec3 lip_tint : source_color = vec3(0.80, 0.73, 0.74);
uniform sampler2D pores_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Pore tiles per UV unit, and how strongly they show
uniform float pore_scale = 24.0;
uniform float pore_strength : hint_range(0.0, 1.0) = 0.35;
// How strongly the skin's own marks (creases, veins, freckles in its texture) stand out from it, and the
// texels between the places compared
uniform float relief : hint_range(0.0, 4.0) = 1.6;
uniform float relief_texels = 1.5;
// Dry skin is fairly rough and reflects less than most dielectrics (F0 about 0.028)
uniform float roughness : hint_range(0.0, 1.0) = 0.7;
uniform float specular : hint_range(0.0, 1.0) = 0.35;
// How much the player sweats, in [0, 1]: the skin gets smoother and gets a wet film
uniform float sweat : hint_range(0.0, 1.0) = 0.0;
uniform float wet_roughness : hint_range(0.0, 1.0) = 0.22;
uniform float wet_clearcoat : hint_range(0.0, 1.0) = 0.9;
// Beads of sweat per UV unit
uniform float bead_scale = 210.0;
// How dirty the player is, in [0, 1], and the color of the dirt: it sticks to the shins
uniform float dirt : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dirt_color : source_color = vec3(0.55, 0.23, 0.12);

// Where the skin is on the body in its rest pose (see player_body_import.gd)
varying vec3 rest_position;

void vertex() {
	rest_position = CUSTOM0.xyz;
}

// A bead of sweat at `at`: which way it bends the normal, and how much there is one
vec3 bead(vec2 at, float amount) {
	vec2 cell = floor(at);
	float chance = exertion_hash(vec3(cell, 3.0));
	vec2 middle = vec2(0.3) + 0.4 * vec2(exertion_hash(vec3(cell, 7.0)), exertion_hash(vec3(cell, 11.0)));
	vec2 off = fract(at) - middle;
	float size = mix(0.14, 0.3, chance);
	float there = step(1.0 - amount, chance) * smoothstep(size, size * 0.7, length(off));
	return vec3(off / size * there, there);
}

float lightness(vec2 at) {
	return dot(texture(skin_texture, at).rgb, vec3(0.3, 0.59, 0.11));
}

void fragment() {
	vec3 skin = texture(skin_texture, UV).rgb * tint;
	vec2 face_uv = (UV - FACE_RECT.xy) / FACE_RECT.z;
	bool on_face = all(greaterThan(face_uv, vec2(0.0))) && all(lessThan(face_uv, vec2(1.0)));
	vec4 face = texture(face_texture, face_uv) * float(on_face);
	// The photo has the lips and the short beard
	skin = mix(skin * mix(vec3(1.0), lip_tint, COLOR.g), face.rgb, face.a);
	float density = clamp(COLOR.r, 0.0, 1.0) * (1.0 - face.a);
	float hairs = texture(stubble_texture, UV * stubble_scale).r;
	float stubble = smoothstep(0.85 - density * 0.85, 1.1 - density * 0.75, hairs) * step(0.01, density);
	// From afar the single hairs blur into a shadow
	stubble = max(stubble * 0.85, density * 0.32 + density * density * 0.35);
	vec3 shadow = skin * mix(vec3(1.0), vec3(0.52, 0.52, 0.56), density * stubble_shadow);
	float scalp = smoothstep(scalp_density.x, scalp_density.y, density);
	ALBEDO = mix(mix(shadow, beard_color, stubble), hair_color * root_shade, scalp);
	BACKLIGHT = skin * scatter_color * (1.0 - scalp);
	vec3 pores = mix(vec3(0.5, 0.5, 1.0), texture(pores_texture, UV * pore_scale).rgb, pore_strength);
	// Darker marks lie deeper
	vec2 texel = relief_texels / vec2(textureSize(skin_texture, 0));
	float here = lightness(UV);
	vec2 slope = vec2(here - lightness(UV + vec2(texel.x, 0.0)), lightness(UV + vec2(0.0, texel.y)) - here);
	slope *= relief * (1.0 - density) * (1.0 - face.a);
	vec2 face_texel = vec2(relief_texels / vec2(textureSize(face_texture, 0)));
	float face_here = dot(face.rgb, vec3(0.3, 0.59, 0.11));
	slope += face.a * face_relief * vec2(
		face_here - dot(texture(face_texture, face_uv + vec2(face_texel.x, 0.0)).rgb, vec3(0.3, 0.59, 0.11)),
		dot(texture(face_texture, face_uv + vec2(0.0, face_texel.y)).rgb, vec3(0.3, 0.59, 0.11)) - face_here
	);
	// The sweat stands in a film, thicker in some places, and in beads that show up close.
	float film = clamp(sweat * 1.15 - 0.15 + (blotches(vec3(UV * 34.0, 1.0)) - 0.5) * 0.9 * (1.0 - sweat * 0.5), 0.0, 1.0)
			* smoothstep(0.0, 0.1, sweat) * (1.0 - scalp);
	vec2 bead_place = UV * bead_scale;
	vec3 drop = bead(bead_place, sweat * 0.5) * (1.0 - smoothstep(0.25, 0.7, length(fwidth(bead_place)))) * (1.0 - scalp);
	NORMAL_MAP = vec3(clamp(pores.xy + slope + drop.xy * vec2(0.3, -0.3), 0.0, 1.0), pores.z);
	ALBEDO *= mix(1.0, 0.9, film);
	float dirty = splashed(rest_position.y, rest_position * vec3(34.0, 22.0, 34.0), dirt) * 0.75;
	ALBEDO = mix(ALBEDO, dirt_color, dirty);
	film *= 1.0 - dirty;
	// Oilier where it is lighter and drier in the creases
	float sheen = clamp((here - 0.5) * 0.25, -0.08, 0.08);
	ROUGHNESS = mix(roughness - COLOR.g * 0.2 - sheen, wet_roughness, max(film, drop.z));
	SPECULAR = mix(specular, 0.5, film) * (1.0 - scalp);
	CLEARCOAT = wet_clearcoat * max(film, drop.z);
	CLEARCOAT_ROUGHNESS = 0.16;
}
