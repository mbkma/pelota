// Skin: the skin tone texture (tinted), stubble and shaved hair where the vertex colors have them
// (red: their density; green: the lips), fine pores from a tiling normal map, and sweat that makes
// it wet and shiny, with the muscles, veins, body hair and tan of an athlete's arms and legs (maps by
// pelota-files/tools/skin/make_body_details.py), and with the dirt of the court on the shins (see
// Model.exert_after_match_time). The body is whole: where it lies under clothes (blue: how deep under
// the shirt, alpha: under the shorts, see pelota-files/tools/blender/cloth_fit.py) it is drawn in while
// they are worn, and hidden deep under the shorts. Under the shirt it stays, as its hem swings up. No subsurface scattering: Godot's screen-space blur pulls what is
// behind thin limbs (e.g. a court line behind the legs) into the skin.
shader_type spatial;

#include "res://scenes/player/exertion.gdshaderinc"
#include "res://scenes/player/materials/own_eyes.gdshaderinc"

uniform sampler2D skin_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
// The face painted from photos, already in the skin's tint, on its part of the UV map (left, top, size)
// A face for every skin tone, under it: how light it is against the skin (0.5: as light as it)
uniform sampler2D plain_face_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_transparent;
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
// How much of the skin a full beard covers
uniform float beard_cover : hint_range(0.0, 1.0) = 0.6;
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
// The muscles, tendons and veins, and how much they stand out
uniform sampler2D muscles_texture : hint_normal, filter_linear_mipmap_anisotropic;
uniform float muscle_definition : hint_range(0.0, 1.5) = 0.6;
uniform float muscle_relief : hint_range(0.0, 4.0) = 1.2;
// Red: where hair grows on the body, green: hollows and ridges between the muscles, blue: redness, alpha: how much
// sun the skin gets (0 under the kit, half on the head, 1 on arms and legs)
uniform sampler2D body_marks_texture : filter_linear_mipmap_anisotropic, hint_default_transparent;
uniform sampler2D body_hairs_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float body_hair : hint_range(0.0, 1.0) = 0.5;
uniform vec3 body_hair_color : source_color = vec3(0.12, 0.08, 0.05);
// Hair tiles per UV unit
uniform float body_hair_scale = 46.0;
// The skin's color where the sun reaches it most, and where it never does
uniform float tan_strength : hint_range(0.0, 1.0) = 0.5;
uniform vec3 tan_color : source_color = vec3(0.87, 0.76, 0.66);
uniform vec3 pale_color : source_color = vec3(1.10, 1.10, 1.12);
uniform vec3 redness_color : source_color = vec3(1.0, 0.80, 0.76);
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

// Whether the player wears the shirt (the shorts always)
uniform bool shirt_worn = true;
uniform vec3 underwear_color : source_color = vec3(0.03, 0.03, 0.035);
// The head and the neck, which the own eyes do not see, in the rest pose: above this height (m) and this close to the middle
const float NECK_HEIGHT = 1.47;
const float NECK_HALF_WIDTH = 0.12;

// Depth (m) under a garment that is a full vertex color, from which on the skin is hidden under the
// shorts, as the legs pass each other, and where the underwear begins
const float FULL_DEPTH = 0.1;
const float HIDDEN_UNDER_SHORTS = 0.055;
const float UNDERWEAR_DEPTH = 0.04;
// How far (m) the skin is drawn in under the cloth, all the way so deep under it
const float DRAWN_IN = 0.014;
const float DRAWN_IN_DEPTH = 0.025;
// How far (m) covered skin steps back from the camera, along its view: cloth that a bend of the body presses
// a little into it is still drawn over it, and where the cloth gapes the body shows in its place
const float BEHIND_CLOTH = 0.06;

// Where the skin is on the body in its rest pose (see player_body_import.gd)
varying vec3 rest_position;
// Above 1 the shorts hide it
varying float hidden;

