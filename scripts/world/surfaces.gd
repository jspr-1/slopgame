class_name Surfaces
extends RefCounted
## Procedural surface materials for Kit: the colour still comes from the vertices, the shader
## adds the surface itself (wood grain, veined stone, brushed metal panels) from noise in world
## space. No textures, so nothing blurs up close, and every building can use them.

const NOISE := """
float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i + vec3(0, 0, 0)), hash3(i + vec3(1, 0, 0)), f.x),
				   mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
			   mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
				   mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}
vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
varying vec3 wpos;
varying vec3 wnrm;
"""

const VERT := """
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
"""

## Honey timber: long grain along the board (vertical boards run along Y), growth-ring streaks,
## a slightly darker, rougher end grain.
const WOOD := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
%s
%s
void fragment() {
	vec3 base = to_linear(COLOR.rgb);
	vec3 p = wpos;
	// streaks run along the board: stretch the noise along Y for upright faces, along the
	// longer horizontal axis otherwise
	float upright = 1.0 - abs(wnrm.y);
	vec3 q = upright > 0.5 ? vec3(p.x * 9.0, p.y * 0.35, p.z * 9.0) : vec3(p.x * 0.35, p.y * 9.0, p.z * 9.0);
	float rings = fbm(q);
	float fine = vnoise(q * vec3(4.0, 1.0, 4.0) + 11.0);
	float g = smoothstep(0.25, 0.75, fract(rings * 6.0));
	float shade = mix(0.84, 1.06, g) * mix(0.95, 1.03, fine);
	// a few knots, rare and soft
	float knot = smoothstep(0.86, 0.95, vnoise(p * vec3(1.4, 0.5, 1.4) + 3.0));
	shade *= 1.0 - knot * 0.22;
	ALBEDO = base * shade;
	ROUGHNESS = mix(0.62, 0.78, fine);
	SPECULAR = 0.35;
}
"""

## Warm slate: soft mottling, fine pale veins, a little sparkle in the roughness.
const STONE := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
%s
%s
void fragment() {
	vec3 base = to_linear(COLOR.rgb);
	vec3 p = wpos;
	float m = fbm(p * 0.45);
	float cloud = fbm(p * 2.2 + 7.0);
	float v = abs(fbm(p * vec3(0.3, 0.6, 0.3) + 4.0) * 2.0 - 1.0);
	float vein = (1.0 - smoothstep(0.0, 0.018, v)) * smoothstep(0.45, 0.6, vnoise(p * 0.35 + 2.0));
	float fleck = vnoise(p * 26.0);
	vec3 c = base * mix(0.88, 1.08, m) * mix(0.94, 1.05, cloud);
	c = mix(c, c * 1.35 + vec3(0.015), vein * 0.4);
	c *= mix(0.96, 1.04, fleck);
	ALBEDO = c;
	ROUGHNESS = mix(0.58, 0.82, fleck) - vein * 0.15;
	SPECULAR = 0.45;
}
"""

## The crystal's metal skin: dark brushed panels that pick up the sky, a fine brushing
## direction per facet and a soft sheen at grazing angles.
const FACET := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
%s
%s
void fragment() {
	vec3 base = to_linear(COLOR.rgb);
	vec3 p = wpos;
	// brushing runs down the slope of the facet
	vec3 down = normalize(vec3(0.0, -1.0, 0.0) - wnrm * dot(vec3(0.0, -1.0, 0.0), wnrm) + vec3(1e-4));
	vec3 across = normalize(cross(wnrm, down));
	float b = vnoise(vec3(dot(p, across) * 60.0, dot(p, down) * 1.5, 0.0));
	float cloud = fbm(p * 0.7);
	ALBEDO = base * mix(0.82, 1.08, cloud) * mix(0.94, 1.04, b);
	METALLIC = 0.62;
	ROUGHNESS = mix(0.24, 0.4, b) + cloud * 0.06;
	SPECULAR = 0.6;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO += vec3(0.05, 0.06, 0.08) * rim;
}
"""

## Bronze trim and frames: satin metal with faint brushing.
const BRONZE := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
%s
%s
void fragment() {
	vec3 base = to_linear(COLOR.rgb);
	float b = vnoise(wpos * vec3(40.0, 2.0, 40.0));
	ALBEDO = base * mix(0.92, 1.06, b);
	METALLIC = 0.55;
	ROUGHNESS = mix(0.3, 0.45, b);
}
"""


static func make(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code % [NOISE, VERT]
	var m := ShaderMaterial.new()
	m.shader = sh
	return m
