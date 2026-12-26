// Hair, eyebrows and beards of strand cards (see pelota-files/tools/blender/head_sculptor.py): the
// texture gives the strands (alpha) and the brightness of each, the material the color, so any hair
// can have any color. Vertex colors: red the shade from the dark roots to the tips, green how solid
// the hair is (thinning out at the hairline), blue a random tone per lock.
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage, diffuse_lambert_wrap;

#include "res://scenes/player/cloth_sway.gdshaderinc"

uniform sampler2D strands_texture : filter_linear_mipmap_anisotropic;
uniform vec3 hair_color : source_color = vec3(0.12, 0.08, 0.05);
// How much the strands and the locks differ from each other
uniform float strand_contrast : hint_range(0.0, 1.0) = 0.8;
uniform float lock_contrast : hint_range(0.0, 1.0) = 0.25;
uniform float roughness : hint_range(0.0, 1.0) = 0.5;
uniform float specular : hint_range(0.0, 1.0) = 0.3;
// Shine stretched across the strands
uniform float anisotropy : hint_range(-1.0, 1.0) = 0.7;

void vertex() {
	// The roots (dark) are fixed, the tips swing.
	VERTEX = swayed(VERTEX, NORMAL, smoothstep(0.55, 1.0, COLOR.r));
}

void fragment() {
	vec4 strands = texture(strands_texture, UV);
	float shade = mix(1.0, strands.r / 0.72, strand_contrast) * COLOR.r;
	shade *= 1.0 + (COLOR.b - 0.5) * lock_contrast;
	// Sun-lightened strands are also a little warmer
	ALBEDO = hair_color * shade * mix(vec3(1.0), vec3(1.06, 1.0, 0.92), COLOR.b);
	// The texture is imported with mipmaps that preserve the coverage at the threshold below, so the
	// hair does not thin out from afar
	float alpha = strands.a * smoothstep(0.0, 1.0, COLOR.g * 1.9 - (1.0 - strands.r));
	ALPHA = clamp(alpha, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.2;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(strands_texture, 0));
	// Cards are lit alike from both sides: their normals follow the head, not the card
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = roughness;
	SPECULAR = specular * strands.r * COLOR.r;
	ANISOTROPY = anisotropy;
	BACKLIGHT = hair_color * 0.15;
	AO = COLOR.r * 0.8;
	AO_LIGHT_AFFECT = 0.3;
}