void vertex() {
	rest_position = CUSTOM0.xyz;
	vec2 depth = vec2(shirt_worn ? COLOR.b : 0.0, COLOR.a) * FULL_DEPTH;
	hidden = depth.y / HIDDEN_UNDER_SHORTS;
	float covered = smoothstep(0.0, DRAWN_IN_DEPTH, max(depth.x, depth.y));
	VERTEX -= NORMAL * DRAWN_IN * covered;
	if (!IN_SHADOW_PASS) {
		vec3 camera = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
		VERTEX += normalize(VERTEX - camera) * BEHIND_CLOTH * covered;
	}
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

// How much of the skin at `at` the hairs of the arms and legs cover, where they grow with `density`
float hairs_on_body(vec2 at, float density) {
	vec2 place = at * body_hair_scale;
	// They lie along the limb: the arms are at the top of the UV map, across it
	bool on_arm = at.y < 0.3;
	vec2 first = texture(body_hairs_texture, place).rg;
	vec2 second = texture(body_hairs_texture, place * 0.71 + vec2(0.37, 0.61)).rg;
	float hairs = max(on_arm ? first.g : first.r, on_arm ? second.g : second.r);
	// The denser, the more of them; from afar the single hairs blur into a shade
	float edge = 1.0 - density * 0.85;
	return max(smoothstep(edge - 0.12, edge + 0.12, hairs) * 0.8, hairs * density * 0.75) * step(0.01, density);
}

float lightness(vec2 at) {
	return dot(texture(skin_texture, at).rgb, vec3(0.3, 0.59, 0.11));
}

void fragment() {
	if (hidden > 1.0) {
		discard;
	}
	if (!IN_SHADOW_PASS && in_own_eyes(CAMERA_VISIBLE_LAYERS)) {
		bool is_head = rest_position.y > NECK_HEIGHT && abs(rest_position.x) < NECK_HALF_WIDTH;
		bool is_clothed = shirt_worn && COLOR.b > 0.0;
		if (is_head || (is_clothed && is_too_close(length(VERTEX), rest_position.x, FRAGCOORD.xy))) {
			discard;
		}
	}
	vec3 skin = texture(skin_texture, UV).rgb * tint;
	vec4 marks = texture(body_marks_texture, UV);
	skin *= mix(vec3(1.0), pale_color, tan_strength * clamp(1.0 - 2.0 * marks.a, 0.0, 1.0));
	skin *= mix(vec3(1.0), tan_color, tan_strength * clamp(2.0 * marks.a - 1.0, 0.0, 1.0));
	skin *= mix(vec3(1.0), redness_color, marks.b * 0.4);
	skin *= 1.0 + (marks.g - 0.5) * muscle_definition * 0.85;
	float fuzz = hairs_on_body(UV, marks.r * body_hair);
	skin = mix(skin, body_hair_color, fuzz);
	vec2 face_uv = (UV - FACE_RECT.xy) / FACE_RECT.z;
	bool on_face = all(greaterThan(face_uv, vec2(0.0))) && all(lessThan(face_uv, vec2(1.0)));
	vec4 face = texture(face_texture, face_uv) * float(on_face);
	vec4 plain_face = texture(plain_face_texture, face_uv) * float(on_face);
	// The photos have the lips and the short beard
	skin *= mix(mix(vec3(1.0), lip_tint, COLOR.g), plain_face.rgb * 2.0, plain_face.a);
	skin = mix(skin, face.rgb, face.a);
	float painted = max(face.a, plain_face.a);
	float density = clamp(COLOR.r, 0.0, 1.0) * (1.0 - painted);
	float hairs = texture(stubble_texture, UV * stubble_scale).r;
	float stubble = smoothstep(0.85 - density * 0.85, 1.1 - density * 0.75, hairs) * step(0.01, density);
	// From afar the single hairs blur into a shadow
	stubble = max(stubble * 0.85, density * 0.32 + density * density * 0.35);
	vec3 shadow = skin * mix(vec3(1.0), vec3(0.52, 0.52, 0.56), density * stubble_shadow);
	float scalp = smoothstep(scalp_density.x, scalp_density.y, density);
	// The skin shows through a beard, which ends in the painted face
	stubble *= mix(beard_cover, 1.0, scalp);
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
	vec2 muscles = (texture(muscles_texture, UV).xy - 0.5) * muscle_definition * muscle_relief;
	NORMAL_MAP = vec3(clamp(pores.xy + muscles + slope + drop.xy * vec2(0.3, -0.3), 0.0, 1.0), pores.z);
	ALBEDO *= mix(1.0, 0.9, film);
	float dirty = splashed(rest_position.y, rest_position * vec3(34.0, 22.0, 34.0), dirt) * 0.75;
	ALBEDO = mix(ALBEDO, dirt_color, dirty);
	film *= 1.0 - dirty;
	float underwear = smoothstep(UNDERWEAR_DEPTH, UNDERWEAR_DEPTH + 0.002, COLOR.a * FULL_DEPTH);
	ALBEDO = mix(ALBEDO, underwear_color, underwear);
	film *= 1.0 - underwear;
	// Oilier where it is lighter and drier in the creases
	float sheen = clamp((here - 0.5) * 0.25, -0.08, 0.08);
	ROUGHNESS = mix(roughness - COLOR.g * 0.2 - sheen, wet_roughness, max(film, drop.z));
	SPECULAR = mix(specular, 0.5, film) * (1.0 - scalp);
	CLEARCOAT = wet_clearcoat * max(film, drop.z);
	CLEARCOAT_ROUGHNESS = 0.16;
}
