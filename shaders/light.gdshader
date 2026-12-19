shader_type canvas_item;
render_mode blend_add, unshaded;
void fragment() {
	float d = length(UV);
	float f = max(0.0, 1.0 - d * d);
	COLOR = vec4(COLOR.rgb * f * f * (0.35 + 0.65 * f), 1.0);
}
