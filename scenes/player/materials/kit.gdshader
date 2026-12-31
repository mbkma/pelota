// A garment of the kit (see KitDesign): its pattern mask (green: the second color, blue: the trim
// color, elsewhere the main color; none: plain) colors the cloth, a tiling knit gives it its weave,
// and a normal map (folds, seams) and a detail texture (the shade in the folds, stitching, wear:
// brightness around 0.5) add the garment's own shape. Logos lie on it where the body in its rest pose
// has them (CUSTOM0, see player_body_import.gd). Inside faces (seen through hems and collars) are
// darker. Where the shirt and the shorts are soaked they stick to the skin, whose shape they then have:
// their vertex colors say where it is (red, green: its direction in tangent space, blue: how far), and
// alpha how far the shorts are tucked in under the shirt (see pelota-files/tools/blender/cloth_fit.py).
shader_type spatial;
render_mode cull_disabled;

#include "res://scenes/player/exertion.gdshaderinc"
#include "res://scenes/player/materials/own_eyes.gdshaderinc"

const int MAX_LOGOS = 4;

uniform sampler2D pattern : hint_default_black, filter_linear_mipmap_anisotropic;
uniform vec3 main_color : source_color = vec3(1.0);
uniform vec3 second_color : source_color = vec3(0.1);
uniform vec3 trim_color : source_color = vec3(0.5);
uniform sampler2D detail_texture : hint_default_white, filter_linear_mipmap_anisotropic;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.0;
uniform sampler2D knit_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Knit tiles per UV unit, and how strongly it shows
uniform float knit_scale = 60.0;
uniform float knit_strength : hint_range(0.0, 1.0) = 0.3;
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
// Sheen of the fibers at grazing angles
uniform float sheen : hint_range(0.0, 1.0) = 0.3;
// Light that comes through the cloth: the thinner it is, the brighter its shaded side
uniform float thinness : hint_range(0.0, 1.0) = 0.0;
// The logos on this garment (see KitLogo): shape (alpha), linear color and where they lie
uniform int logo_count : hint_range(0, 4) = 0;
uniform sampler2D logo_textures[MAX_LOGOS] : filter_linear_mipmap, repeat_disable;
uniform vec4 logo_colors[MAX_LOGOS];
uniform mat4 logo_places[MAX_LOGOS];
// Whether the logos show on both sides of the body, mirrored, as on a pair of shoes
uniform bool logos_mirrored = false;

// How much the player sweats and how dirty it is, in [0, 1], and the color of the dirt
uniform float sweat : hint_range(0.0, 1.0) = 0.0;
uniform float dirt : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dirt_color : source_color = vec3(0.55, 0.23, 0.12);
// How the garment gets wet and dirty: 0 not at all, 1 a shirt, 2 shorts, 3 shoes, 4 socks,
// 5 a headband, wristband or cap
uniform int garment : hint_range(0, 5) = 0;

// Whether the player wears the shirt over the shorts
uniform bool under_shirt = true;
// How close soaked cloth gets to the skin (1: all the way), and how much it takes on its shape
uniform float sticking : hint_range(0.0, 1.0) = 0.85;
uniform float skin_shape : hint_range(0.0, 1.0) = 0.7;

// The distance (m) to the skin that is a full vertex color, and how far (m) the shorts are drawn in
// under the shirt
const float FULL_GAP = 0.03;
const float TUCKED_IN = 0.016;

varying vec3 rest_position;
// How much the cloth sticks to the skin here
varying float stuck;

void vertex() {
	rest_position = CUSTOM0.xyz;
	stuck = 0.0;
	if (garment == 1 || garment == 2) {
		stuck = garment == 1 ? soaked_shirt(rest_position, sweat) : soaked_shorts(rest_position, sweat);
		vec2 across = COLOR.rg * 2.0 - 1.0;
		vec3 away = normalize(
			TANGENT * across.x + BINORMAL * across.y
			+ NORMAL * sqrt(max(1.0 - dot(across, across), 0.0))
		);
		VERTEX -= away * COLOR.b * FULL_GAP * stuck * sticking;
		if (garment == 2 && under_shirt) {
			VERTEX -= NORMAL * TUCKED_IN * COLOR.a;
		}
		NORMAL = normalize(mix(NORMAL, away, stuck * skin_shape));
	}
}

