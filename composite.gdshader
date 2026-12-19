shader_type canvas_item;
// Atmospheric 2.5D pixel-art composite:
//   albedo * smooth dithered light + soft bloom + dynamic wet-asphalt vertical reflections + subtle vignette.
uniform sampler2D light_tex : filter_linear;
uniform sampler2D emit_tex : filter_linear;
uniform sampler2D wet_tex : filter_nearest;
uniform vec2 world_uv_origin = vec2(0.0);
uniform vec2 world_uv_size = vec2(0.4444, 0.3947);
uniform float time = 0.0;
uniform float wetness = 1.0;

void fragment() {
	vec2 px = vec2(1.0 / 640.0, 1.0 / 360.0);
	vec3 albedo = texture(TEXTURE, UV).rgb;
	vec3 light = texture(light_tex, UV).rgb * 2.0;
	vec3 emit = texture(emit_tex, UV).rgb;

	// Subtle ordered dither on light so smooth gradients retain a tactile pixel-art grain (no ugly bullseye rings).
	vec2 p = floor(UV / px);
	float bayer = mod(p.x * 3.0 + p.y * 5.0, 4.0) / 4.0 - 0.5;
	light = max(light + bayer * 0.025, vec3(0.08));

	// Soft 2-ring bloom around emissive lights (neon, lamps, coolers, headlights, sirens, muzzle flash).
	vec3 bloom = vec3(0.0);
	bloom += texture(emit_tex, UV + vec2( 2.0,  0.0) * px).rgb;
	bloom += texture(emit_tex, UV + vec2(-2.0,  0.0) * px).rgb;
	bloom += texture(emit_tex, UV + vec2( 0.0,  2.0) * px).rgb;
	bloom += texture(emit_tex, UV + vec2( 0.0, -2.0) * px).rgb;
	bloom += texture(emit_tex, UV + vec2( 5.0,  3.0) * px).rgb * 0.6;
	bloom += texture(emit_tex, UV + vec2(-5.0,  3.0) * px).rgb * 0.6;
	bloom += texture(emit_tex, UV + vec2( 5.0, -3.0) * px).rgb * 0.6;
	bloom += texture(emit_tex, UV + vec2(-5.0, -3.0) * px).rgb * 0.6;
	bloom += texture(emit_tex, UV + vec2( 9.0,  0.0) * px).rgb * 0.35;
	bloom += texture(emit_tex, UV + vec2(-9.0,  0.0) * px).rgb * 0.35;
	bloom += texture(emit_tex, UV + vec2( 0.0,  9.0) * px).rgb * 0.35;
	bloom += texture(emit_tex, UV + vec2( 0.0, -9.0) * px).rgb * 0.35;
	bloom *= 0.14;

	// Dynamic wet-asphalt & puddle vertical reflections (pixel.png style shimmering neon/lamp streaks).
	vec2 wuv = world_uv_origin + UV * world_uv_size;
	float wet = texture(wet_tex, clamp(wuv, vec2(0.0), vec2(1.0))).r * wetness;
	vec3 refl = vec3(0.0);
	if (wet > 0.08) {
		float row = floor(UV.y * 360.0);
		float rip1 = floor(sin(row * 0.85 + time * 4.2 + p.x * 0.04) * 2.5) * px.x;
		float rip2 = floor(cos(row * 1.45 - time * 3.1 + p.x * 0.07) * 3.5) * px.x;
		float shimmer = 0.65 + 0.35 * sin(row * 2.1 + time * 6.0);
		// Sample emissive lights above this wet pixel to mirror them vertically downward.
		refl += texture(emit_tex, UV + vec2(rip1, -8.0 * px.y)).rgb * 0.56;
		refl += texture(emit_tex, UV + vec2(rip2, -16.0 * px.y)).rgb * 0.48;
		refl += texture(emit_tex, UV + vec2(-rip1, -26.0 * px.y)).rgb * 0.38;
		refl += texture(emit_tex, UV + vec2(rip2, -38.0 * px.y)).rgb * 0.28;
		refl += texture(emit_tex, UV + vec2(rip1, -52.0 * px.y)).rgb * 0.20;
		refl += texture(emit_tex, UV + vec2(-rip2, -68.0 * px.y)).rgb * 0.14;
		// Crisp horizontal broken streak mask so reflections look like pixel-art ripples on wet tarmac.
		float broken = step(0.16, fract(sin(row * 12.9898 + floor(p.x * 0.22) * 78.233) * 43758.5453));
		refl *= wet * shimmer * (0.42 + 0.58 * broken);
	}

	vec3 col = albedo * light + emit + bloom + refl;

	// Subtle soft-clip rolloff so bright highlights stay vivid without harsh clipping.
	col = col / (1.0 + col * 0.12) * 1.12;

	// Gentle cinematic vignette.
	vec2 v = UV * 2.0 - 1.0;
	float vig = 1.0 - dot(v, v) * 0.12;
	COLOR = vec4(clamp(col * vig, vec3(0.0), vec3(1.0)), 1.0);
}
