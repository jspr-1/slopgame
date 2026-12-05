shader_type spatial;
// Fabric for the modular characters: a tint (or two tints through a pattern mask) over a tiling
// thread height map that lifts the normal and darkens the grooves. Garment UVs are in metres.
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec3 color_a : source_color = vec3(0.8);
uniform vec3 color_b : source_color = vec3(1.0);
uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_tile = 0.05;      // metres per tile of the thread map
uniform float detail_depth = 0.6;      // bump strength
uniform float detail_shade = 0.12;     // darkening in the grooves
uniform sampler2D pattern : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pattern_tile = 0.3;
uniform float pattern_on = 0.0;
uniform float roughness_v : hint_range(0.0, 1.0) = 0.85;
uniform float specular_v : hint_range(0.0, 1.0) = 0.3;
uniform float sheen : hint_range(0.0, 1.0) = 0.25;
// trousers and skirts under an untucked top: drop everything above this rest-pose height (UV2.x)
uniform float cut_above = 99.0;

void fragment() {
	if (UV2.x > cut_above) {
		discard;
	}
	vec2 uvd = UV / detail_tile;
	float h = texture(detail, uvd).r;
	// fade the bump out where a texel gets smaller than a pixel, so it never shimmers
	float px = length(fwidth(uvd)) * 512.0;
	float fade = clamp(1.6 - px * 0.35, 0.0, 1.0);
	vec2 e = vec2(1.5 / 512.0, 0.0);
	float hx = texture(detail, uvd + e.xy).r;
	float hy = texture(detail, uvd + e.yx).r;
	vec3 n = normalize(vec3((h - hx) * detail_depth * 6.0 * fade, (h - hy) * detail_depth * 6.0 * fade, 1.0));
	NORMAL_MAP = n * 0.5 + 0.5;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float m = 0.0;
	if (pattern_on > 0.5) {
		m = texture(pattern, UV / pattern_tile).r;
	}
	vec3 c = mix(color_a, color_b, m);
	ALBEDO = c * (1.0 - detail_shade * (1.0 - h) * (0.4 + 0.6 * fade));
	ROUGHNESS = roughness_v;
	SPECULAR = specular_v;
	RIM = sheen;
	RIM_TINT = 0.7;
}
