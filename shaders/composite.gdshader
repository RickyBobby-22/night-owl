shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world_t : filter_nearest, repeat_disable;
uniform sampler2D light_t : filter_linear, repeat_disable;
uniform sampler2D vision_t : filter_linear, repeat_disable;
uniform sampler2D wet_t : filter_nearest, repeat_disable;
uniform vec2 size = vec2(640.0, 288.0);
uniform vec2 origin = vec2(0.0);
uniform vec2 map_px = vec2(800.0, 600.0);
uniform vec4 rooms[10];
uniform int room_n = 0;
uniform float t = 0.0;
uniform float rain = 1.0;
uniform float hurt = 0.0;
uniform float grey = 0.0;
uniform float flash = 0.0;
uniform float alarm = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bayer(vec2 p) {
	int x = int(p.x) & 3; int y = int(p.y) & 3;
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}
vec3 emis(vec2 uv) { vec3 c = textureLod(world_t, uv, 0.0).rgb; return max(c - 1.98, vec3(0.0)) * step(1.5, max(c.r, max(c.g, c.b))); }
vec3 srgb(vec3 c) { c = max(c, vec3(0.0)); return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308))); }

void fragment() {
	vec2 px = floor(UV * size);
	vec2 uv = (px + 0.5) / size;
	vec2 wp = px + origin;
	vec2 s1 = 1.0 / size;
	bool inside = false;
	for (int i = 0; i < room_n; i++) {
		if (wp.x >= rooms[i].x && wp.y >= rooms[i].y && wp.x < rooms[i].z && wp.y < rooms[i].w) inside = true;
	}
	vec3 raw = textureLod(world_t, uv, 0.0).rgb;
	bool em = max(raw.r, max(raw.g, raw.b)) > 1.5;
	vec3 l = textureLod(light_t, uv, 0.0).rgb * 0.4;
	l += (textureLod(light_t, uv + vec2(2.5, 0.0) * s1, 0.0).rgb + textureLod(light_t, uv - vec2(2.5, 0.0) * s1, 0.0).rgb + textureLod(light_t, uv + vec2(0.0, 2.5) * s1, 0.0).rgb + textureLod(light_t, uv - vec2(0.0, 2.5) * s1, 0.0).rgb) * 0.15;
	// light falls off in steps, dithered where the steps meet
	float lum = max(dot(l, vec3(0.3, 0.55, 0.15)), 0.0001);
	float q = sqrt(lum) * 11.0;
	float st = floor(q + mix(0.5, bayer(wp), 0.55)) / 11.0;
	l *= mix(1.0, (st * st) / lum, 0.72);
	vec3 c = em ? max(raw - 1.98, vec3(0.0)) * 1.06 : raw * l;
	// puddles and wet road
	if (!inside) {
		float wet = texture(wet_t, (wp + 0.5) / map_px).r;
		if (wet > 0.02) {
			vec2 cell = floor(wp / 22.0);
			float ph = fract(t * 1.1 + hash(cell) * 7.0);
			vec2 ctr = (cell + 0.2 + 0.6 * vec2(hash(cell + floor(t * 1.1 + hash(cell) * 7.0)), hash(cell.yx + 3.0 + floor(t * 1.1 + hash(cell) * 7.0)))) * 22.0;
			float rr = length((wp - ctr) * vec2(1.0, 1.5));
			float ring = smoothstep(1.2, 0.0, abs(rr - ph * 4.5)) * (1.0 - ph) * (1.0 - ph) * rain * step(0.4, wet);
			float wob = sin(wp.y * 0.55 + t * 2.2) * 1.2 + ring * 2.5;
			vec3 refl = vec3(0.0);
			for (int k = 1; k < 13; k++) {
				float fk = float(k);
				refl += emis(uv + vec2(wob + sin(fk * 1.7 + t) * 0.8, -fk * 4.0) * s1) * (1.0 - fk / 13.0);
			}
			c += (refl * 0.17 + l * vec3(0.035, 0.045, 0.075)) * wet;
			c += ring * (0.015 + l * 0.13);
		}
	}
	// glow
	vec3 b = vec3(0.0);
	for (int y = -3; y <= 3; y++) {
		for (int x = -3; x <= 3; x++) {
			vec2 o = vec2(float(x), float(y)) * 2.0;
			b += emis(uv + o * s1) * exp(-dot(o, o) * 0.055);
		}
	}
	c += b * 0.035;
	// what you cannot see from here
	float v = textureLod(vision_t, uv, 0.0).r * 0.4 + (textureLod(vision_t, uv + vec2(1.5, 0.0) * s1, 0.0).r + textureLod(vision_t, uv - vec2(1.5, 0.0) * s1, 0.0).r + textureLod(vision_t, uv + vec2(0.0, 1.5) * s1, 0.0).r + textureLod(vision_t, uv - vec2(0.0, 1.5) * s1, 0.0).r) * 0.15;
	float g0 = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(mix(vec3(g0), c, 0.45) * vec3(0.20, 0.21, 0.33), c, v);
	if (!inside && rain > 0.0) {
		for (int k = 0; k < 2; k++) {
			float sp = 210.0 + float(k) * 90.0;
			vec2 r = wp + vec2(wp.y * 0.16, 0.0);
			float col = floor(r.x / (3.0 + float(k)));
			float y = r.y - t * sp - hash(vec2(col, float(k))) * 400.0;
			float seg = floor(y / 90.0);
			float on = step(0.80, hash(vec2(col, seg + float(k) * 17.0)));
			float f = fract(y / 90.0) * 90.0;
			if (on > 0.5 && f < 8.0 && mod(r.x, 3.0 + float(k)) < 1.0) c += (vec3(0.012, 0.015, 0.024) + l * 0.06) * rain * (0.5 + 0.5 * v);
		}
	}
	c = mix(c, vec3(dot(c, vec3(0.3, 0.55, 0.15))), grey * 0.85);
	c = c / (1.0 + max(max(c.r, max(c.g, c.b)) - 0.8, 0.0) * 0.45);
	vec3 o = srgb(c);
	o = mix(o, o * o * (3.0 - 2.0 * o), 0.22);
	vec2 d = uv - 0.5;
	float vig = dot(d, d);
	o *= 1.0 - vig * 0.55;
	o += vec3(0.75, 0.03, 0.06) * hurt * smoothstep(0.05, 0.5, vig);
	o += vec3(0.30, 0.02, 0.05) * alarm * smoothstep(0.16, 0.5, vig);
	o = mix(o, vec3(1.0, 0.96, 0.85), flash);
	COLOR = vec4(o, 1.0);
}
