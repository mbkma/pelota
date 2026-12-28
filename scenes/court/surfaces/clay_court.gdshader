// A clay court: crushed brick rolled flat, with loose grains on it. The drag net leaves fine
// parallel grooves in it, which the players tread away during a match (see Court.wear_down) into
// lighter, dusty and uneven ground, most behind the baselines. Damp patches are darker. Close up its
// relief shifts with the view. Its lines are tapes that the dust creeps over. Placed by the world
// position, so that it runs on from the court to the surround.
shader_type spatial;

#include "res://scenes/court/surfaces/ground_relief.gdshaderinc"

uniform vec3 clay_color : source_color = vec3(0.5, 0.268, 0.182);
// The dust that lies loose on it, and the ground where it is damp
uniform vec3 dust_color : source_color = vec3(0.62, 0.4, 0.3);
uniform vec3 damp_color : source_color = vec3(0.43, 0.205, 0.132);
uniform sampler2D tone_noise : filter_linear_mipmap_anisotropic, repeat_enable;
// The rolled ground: color (only its variation counts), normal and relief (red: height, green:
// roughness, blue: shade), its size (m) and depth (m)
uniform sampler2D ground_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ground_size = 1.3;
uniform float ground_depth = 0.005;
uniform float ground_strength : hint_range(0.0, 3.0) = 0.8;
// The loose grains: normal and relief, their size (m)
uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grain_size = 0.42;
uniform float grain_strength : hint_range(0.0, 3.0) = 0.9;
// The grooves of the drag net: how far (m) apart and how strong
uniform float groove_spacing = 0.021;
uniform float groove_strength : hint_range(0.0, 1.0) = 0.17;
// How much of the court is trodden where the players run most
uniform float wear : hint_range(0.0, 1.0) = 0.4;
uniform bool is_line = false;
uniform vec3 line_color : source_color = vec3(0.9, 0.88, 0.84);
uniform float relief_distance = 12.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float distance_to_camera = distance(world_position, CAMERA_POSITION_WORLD);
	vec3 view = (world_position - CAMERA_POSITION_WORLD) / distance_to_camera;
	float near = 1.0 - smoothstep(relief_distance * 0.6, relief_distance, distance_to_camera);
	if (near > 0.0) {
		p = relief_hit(ground_relief, p, view, ground_size, ground_depth * near, 8);
	}
	float large = texture(tone_noise, p / 14.0).r;
	float small = texture(tone_noise, turned(p, 0.71) / 2.3).r;
	float fine = texture(tone_noise, turned(p, 1.9) / 0.5).r;

	vec3 ground = texture(ground_color, p / ground_size).rgb;
	vec3 relief = texture(ground_relief, p / ground_size).rgb;
	vec3 grains = texture(grain_relief, turned(p, 1.1) / grain_size).rgb;
	float grains_far = texture(grain_relief, turned(p, 2.3) / (grain_size * 2.7)).r;

	float path = trodden(p);
	float worn = smoothstep(0.25, 0.75, path * wear * 1.3 + (small - 0.5) * 0.55 + (fine - 0.5) * 0.3)
			* smoothstep(0.02, 0.15, path * wear);

	vec3 color = clay_color * (1.0 + (large - 0.5) * 0.3 + (small - 0.5) * 0.12);
	color *= mix(1.0, clamp(dot(ground, vec3(0.333)) / 0.24, 0.5, 1.6), 0.45);
	color = mix(color, damp_color, smoothstep(0.5, 0.78, large * 0.55 + (1.0 - small) * 0.45) * 0.4 * (1.0 - worn));
	float dust = clamp(worn * 0.6 + smoothstep(0.5, 0.75, fine * 0.6 + small * 0.4) * 0.3, 0.0, 1.0);
	color = mix(color, dust_color, dust);
	// Grains lie lighter and darker on it.
	color *= mix(1.0, 0.72 + grains.r * 0.42 + grains_far * 0.18, 0.75);

	// The net is drawn around the court in long loops: along it, and across behind the baselines.
	float ends = smoothstep(14.0, 16.0, abs(p.y));
	vec2 pull = mix(vec2(1.0, 0.0), vec2(0.0, 1.0), ends);
	float phase = (dot(p, pull) + (large - 0.5) * 0.35) / groove_spacing * TAU;
	float footprint = fwidth(phase);
	// Some places the net hardly touches.
	float touched = smoothstep(0.35, 0.65, fine * 0.5 + small * 0.5);
	float groove = touched * cos(phase) * (1.0 - smoothstep(0.7, 1.8, footprint)) * (1.0 - worn) * (0.45 + 0.55 * small);
	color *= 1.0 - touched * (0.5 - 0.5 * sin(phase)) * groove_strength * 0.28 * (1.0 - worn) * (1.0 - smoothstep(0.7, 1.8, footprint));
	// From afar the single grooves blur into broad, faint tracks of the net.
	float track = sin(dot(p, pull) / 1.9 * TAU + (large - 0.5) * 3.0);
	color *= 1.0 + track * 0.022 * (1.0 - worn);

	float covered = 1.0;
	if (is_line) {
		// Dust creeps over the tape from its edges and where it is trodden.
		covered = smoothstep(0.62, 0.86, fine * 0.5 + small * 0.25 + grains.r * 0.3 + worn * 0.28);
		color = mix(line_color * (0.9 + grains_far * 0.1), color * 1.1, covered * 0.85 + 0.07);
	}
	ALBEDO = color * COLOR.rgb;
	AO = mix(1.0, relief.b * mix(1.0, grains.b, 0.6), 0.75);
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = is_line ? mix(0.7, 0.97, covered) : 0.96;
	SPECULAR = 0.15;

	vec2 bend = bend_at(ground_normal, p, ground_size, 0.0) * ground_strength * (0.6 + worn * 0.7);
	bend += bend_at(grain_normal, p, grain_size, 1.1) * grain_strength * (0.55 + dust * 0.6);
	bend += pull * vec2(1.0, -1.0) * groove * groove_strength;
	bend *= is_line ? 0.25 + covered * 0.6 : 1.0;
	vec3 world_normal = normalize(vec3(bend.x, 1.0, -bend.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
}
