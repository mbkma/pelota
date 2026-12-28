// The blades of a lawn that stand up near the camera (see GrassBlades): a stack of sheets a little
// above each other, each cut to the cross sections of the blades at its height, so the blades show
// as volume from the side. A sheet's height is in its vertex color's red (0 to 1). They have the
// colors of the lawn below (see grass_court.gdshader), are missing where it is worn off, and are
// white on the lines.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

#include "res://scenes/court/surfaces/ground_relief.gdshaderinc"

uniform vec3 light_color : source_color = vec3(0.33, 0.47, 0.17);
uniform vec3 dark_color : source_color = vec3(0.245, 0.385, 0.125);
uniform vec3 line_color : source_color = vec3(0.92, 0.92, 0.88);
uniform float stripe_width = 1.37;
uniform sampler2D tone_noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wear : hint_range(0.0, 1.0) = 0.5;
// Height (m) of the lawn, and the size (m) of the cell a blade grows in
uniform float blade_height = 0.013;
uniform float cell = 0.0052;
// The field the lawn covers: smallest and largest x and z
uniform vec4 field = vec4(-12.4, -20.4, 10.9, 20.4);
// Radius (m) of the patch around the camera's target
uniform float patch_radius = 7.0;

varying vec3 world_position;
varying float level;

void vertex() {
	level = COLOR.r;
	VERTEX.y = level * blade_height + 0.002;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 random(vec2 at) {
	vec3 q = fract(vec3(at.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

void fragment() {
	vec2 ground = world_position.xz;
	if (ground.x < field.x || ground.y < field.y || ground.x > field.z || ground.y > field.w) {
		discard;
	}
	float footprint = max(length(dFdx(ground)), length(dFdy(ground)));
	float shown = 1.0 - smoothstep(cell * 0.35, cell * 1.1, footprint);
	shown *= 1.0 - smoothstep(patch_radius * 0.6, patch_radius, distance(ground, NODE_POSITION_WORLD.xz));
	float small = texture(tone_noise, turned(ground, 0.71) / 1.3).r;
	float fine = texture(tone_noise, turned(ground, 1.9) / 0.31).r;
	float path = trodden(ground);
	shown *= 1.0 - smoothstep(0.3, 0.55, path * wear * 1.25 + (small - 0.5) * 0.7 + (fine - 0.5) * 0.45);
	float across = ground.x / stripe_width;
	float stripe = step(0.0, sin(across * PI));
	// The blades lean with the mower and each its own way.
	// They grow in cells whose rows are turned and shifted, so that no grid shows.
	vec2 at = turned(ground, 0.61) / cell;
	float row = floor(at.y);
	at.x += random(vec2(row, 5.0)).x * 7.0;
	vec2 chance = random(vec2(floor(at.x), row));
	vec2 lean = (chance - 0.5) * 1.1 + turned(vec2(0.0, stripe * 0.7 - 0.35), 0.61);
	vec2 local = fract(at) - 0.5 - (chance.yx - 0.5) * 0.35 - lean * level * 0.45;
	// Toward where they are not drawn they thin out one by one.
	float tall = (0.5 + 0.5 * chance.x) * step(random(vec2(row, floor(at.x) + 31.0)).x, shown * 1.02 - 0.01);
	float width = 0.46 * (1.0 - level / max(tall, 0.01));
	if (level > tall || abs(local.x * 0.8 + local.y * (chance.y - 0.5)) > width * 0.6 || abs(local.y) > width) {
		discard;
	}
	vec3 color = mix(dark_color, light_color, stripe) * (0.75 + chance.y * 0.6);
	color = mix(color, color * vec3(1.35, 1.12, 0.8), step(0.86, chance.x + path * 0.2));
	color = mix(color, line_color, on_line(ground, 0.004) * 0.85);
	// Light falls in from above.
	ALBEDO = color * mix(0.62, 1.35, level);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(lean.x * 0.5, 1.0, lean.y * 0.5)), 0.0)).xyz);
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
	BACKLIGHT = color * 0.25;
}
