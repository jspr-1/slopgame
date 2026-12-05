shader_type sky;
// Cartoon sky for the City Hall scene: a clean blue gradient, a soft sun and big puffy clouds
// (flat bright tops, blue-grey bellies), fading to a starry navy at night.

uniform vec3 top_color : source_color = vec3(0.36, 0.6, 0.92);
uniform vec3 horizon_color : source_color = vec3(0.78, 0.87, 0.96);
uniform vec3 ground_color : source_color = vec3(0.55, 0.62, 0.5);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.75);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_shade : source_color = vec3(0.7, 0.76, 0.9);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.46;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float energy = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int k = 0; k < 5; k++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.48;
	}
	return v;
}

float clouds(vec2 uv) {
	// big billows: a low-frequency shape plus round "cauliflower" bumps
	float base = fbm(uv * 0.55);
	float puff = fbm(uv * 1.6 + 3.0);
	return base * 0.78 + puff * 0.3;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 day;
	if (h >= 0.0) {
		day = mix(horizon_color, top_color, pow(smoothstep(0.0, 0.75, h), 0.65));
	} else {
		day = mix(horizon_color, ground_color, smoothstep(0.0, 0.12, -h));
	}
	vec3 nightc = mix(vec3(0.09, 0.12, 0.25), vec3(0.02, 0.03, 0.09), smoothstep(0.0, 0.7, h));
	vec3 col = mix(day, nightc, night);
	// sun / moon
	float sd = dot(d, normalize(LIGHT0_DIRECTION));
	float disc = smoothstep(0.9985, 0.9992, sd);
	float halo = pow(max(sd, 0.0), 60.0) * 0.35 + pow(max(sd, 0.0), 8.0) * 0.12;
	col += (sun_color * (disc * 4.0 + halo)) * (1.0 - night * 0.7);
	// stars
	if (h > 0.0 && night > 0.01) {
		vec2 sp = d.xz / (h + 0.3) * 160.0;
		float st = step(0.996, hash(floor(sp))) * smoothstep(0.05, 0.3, h);
		col += vec3(st) * night * 0.9;
	}
	// clouds on a flat layer above the village
	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.06) * 1.25 + vec2(TIME * 0.004, TIME * 0.0015);
		float c = clouds(uv);
		float thr = 1.0 - cloud_cover;
		float m = smoothstep(thr, thr + 0.07, c);
		// light from above: sample a little "below" in the layer to find the belly
		float c2 = clouds(uv + vec2(0.0, 0.0) + normalize(LIGHT0_DIRECTION.xz + vec2(0.0001)) * 0.12);
		float lit = clamp(0.55 + (c2 - c) * 6.0 + (c - thr) * 2.5, 0.0, 1.0);
		vec3 cc = mix(cloud_shade, cloud_light, lit);
		cc = mix(cc, cc * vec3(0.18, 0.2, 0.32), night);
		m *= smoothstep(0.0, 0.08, h);
		col = mix(col, cc, m * 0.96);
	}
	COLOR = col * energy;
}