void fragment() {
	if (
		!IN_SHADOW_PASS
		&& in_own_eyes(CAMERA_VISIBLE_LAYERS)
		&& is_too_close(length(VERTEX), rest_position.x, FRAGCOORD.xy)
	) {
		discard;
	}
	vec4 mask = texture(pattern, UV);
	vec3 color = mix(main_color, second_color, mask.g);
	color = mix(color, trim_color, mask.b);
	float detail = texture(detail_texture, UV).r * 2.0;
	float print = 0.0;
	for (int i = 0; i < logo_count; i++) {
		vec3 rest = rest_position;
		if (logos_mirrored) {
			rest.x = abs(rest.x);
		}
		vec3 at = (logo_places[i] * vec4(rest, 1.0)).xyz;
		// Lettering reads the same way on both shoes
		if (logos_mirrored && rest_position.x < 0.0) {
			at.x = 1.0 - at.x;
		}
		float shape = textureLod(logo_textures[i], at.xy, 0.0).a;
		// From afar the picture's own mipmaps, picked by how fast the place on the cloth changes
		vec2 texels = at.xy * vec2(textureSize(logo_textures[i], 0));
		float footprint = max(length(dFdx(texels)), length(dFdy(texels)));
		if (footprint > 1.0) {
			shape = textureLod(logo_textures[i], at.xy, log2(footprint)).a;
		}
		vec2 inside = step(vec2(0.0), at.xy) * step(at.xy, vec2(1.0));
		shape *= inside.x * inside.y * step(-0.09, at.z) * logo_colors[i].a;
		color = mix(color, logo_colors[i].rgb, shape);
		print = max(print, shape);
	}
	color *= mix(1.0, detail, detail_strength);
	vec3 shape = mix(vec3(0.5, 0.5, 1.0), texture(normal_texture, UV).rgb, normal_strength);
	vec3 knit = mix(vec3(0.5, 0.5, 1.0), texture(knit_texture, UV * knit_scale).rgb, knit_strength * (1.0 - print * 0.7));
	vec3 n1 = shape * 2.0 - 1.0;
	vec3 n2 = knit * 2.0 - 1.0;
	float wet = 0.0;
	float dirty = 0.0;
	if (garment == 1) {
		wet = soaked_shirt(rest_position, sweat);
		dirty = smeared(rest_position, dirt);
	} else if (garment == 2) {
		wet = soaked_shorts(rest_position, sweat);
		dirty = smeared(rest_position, dirt);
	} else if (garment == 3) {
		float low = smoothstep(0.1, 0.02, rest_position.y);
		dirty = dirty_where(low * 0.45 + blotches(rest_position * 38.0) * 0.8, dirt);
	} else if (garment == 4) {
		dirty = splashed(rest_position.y * 0.8, rest_position * vec3(38.0, 24.0, 38.0), dirt);
	} else if (garment == 5) {
		wet = sweat * 0.8;
	}
	// Wet cloth is darker and lets the skin show through where it is light; dark cloth gets a sheen.
	float lightness = dot(color, vec3(0.3, 0.59, 0.11));
	color *= mix(vec3(1.0), mix(vec3(0.42), vec3(0.58, 0.54, 0.53), smoothstep(0.1, 0.7, lightness)), wet);
	color = mix(color, dirt_color * (0.75 + 0.35 * detail * 0.5), dirty * 0.82);
	NORMAL_MAP = normalize(vec3(n1.xy + n2.xy, n1.z * n2.z)) * 0.5 + 0.5;
	ALBEDO = FRONT_FACING ? color : color * 0.55;
	ROUGHNESS = mix(mix(mix(roughness, 0.55, print), 0.6, wet), 0.95, dirty);
	SPECULAR = mix(0.5, 0.42, wet);
	BACKLIGHT = color * thinness;
	RIM = sheen * (1.0 - wet * 0.8);
	RIM_TINT = 0.6;
}
