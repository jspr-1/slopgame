shader_type spatial;
render_mode specular_schlick_ggx;
// Opaque cartoon window for houses you cannot enter: deep blue glass with a sky sheen and
// diagonal streaks by day, a warm lamp-lit glow at night.

uniform vec3 deep : source_color = vec3(0.22, 0.33, 0.45);
uniform vec3 sky : source_color = vec3(0.62, 0.8, 0.93);
uniform vec3 lamp : source_color = vec3(1.0, 0.78, 0.45);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float lit = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float diag = (wpos.x + wpos.z) * 0.55 + wpos.y * 0.8;
	float b = fract(diag * 0.45);
	float streak = smoothstep(0.0, 0.02, b) * (1.0 - smoothstep(0.08, 0.1, b));
	streak += 0.6 * smoothstep(0.14, 0.15, b) * (1.0 - smoothstep(0.17, 0.18, b));
	vec3 dayc = mix(deep, sky, 0.25 + fres * 0.5) + vec3(streak * 0.35);
	ALBEDO = mix(dayc, deep * 0.4, night * lit);
	EMISSION = lamp * night * lit * 2.2;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
