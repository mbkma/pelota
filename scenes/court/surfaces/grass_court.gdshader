// A lawn court: short, dense grass with the stripes of the mower along the court, and the dusty
// earth where the play has worn the grass off, more and more during a match (see Court.wear_down).
// Close up the lawn has depth: its relief shifts with the view, the blades shade each other, and
// single blades stand up from it (see GrassBlades). Neighboring stripes lean away from each other,
// so which ones look lighter depends on where the light and the camera are. Placed by the world
// position, so that it runs on from the court to the surround.
shader_type spatial;

#include "res://scenes/court/surfaces/ground_relief.gdshaderinc"

uniform vec3 light_color : source_color = vec3(0.33, 0.47, 0.17);
uniform vec3 dark_color : source_color = vec3(0.245, 0.385, 0.125);
// Width (m) of a mown stripe, and how far (0 to 1) its blades lean
uniform float stripe_width = 1.37;
uniform float stripe_lean : hint_range(0.0, 0.5) = 0.16;
uniform sampler2D tone_noise : filter_linear_mipmap_anisotropic, repeat_enable;
// The lawn: color, normal and relief (red: height, green: roughness, blue: shade), its size (m)
// and depth (m)
uniform sampler2D lawn_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lawn_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lawn_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lawn_size = 1.1;
uniform float lawn_depth = 0.012;
uniform float lawn_strength : hint_range(0.0, 3.0) = 1.3;
// The worn earth, the same
uniform sampler2D earth_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 earth_tint : source_color = vec3(1.0, 0.9, 0.72);
uniform float earth_size = 1.6;
// How much of the grass is worn off where it is trodden most
uniform float wear : hint_range(0.0, 1.0) = 0.5;
// Whether this is a painted line
uniform bool is_line = false;
uniform vec3 line_color : source_color = vec3(0.92, 0.92, 0.88);
// Distance (m) up to which the relief shifts with the view
uniform float relief_distance = 14.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	vec3 view = normalize(world_position - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(relief_distance * 0.6, relief_distance, distance(world_position, CAMERA_POSITION_WORLD));
	if (near > 0.0) {
		p = relief_hit(lawn_relief, p, view, lawn_size, lawn_depth * near, 10);
	}
	float large = texture(tone_noise, p / 9.0).r;
	float small = texture(tone_noise, turned(p, 0.71) / 1.3).r;
	float fine = texture(tone_noise, turned(p, 1.9) / 0.31).r;

	vec3 blades = mix(texture(lawn_color, p / lawn_size).rgb,
			texture(lawn_color, turned(p, 0.9) / (lawn_size * 1.37)).rgb, 0.4);
	vec3 relief = texture(lawn_relief, p / lawn_size).rgb;

	// Neighboring stripes are mown in opposite directions.
	float across = p.x / stripe_width;
	float edge = fwidth(across) + 0.04 + (small - 0.5) * 0.04;
	float stripe = smoothstep(-edge, edge, sin(across * PI) / PI);
	vec3 grass = mix(dark_color, light_color, stripe);
	// The photographed blades vary the stripes' color around its mean.
	float blade = dot(blades, vec3(0.3, 0.59, 0.11)) / 0.135;
	grass *= mix(vec3(1.0), clamp(blades / vec3(0.105, 0.17, 0.028), 0.3, 2.2), 0.35);
	grass *= mix(1.0, clamp(blade, 0.35, 1.9), 0.55) * mix(0.72, 1.06, relief.r);
	grass *= 1.0 + (large - 0.5) * 0.3 + (small - 0.5) * 0.22;
	// Dry tufts, more of them where it is trodden
	float path = trodden(p);
	grass = mix(grass, grass * vec3(1.35, 1.12, 0.8), smoothstep(0.52, 0.72, small * 0.6 + fine * 0.4 + path * 0.25));

	// The grass goes in tufts, the highest blades last.
	float worn = path * wear * 1.25;
	worn = smoothstep(0.35, 0.62, worn + (small - 0.5) * 0.7 + (fine - 0.5) * 0.45 - (relief.r - 0.5) * 0.35)
			* smoothstep(0.02, 0.2, worn);
	vec3 earth = texture(earth_color, turned(p, 0.4) / earth_size).rgb * earth_tint * 1.9;
	earth = mix(earth, vec3(dot(earth, vec3(0.33))) * vec3(1.12, 1.0, 0.8), 0.35) * (0.85 + small * 0.35);
	vec3 color = mix(grass, earth, worn * 0.92);
	float shade = mix(relief.b, 1.0, worn * 0.6);
	if (is_line) {
		// Chalk on the blades; it wears off with them
		float chalk = smoothstep(0.1, 0.45, relief.r + 0.25 - worn * 0.35 + (fine - 0.5) * 0.3);
		color = mix(color, line_color * mix(0.78, 1.0, relief.r), chalk);
	}
	ALBEDO = color * COLOR.rgb;
	AO = mix(1.0, shade, 0.8);
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(0.82, 0.97, worn);
	SPECULAR = mix(0.3, 0.12, worn);

	vec2 bend = bend_at(lawn_normal, p, lawn_size, 0.0) + bend_at(lawn_normal, p, lawn_size * 1.37, 0.9) * 0.5;
	bend *= lawn_strength;
	bend = mix(bend, bend_at(earth_normal, p, earth_size, 0.4) * 1.1, worn);
	bend.y += (stripe * 2.0 - 1.0) * stripe_lean * (1.0 - worn);
	vec3 world_normal = normalize(vec3(bend.x, 1.0, -bend.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
}
