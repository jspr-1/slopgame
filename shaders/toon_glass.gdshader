shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;
// Cartoon glass: a pale sky tint that thickens at grazing angles, with two soft diagonal
// highlight streaks laid out in world space so they run across neighbouring panes.

uniform vec3 tint : source_color = vec3(0.7, 0.88, 0.96);
uniform vec3 rim : source_color = vec3(0.88, 0.96, 1.0);
uniform float base_alpha = 0.16;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float diag = (wpos.x + wpos.z) * 0.55 + wpos.y * 0.8;
	float b = fract(diag * 0.22);
	float streak = smoothstep(0.0, 0.015, b) * (1.0 - smoothstep(0.06, 0.075, b));
	streak += 0.6 * smoothstep(0.1, 0.11, b) * (1.0 - smoothstep(0.125, 0.135, b));
	ALBEDO = mix(tint, rim, fres) + vec3(streak * 0.5);
	ALPHA = clamp(base_alpha + fres * 0.5 + streak * 0.28, 0.0, 0.9);
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
}
