// Motion blur of something fast (see MotionStreak): a ribbon with its
// color and how much of it is left in the vertex colors.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert_wrap;

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
	ROUGHNESS = 1.0;
	// Lit as from above, from whichever side it is seen
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
