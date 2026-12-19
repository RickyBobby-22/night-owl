shader_type canvas_item;
// Object sprites carry a second atlas of light they give off. Emission is stored above 2.0 so the
// composite pass can tell a lit sign from a white wall.
uniform sampler2D emi : source_color, filter_nearest;
uniform float glow = 1.0;
uniform float flat_white = 0.0;
void fragment() {
	vec4 a = texture(TEXTURE, UV);
	vec4 e = texture(emi, UV);
	vec3 c = a.rgb * COLOR.rgb / max(a.rgb, vec3(0.0001)) ;
	c = mix(a.rgb, vec3(1.0), flat_white);
	if (e.a > 0.4) {
		c = glow > 0.05 ? vec3(2.0) + e.rgb * glow : e.rgb * 0.22;
		a.a = max(a.a, e.a);
	}
	COLOR = vec4(c, a.a * COLOR.a);
}
