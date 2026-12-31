// What a player's own eyes (see PlayerEyes) see of the body they are in.

// Layer of the player's head, which only the camera at its own eyes does not see; 0 for none
uniform int head_layer = 0;
// The shirt on the trunk is gone this close (m) to the own eyes, and all there from the second distance
// on: a shoulder under the chin would cover the whole court. The arms and sleeves are always whole.
const vec2 TRUNK_FADE = vec2(0.26, 0.40);
// How far (m) from the middle of the body, in the rest pose, the trunk ends and the arm begins
const vec2 SHOULDER = vec2(0.10, 0.14);

bool in_own_eyes(uint visible_layers) {
	return head_layer != 0 && (int(visible_layers) & head_layer) == 0;
}

// Whether the pixel at `pixel` of the shirt, or the skin under it, `distance` (m) from the own eyes and
// `side` (m) off the middle of the body in the rest pose, is left out: more and more of them the closer,
// in a fine pattern
bool is_too_close(float distance, float side, vec2 pixel) {
	float on_arm = smoothstep(SHOULDER.x, SHOULDER.y, abs(side));
	float grain = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
	return max(smoothstep(TRUNK_FADE.x, TRUNK_FADE.y, distance), on_arm) <= grain;
}
