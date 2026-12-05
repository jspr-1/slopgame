shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Soft, texture-free grass: colour drifts gently across the ground with world-space noise.

uniform vec3 base_color : source_color = vec3(0.44, 0.63, 0.32);
uniform vec3 light_color : source_color = vec3(0.52, 0.69, 0.37);
uniform vec3 dry_color : source_color = vec3(0.64, 0.68, 0.41);

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float n = noise(p * 0.045) * 0.6 + noise(p * 0.16) * 0.3 + noise(p * 0.7) * 0.1;
	float d = noise(p * 0.012 + vec2(7.0, 3.0));
	vec3 c = mix(base_color, light_color, smoothstep(0.3, 0.8, n));
	c = mix(c, dry_color, smoothstep(0.6, 0.95, d) * 0.35);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
