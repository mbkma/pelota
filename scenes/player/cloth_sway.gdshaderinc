// Loose cloth and hair swinging with the player (see ClothMotion): `sway` is how far (m, in the
// skeleton's space) the loosest part is off the body.
instance uniform vec3 sway = vec3(0.0);

// `vertex` with its looseness (0: fixed to the body, 1: swings freely) bent by the sway. Cloth pushed
// against the body stays on it, and only the side turned away billows out.
vec3 swayed(vec3 vertex, vec3 normal, float looseness) {
	vec3 offset = sway * looseness;
	return vertex + offset - normal * min(dot(offset, normal), 0.0);
}
