shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float aberration = 0.0009;
uniform float scanlines = 0.025;
uniform float vignette = 0.58;
uniform float grain = 0.018;
uniform float warp = 0.0;
uniform float warp_phase = 0.0;
uniform float flash = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.9, 0.2);
uniform float curvature = 0.028;
uniform float saturation = 1.08;
uniform float contrast = 1.05;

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
	float red = texture(screen_tex, uv + delta).r;
	float green = texture(screen_tex, uv).g;
	float blue = texture(screen_tex, uv - delta).b;
	vec3 col = vec3(red, green, blue);
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);
	col = (col - vec3(0.5)) * contrast + vec3(0.5);
	col = max(col, vec3(0.0));
	float line = mod(floor(FRAGCOORD.y), 3.0);
	col *= 1.0 - step(2.0, line) * scanlines;
	float vig = smoothstep(0.26, 0.86, sqrt(r2));
	col = mix(col, col * vec3(0.2, 0.16, 0.32) + vec3(0.012, 0.008, 0.03), vig * vignette);
	float noise_value = hash(floor(FRAGCOORD.xy * 0.5) + floor(TIME * 18.0));
	col += (noise_value - 0.5) * grain;
	col = mix(col, flash_color, clamp(flash, 0.0, 1.0));
	COLOR = vec4(col, 1.0);
}
