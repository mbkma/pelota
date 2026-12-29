shader_type canvas_item;
// A picture as a newspaper prints it: black dots of different sizes on paper.

uniform vec4 ink : source_color = vec4(0.141, 0.102, 0.188, 1.0);
uniform vec4 paper : source_color = vec4(0.93, 0.89, 0.79, 1.0);
// Dots along the picture
uniform float dots = 58.0;
// How much of the picture shows without the dots
uniform float smoothness : hint_range(0.0, 1.0) = 0.6;

void fragment() {
	vec4 picture = texture(TEXTURE, UV);
	// Emblems are white on nothing
	float light = mix(0.3, dot(picture.rgb, vec3(0.299, 0.587, 0.114)), picture.a);
	vec2 cell = fract(mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * UV * dots) - 0.5;
	float dot_edge = sqrt(1.0 - light) * 0.75;
	float printed = 1.0 - smoothstep(dot_edge - 0.12, dot_edge + 0.12, length(cell));
	COLOR = vec4(mix(paper.rgb, ink.rgb, mix(printed, 1.0 - light, smoothness)), 1.0);
}
