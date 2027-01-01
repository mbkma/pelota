// What the shaders of the grass and the clay court share: textures laid out by the world position
// (x, z), read twice, turned and scaled differently, so that they do not show repeating; their
// relief seen from the side (parallax); and the lines of the court. Flat, level surfaces only.

vec2 turned(vec2 p, float angle) {
	return mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * p;
}

// The normal map `map` read at `p` / `size`, as the bend (x, z) of the up axis
vec2 bend_at(sampler2D map, vec2 p, float size, float angle) {
	return turned(texture(map, turned(p, angle) / size).rg * 2.0 - 1.0, -angle);
}

// Where a look along `view` (world, from the camera) at the ground at `p` meets the relief in the red
// channel of `relief`, `depth` (m) deep, its tiles `size` (m) big
vec2 relief_hit(sampler2D relief, vec2 p, vec3 view, float size, float depth, int steps) {
	vec2 slide = view.xz / max(-view.y, 0.12) * depth;
	float layer = 1.0 / float(steps);
	float level = 1.0;
	float height = texture(relief, p / size).r;
	float before = height;
	for (int i = 0; i < steps && height < level; i++) {
		before = height - level;
		level -= layer;
		p += slide * layer;
		height = textureLod(relief, p / size, 0.0).r;
	}
	float after = height - level;
	float back = (level < 1.0 && after - before > 0.0001) ? clamp(after / (after - before), 0.0, 1.0) : 0.0;
	return p - slide * layer * back;
}

// How far (m) `p` (x, z) is from the nearest edge of the court's lines, negative on a line
float line_distance(vec2 p) {
	vec2 a = abs(p);
	float side = min(abs(a.x - 5.46), abs(a.x - 4.09)) - 0.025;
	side = max(side, a.y - 11.885);
	float base = max(abs(a.y - 11.835) - 0.05, a.x - 5.485);
	float service = max(abs(a.y - 6.375) - 0.025, a.x - 4.115);
	float center = max(a.x - 0.025, a.y - 6.4);
	float mark = max(a.x - 0.025, abs(a.y - 11.785) - 0.1);
	return min(min(side, base), min(min(service, center), mark));
}

// How much `p` (x, z) lies on a line of the court (0 to 1), the lines `soft` (m) soft at the edges
float on_line(vec2 p, float soft) {
	return 1.0 - smoothstep(-soft, soft, line_distance(p));
}

// How much the players run where `p` (x, z) is: behind and on the baselines, most in the middle,
// and some where they come in behind the serve
float trodden(vec2 p) {
	float baseline = exp(-pow((abs(p.y) - 12.35) / 0.85, 2.0)) * exp(-pow(p.x / 3.6, 4.0));
	float run_in = exp(-pow(p.x / 1.2, 2.0)) * smoothstep(12.0, 9.5, abs(p.y))
			* smoothstep(4.0, 9.0, abs(p.y)) * 0.4;
	return max(baseline, run_in);
}
