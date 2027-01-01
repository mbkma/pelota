// A clay court: crushed brick rolled flat, with loose grains on it. The drag net leaves fine
// parallel grooves in it, which the players tread away during a match (see Court.wear_down) into
// lighter, dusty and uneven ground, most behind the baselines, full of slides, prints and the crumbs they
// throw up (pelota-files/court/make_clay_marks.py). Damp patches are darker, and the ground is not quite
// level. Close up its relief shifts with the view. Its lines are tapes with a veil of dust on them: clay creeps over
// their edges, and where the players tread they vanish under it in stretches. Placed by the world
// position, so that it runs on from the court to the surround.
shader_type spatial;

#include "res://scenes/court/surfaces/ground_relief.gdshaderinc"

uniform vec3 clay_color : source_color = vec3(0.582, 0.312, 0.225);
// The dust that lies loose on it, and the ground where it is damp
uniform vec3 dust_color : source_color = vec3(0.69, 0.425, 0.32);
uniform vec3 damp_color : source_color = vec3(0.36, 0.165, 0.105);
uniform sampler2D tone_noise : filter_linear_mipmap_anisotropic, repeat_enable;
// The rolled ground: color (only its variation counts), normal and relief (red: height, green:
// roughness, blue: shade), its size (m) and depth (m)
uniform sampler2D ground_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ground_size = 1.3;
uniform float ground_depth = 0.005;
uniform float ground_strength : hint_range(0.0, 3.0) = 1.3;
// The loose grains: normal and relief, their size (m)
uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grain_size = 0.42;
uniform float grain_strength : hint_range(0.0, 3.0) = 1.2;
// What players and balls leave on it (red: height, green: loose dust, blue: wear from which it shows) and
// its normal, their size (m) and depth (m)
uniform sampler2D marks : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marks_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float marks_size = 5.0;
uniform float marks_strength : hint_range(0.0, 3.0) = 1.4;
// How steep the broad dips and humps of the ground are
uniform float unevenness : hint_range(0.0, 0.5) = 0.09;
// The grooves of the drag net: how far (m) apart and how strong
uniform float groove_spacing = 0.021;
uniform float groove_strength : hint_range(0.0, 1.0) = 0.17;
// How much of the court is trodden where the players run most
uniform float wear : hint_range(0.0, 1.0) = 0.4;
uniform bool is_line = false;
// How much clay lies on the lines
uniform float line_dust : hint_range(0.0, 2.0) = 1.0;
uniform vec3 line_color : source_color = vec3(0.92, 0.85, 0.79);
uniform float relief_distance = 12.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// How much (0 to 1) players and balls come to `p`: wider than where the ground is worn through
float visited(vec2 p) {
	float along = smoothstep(9.0, 11.6, abs(p.y)) * smoothstep(17.0, 13.0, abs(p.y));
	float behind = along * smoothstep(7.5, 3.5, abs(p.x));
	float inside = smoothstep(6.5, 5.0, abs(p.x)) * smoothstep(12.5, 11.0, abs(p.y)) * 0.32;
	return max(behind, inside);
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
	// The two ends are not marked alike.
	vec2 marks_at = (p.y > 0.0 ? p : vec2(1.7, 0.6) - p) / marks_size;
	vec4 mark = texture(marks, marks_at);
	float shown = smoothstep(mark.b - 0.06, mark.b + 0.06, visited(p) * (0.25 + 0.75 * wear));
	float raised = (mark.r - 0.5) * 2.0 * shown;
	float loose = (mark.g - 0.5) * 2.0 * shown;
	float worn = smoothstep(0.25, 0.75, path * wear * 1.3 + (small - 0.5) * 0.55 + (fine - 0.5) * 0.3)
			* smoothstep(0.02, 0.15, path * wear);

	vec3 color = clay_color * (1.0 + (large - 0.5) * 0.17 + (small - 0.5) * 0.07 + (fine - 0.5) * 0.05);
	color *= mix(1.0, clamp(dot(ground, vec3(0.333)) / 0.24, 0.5, 1.6), 0.28);
	color = mix(color, damp_color, smoothstep(0.5, 0.78, large * 0.55 + (1.0 - small) * 0.45) * 0.16 * (1.0 - worn));
	float dust = clamp(worn * 0.5 + smoothstep(0.5, 0.75, fine * 0.6 + small * 0.4) * 0.12, 0.0, 1.0);
	color = mix(color, dust_color, dust);
	// A slide lays the ground below bare, a little darker, and leaves pale, loose clay.
	color = mix(color, damp_color * (0.85 + 0.3 * ground.r), clamp(-loose, 0.0, 1.0) * 0.4);
	color = mix(color, dust_color * 1.12, clamp(loose, 0.0, 1.0) * 0.75);
	color *= 1.0 + clamp(raised, -0.6, 0.6) * 0.45;
	// Grains lie lighter and darker on it.
	color *= mix(1.0, 0.6 + grains.r * 0.62 + grains_far * 0.2, 0.85);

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
	color *= 1.0 + track * 0.03 * (0.4 + small) * (1.0 - worn);

	float covered = 1.0;
	if (is_line) {
		// Clay lies on the tape in patches, more where it is trodden, and along its ragged edges.
		vec2 at = world_position.xz;
		float crumbs = texture(tone_noise, turned(at, 0.9) / 0.19).r;
		float buried = 0.1 + line_dust * ((0.25 + 0.75 * wear) * visited(at) * 0.3 + trodden(at) * wear * 0.7);
		float lying = small * 0.4 + fine * 0.35 + crumbs * 0.25 + max(loose, 0.0) * 0.2;
		covered = smoothstep(0.0, 0.1, lying - 0.72 + buried * 0.36);
		float creep = (0.003 + 0.022 * smoothstep(0.35, 0.75, fine * 0.4 + crumbs * 0.3 + grains.r * 0.3)) * (0.6 + buried);
		covered = max(covered, smoothstep(creep, creep * 0.5, -line_distance(at)));
		float veil = line_dust * (0.1 + 0.3 * smoothstep(0.3, 0.7, large * 0.3 + small * 0.4 + grains_far * 0.3) * (0.5 + buried));
		color = mix(line_color * (0.9 + grains_far * 0.1), color * 1.08, max(covered * 0.92, veil));
	}
	ALBEDO = color * COLOR.rgb;
	AO = mix(1.0, relief.b * mix(1.0, grains.b, 0.6), 0.9) * (1.0 + min(raised, 0.0) * 0.5);
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = is_line ? mix(0.7, 0.97, covered) : 0.96;
	SPECULAR = 0.15;

	vec2 bend = bend_at(ground_normal, p, ground_size, 0.0) * ground_strength * (0.6 + worn * 0.7);
	bend += bend_at(grain_normal, p, grain_size, 1.1) * grain_strength * (0.55 + dust * 0.6);
	bend += pull * vec2(1.0, -1.0) * groove * groove_strength;
	vec2 marks_bend = texture(marks_normal, marks_at).rg * 2.0 - 1.0;
	bend += (p.y > 0.0 ? marks_bend : -marks_bend) * marks_strength * shown;
	// The broad dips and humps, from the slope of the noise
	const float APART = 0.12;
	vec2 rise = vec2(
		texture(tone_noise, turned(p + vec2(APART, 0.0), 0.4) / 5.0).r - texture(tone_noise, turned(p - vec2(APART, 0.0), 0.4) / 5.0).r,
		texture(tone_noise, turned(p - vec2(0.0, APART), 0.4) / 5.0).r - texture(tone_noise, turned(p + vec2(0.0, APART), 0.4) / 5.0).r);
	bend -= rise / (2.0 * APART) * unevenness;
	bend *= is_line ? 0.25 + covered * 0.6 : 1.0;
	vec3 world_normal = normalize(vec3(bend.x, 1.0, -bend.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
}
