shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 u = c.a > 0.0 ? c.rgb / c.a : vec3(0.0);
	u = mix(pow((u + 0.055) / 1.055, vec3(2.4)), u / 12.92, lessThan(u, vec3(0.04045)));
	COLOR = vec4(u * c.a, c.a);
}
