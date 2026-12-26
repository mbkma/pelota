// The net's mesh: black cords in a square grid, see-through between them. UV is the position on
// the net in meters. Where the cords get finer than a pixel the net fades to its average
// density, so it does not shimmer from far away.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform vec3 cord_color : source_color = vec3(0.03, 0.03, 0.035);
// Size of a mesh square and thickness of a cord (m)
uniform float cell = 0.045;
uniform float cord = 0.003;

// The net giving where a ball struck it (see Court.shake_net): where on the net (m, as UV), how far (m,
// toward +z) it is pushed, and the seconds since
uniform vec2 strike_point = vec2(0.0, 0.5);
uniform float strike_push = 0.0;
uniform float strike_age = 100.0;
// Width (m) of the bulge at first, how fast (m/s) it spreads, how often (1/s) the net swings back and
// how fast it comes to rest (1/s)
uniform float bulge_width = 0.32;
uniform float bulge_spread = 1.6;
uniform float swing_rate = 3.2;
uniform float swing_damping = 3.6;

void vertex() {
	float push_in = smoothstep(0.0, 0.05, strike_age);
	float swing = push_in * cos(max(strike_age - 0.05, 0.0) * swing_rate * TAU) * exp(-strike_age * swing_damping);
	float width = bulge_width + bulge_spread * min(strike_age, 0.8);
	vec2 off = (UV - strike_point) / vec2(width, max(width * 0.6, 0.3));
	// The cord above and the band at the foot hold the net.
	float free = clamp(UV.y / 0.25, 0.0, 1.0) * clamp((0.97 - UV.y) / 0.2, 0.0, 1.0);
	VERTEX.z += strike_push * swing * exp(-dot(off, off)) * free;
}

void fragment() {
	vec2 grid = UV / cell;
	vec2 width = fwidth(grid);
	// Distance to the nearest cord, in pixels
	vec2 to_cord = abs(fract(grid - 0.5) - 0.5) / max(width, vec2(1e-4));
	float thickness = cord / cell;
	float line = 1.0 - clamp(min(to_cord.x, to_cord.y) - thickness / max(width.x, 1e-4) * 0.5, 0.0, 1.0);
	float density = 1.0 - (1.0 - thickness) * (1.0 - thickness);
	ALPHA = mix(line, density * 1.4, smoothstep(0.25, 0.8, max(width.x, width.y)));
	ALBEDO = cord_color;
	ROUGHNESS = 0.8;
}
