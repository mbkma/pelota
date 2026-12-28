// A mark on a clay or grass court (see CourtMarks), in the instance's color, with its relief: the
// oval a ball presses in, the grooves a sliding shoe scrapes with the clay it pushes up at the end,
// and the print of a sole with its herringbone pattern. The mark runs along -V. The instance's
// custom data: its kind (see CourtMarks.Kind), a random number (0 to 1), how strong its relief is,
// and the length / width of the mark.
shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

varying flat vec4 mark;

void vertex() {
	mark = INSTANCE_CUSTOM;
}

// Height (-1 pressed in, to 1 piled up) in `.x` and how much the ground is changed in `.y`, at `p`:
// from -1 to 1 across and along the mark, forward up
vec2 ball_mark(vec2 p) {
	float r = length(p);
	float ragged = texture(noise, p * 0.31 + mark.y).r - 0.5;
	r += ragged * 0.22;
	float dent = -smoothstep(0.78, 0.4, r);
	float rim = smoothstep(0.55, 0.8, r) * smoothstep(1.0, 0.82, r) * (0.4 + 0.6 * clamp(p.y + 0.3, 0.0, 1.0));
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
	ALBEDO = COLOR.rgb * (1.0 + clamp(here.x, 0.0, 1.0) * 0.9);
	ALPHA = clamp(COLOR.a * here.y, 0.0, 1.0);
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
	const float STEP = 0.05;
	vec2 slope = vec2(relief(p + vec2(STEP, 0.0)).x - here.x, relief(p + vec2(0.0, STEP)).x - here.x) / STEP;
	slope.y /= max(mark.w, 1.0);
	// From afar the relief is smaller than a pixel.
	slope *= mark.z * (1.0 - smoothstep(0.15, 0.6, fwidth(p.x)));
	// The mark's axes on the court: across is the model's x, forward its -z.
	vec3 across = normalize((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	vec3 forward = normalize((MODEL_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	vec3 world_normal = normalize(vec3(0.0, 1.0, 0.0) - across * slope.x - forward * slope.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
}
