shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float aberration = 0.0009;
uniform float scanlines = 0.02;
uniform float vignette = 0.36;
uniform float grain = 0.01;
uniform float warp = 0.0;
uniform float warp_phase = 0.0;
uniform float flash = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.9, 0.2);
uniform float curvature = 0.015;
uniform float saturation = 1.06;
uniform float contrast = 1.03;
uniform float brightness = 1.0;
uniform float bloom_strength = 0.07;
uniform float bloom_radius = 0.004;
uniform float sharpness = 0.1;
uniform vec3 shadow_tint : source_color = vec3(0.94, 0.9, 1.0);
uniform vec3 highlight_tint : source_color = vec3(1.0, 0.98, 0.94);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 centered = SCREEN_UV - 0.5;
	float r2 = dot(centered, centered);
	vec2 uv = SCREEN_UV + centered * r2 * curvature;
	float wave = sin((length(centered) * 26.0 - warp_phase * 6.2831853)) * warp * 0.028;
	uv += normalize(centered + vec2(0.0001)) * wave;
	vec2 delta = centered * (aberration + warp * 0.008) * (0.35 + r2 * 3.2);
	vec3 col = vec3(
		texture(screen_tex, uv + delta).r,
		texture(screen_tex, uv).g,
		texture(screen_tex, uv - delta).b
	);
	vec2 pixel = SCREEN_PIXEL_SIZE * 1.3;
	vec3 sharpen_sample = (
		texture(screen_tex, uv + vec2(pixel.x, 0.0)).rgb
		+ texture(screen_tex, uv - vec2(pixel.x, 0.0)).rgb
		+ texture(screen_tex, uv + vec2(0.0, pixel.y)).rgb
		+ texture(screen_tex, uv - vec2(0.0, pixel.y)).rgb
	) * 0.25;
	col += (col - sharpen_sample) * sharpness;
	vec3 bloom = vec3(0.0);
	for (int index = 0; index < 8; index++) {
		float angle = float(index) * 0.785398;
		vec2 offset = vec2(cos(angle), sin(angle)) * bloom_radius;
		vec3 tap = texture(screen_tex, uv + offset).rgb;
		float tap_luma = dot(tap, vec3(0.299, 0.587, 0.114));
		bloom += tap * smoothstep(0.7, 1.0, tap_luma);
	}
	bloom /= 8.0;
	col *= brightness;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);
	col = (col - vec3(0.5)) * contrast + vec3(0.5);
	col = max(col, vec3(0.0));
	col = mix(col * shadow_tint, col * highlight_tint, smoothstep(0.12, 0.82, luma));
	col += bloom * bloom_strength * vec3(1.0, 0.84, 1.0);
	float line = mod(floor(FRAGCOORD.y), 3.0);
	col *= 1.0 - step(2.0, line) * scanlines;
	float roll = 0.5 + 0.5 * sin((SCREEN_UV.y + TIME * 0.025) * 6.2831853);
	col *= 0.992 + roll * 0.008;
	float vig = smoothstep(0.24, 0.88, sqrt(r2));
	col = mix(col, col * vec3(0.26, 0.21, 0.4) + vec3(0.008, 0.004, 0.02), vig * vignette);
	float noise_value = hash(floor(FRAGCOORD.xy * 0.5) + floor(TIME * 18.0));
	col += (noise_value - 0.5) * grain;
	col = mix(col, flash_color, clamp(flash, 0.0, 1.0));
	COLOR = vec4(col, 1.0);
}
