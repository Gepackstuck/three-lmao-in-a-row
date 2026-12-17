shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(.8,.1,.2);
uniform vec3 shade_color : source_color = vec3(.1);
uniform vec3 rim_color : source_color = vec3(.8);
uniform vec3 ink_color : source_color = vec3(.02);
uniform float metalness = .22;
uniform float frost = 0.0;
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

instance uniform float flash = 0.0;
instance uniform float glow = 0.0;

instance uniform float frost_seed = 1.0;

float ice_hash(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

float ice_segment(vec2 p, vec2 a, vec2 b, float width) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	float d = length(p - a - ab * t);
	float aa = max(fwidth(d), .0015);
	return 1.0 - smoothstep(width, width + aa, d);
}

// Hoarfrost grows as feathered needles, rather than a repeating stripe texture.
float ice_fern(vec2 p, float seed) {
	float angle = ice_hash(seed) * 6.283185;
	p = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * p;
	float length = mix(.48, .82, ice_hash(seed + 2.0));
	p.y += length * .5;
	float stem = ice_segment(p, vec2(0.0), vec2(0.0, length), .005);
	for (int i = 1; i <= 5; i++) {
		float t = float(i) / 6.0;
		float reach = length * (1.0 - t) * mix(.35, .65, ice_hash(seed + float(i)));
		for (int side = -1; side <= 1; side += 2) {
			vec2 a = vec2(0.0, length * t);
			vec2 b = a + vec2(float(side) * reach, reach * .8);
			stem = max(stem, ice_segment(p, a, b, .003));
			vec2 c = mix(a, b, .55);
			stem = max(stem, ice_segment(p, c, c + vec2(float(side) * reach * .25, reach * .5), .002));
		}
	}
	return stem;
}

void fragment() {
	ALBEDO = mix(base_color, vec3(1.0,.95,.8), clamp(flash,0.0,1.0)*.8);
	float ice = 0.0;
	if (frost > .0) {
		vec2 p = local_position.xz + local_position.y * vec2(.23, .17);
		float crystals = 0.0;
		for (int i = 0; i < 3; i++) {
			float seed = frost_seed + float(i) * 17.0;
			vec2 origin = vec2(ice_hash(seed + 4.0), ice_hash(seed + 9.0)) - .5;
			crystals = max(crystals, ice_fern((p - origin * .65) * 1.35, seed));
		}
		float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 4.0);
		// Fine opaque needles on a translucent, cold dusting; the color stays visible.
		ice = frost * clamp(crystals * .92 + edge * .3 + .055, 0.0, .95);
	}
	ALBEDO = mix(ALBEDO, vec3(.87, .97, 1.0), ice);
	METALLIC = metalness;
	ROUGHNESS = mix(.3, .48, frost);
	SPECULAR = .4;
	CLEARCOAT = .4;
	CLEARCOAT_ROUGHNESS = .25;
	EMISSION = base_color * glow * .3;
}
