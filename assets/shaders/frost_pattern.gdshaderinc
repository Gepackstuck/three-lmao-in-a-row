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

// Six main axes and paired side needles make the frost read as ice crystals.
float ice_crystal(vec2 p, float seed) {
	float crystal = 0.0;
	float angle = ice_hash(seed) * 6.283185;
	float radius = mix(.16, .25, ice_hash(seed + 3.0));
	for (int arm = 0; arm < 6; arm++) {
		float a = angle + float(arm) * 1.047198;
		vec2 axis = vec2(cos(a), sin(a));
		vec2 side = vec2(-axis.y, axis.x);
		crystal = max(crystal, ice_segment(p, vec2(0.0), axis * radius, .006));
		for (int j = 1; j <= 3; j++) {
			float t = float(j) * .23;
			vec2 root = axis * radius * t;
			float reach = radius * (1.0 - t) * .42;
			crystal = max(crystal, ice_segment(p, root, root + (axis + side) * reach, .004));
			crystal = max(crystal, ice_segment(p, root, root + (axis - side) * reach, .004));
		}
	}
	return crystal;
}
