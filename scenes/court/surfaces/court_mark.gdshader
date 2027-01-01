// A mark on a clay or grass court (see CourtMarks), in the instance's color, with its relief: the
// oval a ball presses in, the grooves a sliding shoe scrapes with the clay it pushes up at the end,
// and the print of a sole with its herringbone pattern. The mark runs along -V. The instance's
// custom data: its kind (see CourtMarks.Kind) with up to 0.4 more or less for how it is twisted, a random number (0 to 1), how strong its relief is,
// and the length / width of the mark.
shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

#include "res://scenes/court/surfaces/ground_relief.gdshaderinc"

// How much lighter than the mark the loose ground is that it pushes up
uniform float loose_lightness = 0.9;
// The clay it leaves on a white line, which it cannot press in; transparent if it looks the same there
uniform vec4 line_mark_color : source_color = vec4(0.0);
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

varying flat vec4 mark;
varying flat float twist;
varying vec3 world_position;

void vertex() {
	mark = INSTANCE_CUSTOM;
	mark.x = round(mark.x);
	twist = (INSTANCE_CUSTOM.x - mark.x) / 0.4;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Height (-1 pressed in, to 1 piled up) in `.x` and how much the ground is changed in `.y`, at `p`:
// from -1 to 1 across and along the mark, forward up
vec2 ball_mark(vec2 p) {
	// A ball that skids pushes the clay ahead of it and scrapes a tail that starts shallow. One with
	// topspin digs in and throws the clay back. Sidespin sweeps the end of the mark aside.
	float skid = smoothstep(1.25, 2.3, mark.w);
	p.x = (p.x + twist * 0.3 * (p.y * p.y - 0.25)) / (1.0 - 0.18 * skid * (0.5 - 0.5 * p.y));
	float r = length(p);
	float ragged = texture(noise, p * 0.31 + mark.y).r - 0.5;
	r += ragged * 0.22;
	float dent = -smoothstep(0.78, 0.4, r) * mix(1.0, smoothstep(-0.9, 0.5, p.y), skid * 0.7);
	float streaks = texture(noise, vec2(p.x * 0.45 + mark.y, p.y * 0.04)).r - 0.5;
	dent *= 1.0 + streaks * 1.6 * skid;
	float thrown = clamp(mix(0.3 - p.y, p.y + 0.3, skid), 0.0, 1.0);
	float rim = smoothstep(0.55, 0.8, r) * smoothstep(1.0, 0.82, r) * (0.35 + 0.75 * thrown);
	return vec2(dent + rim, smoothstep(0.98, 0.7, r));
}

vec2 slide_mark(vec2 p) {
	float along = p.y * 0.5 + 0.5;
	float ragged = texture(noise, vec2(p.x * 0.35, p.y * 0.05) + mark.y).r;
	// The sole scrapes a few soft grooves, which waver and break off.
	float streaks = texture(noise, vec2(p.x * 0.3 + mark.y, along * 0.11)).r;
	float width = 0.72 + 0.2 * ragged;
	float inside = smoothstep(width, width - 0.22, abs(p.x));
	float start = smoothstep(0.0, 0.55, along + (streaks - 0.5) * 0.7);
	// The shoe's round toe pushes the end.
	float toe = along + p.x * p.x * 0.07 + (ragged - 0.5) * 0.06;
	float end = smoothstep(0.97, 0.9, toe);
	float ridge = smoothstep(width - 0.25, width, abs(p.x)) * smoothstep(1.0, width, abs(p.x)) * start * end;
	float pile = smoothstep(0.82, 0.9, toe) * smoothstep(0.99, 0.92, toe) * smoothstep(1.0, 0.7, abs(p.x));
	float height = -inside * start * (0.7 + streaks * 0.6) * end + ridge * 0.6 + pile * 1.1;
	return vec2(height, max(inside * start * end * (0.55 + streaks * 0.5), max(ridge, pile) * 0.6));
}

vec2 shoe_print(vec2 p) {
	// The ball of the foot and the heel, with the waist between them
	float width = mix(0.62, 0.92, smoothstep(-0.2, 0.45, p.y)) - 0.16 * exp(-pow((p.y + 0.12) / 0.22, 2.0));
	float sole = max(abs(p.x) / width, abs(p.y));
	sole = max(sole, length(vec2(p.x / width, max(abs(p.y) - 0.62, 0.0) / 0.38)));
	float inside = smoothstep(1.0, 0.86, sole);
	float tread = sin((p.y * 13.0 + abs(fract(p.x * 1.5) - 0.5) * 9.0));
	float faded = texture(noise, p * 0.13 + mark.y).r;
	float strength = inside * smoothstep(0.3, 0.6, faded);
	return vec2(-strength * (0.45 + 0.45 * tread), strength * (0.5 + 0.5 * tread));
}

vec2 relief(vec2 p) {
	if (mark.x < 0.5) {
		return ball_mark(p);
	}
	return mark.x < 1.5 ? slide_mark(p) : shoe_print(p);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	vec2 here = relief(p);
	// Pressed ground is smooth and dark, what is pushed up is loose and light.
	ALBEDO = COLOR.rgb * (1.0 + clamp(here.x, 0.0, 1.0) * loose_lightness);
	ALPHA = clamp(COLOR.a * here.y, 0.0, 1.0);
	float on_tape = line_mark_color.a > 0.0 ? on_line(world_position.xz, 0.003) : 0.0;
	ALBEDO = mix(ALBEDO, line_mark_color.rgb, on_tape);
	ALPHA *= mix(1.0, line_mark_color.a, on_tape);
	if (mark.x < 0.5) {
		// Close up it is grains that were crushed or stuck to the tape.
		float grit = texture(noise, world_position.xz * 9.0).r * 0.5 + texture(noise, world_position.zx * 23.0).r * 0.5;
		ALBEDO *= 0.7 + grit * 0.6;
		ALPHA *= mix(1.0, 0.35 + 0.9 * smoothstep(0.35, 0.6, grit), on_tape);
		ALPHA = min(ALPHA, mix(1.0, 0.75, on_tape));
	}
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
	const float STEP = 0.05;
	vec2 slope = vec2(relief(p + vec2(STEP, 0.0)).x - here.x, relief(p + vec2(0.0, STEP)).x - here.x) / STEP;
	slope.y /= max(mark.w, 1.0);
	// From afar the relief is smaller than a pixel.
	slope *= mark.z * (1.0 - 0.95 * on_tape) * (1.0 - smoothstep(0.15, 0.6, fwidth(p.x)));
	// The mark's axes on the court: across is the model's x, forward its -z.
	vec3 across = normalize((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	vec3 forward = normalize((MODEL_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	vec3 world_normal = normalize(vec3(0.0, 1.0, 0.0) - across * slope.x - forward * slope.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
}
