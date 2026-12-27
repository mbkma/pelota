// A lawn court: the stripes of the mower along the court, blades that show as a fine grain, and
// the brown earth where two weeks of play have worn the grass off: behind and on the baselines, and
// a little where the serve and volley players run in. Placed by the world position like the hard
// court (see hard_court.gdshader), so that it runs on from the court to the surround. Flat surfaces
// only.
shader_type spatial;

uniform vec3 light_color : source_color = vec3(0.33, 0.47, 0.17);
uniform vec3 dark_color : source_color = vec3(0.245, 0.385, 0.125);
uniform vec3 earth_color : source_color = vec3(0.56, 0.46, 0.29);
// Width (m) of a mown stripe
uniform float stripe_width = 1.37;
// Seamless noise (0 to 1), and the normal map that stands in for the blades with its size (m)
uniform sampler2D tone_noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D blade_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float blade_size = 0.22;
uniform float blade_strength : hint_range(0.0, 2.0) = 0.9;
// How much of the grass is worn off at the baselines
uniform float wear : hint_range(0.0, 1.0) = 0.7;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 turned(vec2 p, float angle) {
	return mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * p;
}

void fragment() {
	vec2 p = world_position.xz;
	float large = texture(tone_noise, p / 9.0).r;
	float small = texture(tone_noise, turned(p, 0.71) / 1.3).r;
	float fine = texture(tone_noise, turned(p, 1.9) / 0.31).r;

	// Neighboring stripes are mown in opposite directions.
	float across = p.x / stripe_width;
	float edge = fwidth(across) + 0.03;
	float stripe = smoothstep(-edge, edge, sin(across * PI) / PI);
	vec3 grass = mix(dark_color, light_color, stripe);
	grass *= 1.0 + (large - 0.5) * 0.3 + (small - 0.5) * 0.3 + (fine - 0.5) * 0.45;

	float baseline = exp(-pow((abs(p.y) - 12.15) / 0.75, 2.0)) * exp(-pow(p.x / 3.4, 4.0));
	float run_in = exp(-pow(p.x / 1.1, 2.0)) * smoothstep(12.0, 9.5, abs(p.y))
			* smoothstep(4.0, 9.0, abs(p.y)) * 0.35;
	float worn = max(baseline, run_in) * wear;
	// The grass goes in tufts, not evenly.
	worn = smoothstep(0.25, 0.75, worn + (small - 0.5) * 0.5 + (fine - 0.5) * 0.5 - 0.02) * step(0.02, worn);
	vec3 earth = earth_color * (0.85 + small * 0.3);
	ALBEDO = mix(grass, earth, worn * 0.85) * COLOR.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;

	vec2 bend = texture(blade_normal, p / blade_size).rg * 2.0 - 1.0;
	bend += turned(texture(blade_normal, turned(p, 0.71) / (blade_size * 0.63)).rg * 2.0 - 1.0, -0.71);
	bend *= 0.5 * blade_strength * (1.0 - worn * 0.5);
	vec3 world_normal = normalize(vec3(bend.x, 1.0, -bend.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
}
