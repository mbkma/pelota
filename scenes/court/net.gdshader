// The net's mesh: black cords in a square grid, see-through between them. UV is the position on
// the net in meters. Below the tape the net is doubled, as the
// tournament nets are. The cords are averaged over each pixel, so the net neither shimmers nor
// shows stripes from far away.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform vec3 cord_color : source_color = vec3(0.03, 0.03, 0.035);
// Size of a mesh square and thickness of a cord (m)
uniform float cell = 0.045;
uniform float cord = 0.003;
// How far (m) below the cord the net is doubled, the cord's height (m) in the middle and at the
// posts, how far (m) those are from the middle (see Ball.net_height), and how far the second net is off the first
uniform float doubled_depth = 0.34;
uniform vec3 cord_line = vec3(0.914, 1.07, 5.029);
uniform vec2 doubled_offset = vec2(0.009, 0.007);
// How far (m) below the cord the net casts a shadow
uniform float shadow_depth = 0.09;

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

// How much of a pixel `width` squares wide at `at` (in squares) the cords cover, across x and y.
vec2 cords(vec2 at, vec2 width) {
	float thickness = cord / cell;
	// The cords covered up to a position: whole ones and the part of the last
	vec2 from = at - width * 0.5 + thickness * 0.5;
	vec2 to = at + width * 0.5 + thickness * 0.5;
	vec2 covered = (floor(to) * thickness + min(fract(to), thickness))
		- (floor(from) * thickness + min(fract(from), thickness));
	return clamp(covered / width, 0.0, 1.0);
}

void fragment() {
	float top = mix(cord_line.x, cord_line.y, abs(UV.x) / cord_line.z);
	// The cords are finer than the shadow map: only the dense part right below the tape casts a shadow,
	// together with it, so that their line on the court has no gaps
	if (IN_SHADOW_PASS && top - UV.y > shadow_depth) {
		discard;
	}
	vec2 width = max(fwidth(UV / cell), vec2(1e-4));
	vec2 single = cords(UV / cell, width);
	float open = (1.0 - single.x) * (1.0 - single.y);
	if (top - UV.y < doubled_depth) {
		vec2 second = cords((UV + doubled_offset) / cell, width);
		open *= (1.0 - second.x) * (1.0 - second.y);
	}
	// The knots catch a little light
	vec2 to_knot = (fract(UV / cell + 0.5) - 0.5) * cell;
	float knot = smoothstep(cord * 1.3, cord * 0.6, length(to_knot));
	ALPHA = IN_SHADOW_PASS ? 1.0 : max(1.0 - open, knot * (1.0 - smoothstep(0.1, 0.4, max(width.x, width.y))));
	ALBEDO = cord_color * (1.0 + knot * 0.8);
	ROUGHNESS = 0.8;
}
