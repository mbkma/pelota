// What a match does to the players' clothes and skin (see Model.exert_after_match_time): sweat soaks
// through the cloth in patches that spread, and the dirt of the court sticks to shoes, socks, shins
// and where the hands wipe it. Positions on the clothes are those of the body in its rest pose
// (meters, y up, the front facing +z), so the patches stay on the cloth as the player moves.

float exertion_hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Soft noise (0 to 1) at `p`
float exertion_noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(exertion_hash(cell), exertion_hash(cell + vec3(1, 0, 0)), f.x),
			mix(exertion_hash(cell + vec3(0, 1, 0)), exertion_hash(cell + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(exertion_hash(cell + vec3(0, 0, 1)), exertion_hash(cell + vec3(1, 0, 1)), f.x),
			mix(exertion_hash(cell + vec3(0, 1, 1)), exertion_hash(cell + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

float blotches(vec3 p) {
	return exertion_noise(p) * 0.6 + exertion_noise(p * 2.7) * 0.28 + exertion_noise(p * 7.1) * 0.12;
}

// 1 in the middle of an ellipsoid patch around `center`, falling to 0 at `radius` and below 0 beyond
float sweat_patch(vec3 position, vec3 center, vec3 radius) {
	return 1.0 - length((position - center) / radius);
}

// How wet (0 to 1) a shirt is at `position` with `sweat` (0 to 1): first the chest, the back along the
// spine, the collar and under the arms, then the patches run together.
float soaked_shirt(vec3 position, float sweat) {
	vec3 mirrored = vec3(abs(position.x), position.yz);
	float patches = max(
		max(sweat_patch(position, vec3(0.0, 1.4, 0.14), vec3(0.15, 0.2, 0.15)),
			sweat_patch(position, vec3(0.0, 1.33, -0.12), vec3(0.14, 0.28, 0.14))),
		max(sweat_patch(position, vec3(0.0, 1.57, 0.03), vec3(0.17, 0.06, 0.2)),
			sweat_patch(mirrored, vec3(0.17, 1.29, 0.03), vec3(0.085, 0.17, 0.14)))
	);
	float edge = (blotches(position * vec3(16.0, 9.0, 16.0)) - 0.5) * 0.7;
	float reach = mix(0.95, -0.75, sqrt(sweat));
	return smoothstep(reach, reach + 0.22, patches + edge) * smoothstep(0.0, 0.12, sweat);
}

// How wet shorts are: from the waistband down
float soaked_shorts(vec3 position, float sweat) {
	float edge = (blotches(position * vec3(14.0, 8.0, 14.0)) - 0.5) * 0.16;
	float reach = mix(1.02, 0.84, sweat);
	return smoothstep(reach, reach + 0.05, position.y + edge) * smoothstep(0.1, 0.4, sweat);
}

// Dirt where `amount` (0 to 1) says it sticks most: with `dirt` (0 to 1) it covers more and gets denser
float dirty_where(float amount, float dirt) {
	float edge = mix(0.86, 0.38, dirt);
	return smoothstep(edge, edge + 0.22, amount) * smoothstep(0.0, 0.35, dirt);
}

// How dirty (0 to 1) something is that is `height` (m) above the court in the rest pose: splashes
// from the shoes up to the shins
float splashed(float height, vec3 p, float dirt) {
	float reach = clamp(1.0 - height / 0.5, 0.0, 1.0) * step(0.001, height);
	return dirty_where(reach * 0.88 + (blotches(p) - 0.5) * 1.1, dirt) * smoothstep(0.0, 0.15, reach);
}

// Where hands and the towel leave dirt on shirt and shorts, and a slide on the hip
float smeared(vec3 position, float dirt) {
	float hips = sweat_patch(vec3(abs(position.x), position.yz), vec3(0.17, 0.88, 0.03), vec3(0.1, 0.17, 0.15));
	float seat = sweat_patch(position, vec3(0.07, 0.84, -0.14), vec3(0.12, 0.12, 0.1)) * 0.8;
	float belly = sweat_patch(position, vec3(-0.08, 1.12, 0.12), vec3(0.11, 0.09, 0.12)) * 0.75;
	float hem = smoothstep(0.78, 0.6, position.y) * 0.7;
	float where = max(max(hips, seat), max(belly, hem));
	return dirty_where(max(where, 0.0) * 0.75 + blotches(position * vec3(24.0, 13.0, 24.0)) * 0.55, dirt) * 0.85;
}
