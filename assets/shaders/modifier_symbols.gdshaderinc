// Shared pictograms for the tile engraving and the small piece badge.
float mark_line(vec2 p, vec2 a, vec2 b, float width) {
	vec2 ab = b - a;
	float d = length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
	return 1.0 - smoothstep(width, width + max(fwidth(d), .008), d);
}

float mark_ring(vec2 p, float radius, float width) {
	float d = abs(length(p) - radius);
	return 1.0 - smoothstep(width, width + max(fwidth(d), .008), d);
}

float modifier_symbol(vec2 p, int kind) {
	float symbol = 0.0;
	if (kind == 1) {
		symbol = mark_ring(p, .63, .065);
		symbol = max(symbol, mark_line(p, vec2(-.2, -.3), vec2(.2, -.3), .05));
		symbol = max(symbol, mark_line(p, vec2(-.2, .3), vec2(.2, .3), .05));
		symbol = max(symbol, mark_line(p, vec2(0.0, -.3), vec2(0.0, .3), .075));
	} else if (kind == 2) {
		symbol = 1.0 - smoothstep(.44, .48, length(p - vec2(-.08, .1)));
		symbol = max(symbol, mark_line(p, vec2(.16, -.25), vec2(.32, -.5), .085));
		symbol = max(symbol, mark_line(p, vec2(.32, -.5), vec2(.49, -.46), .055));
		symbol = max(symbol, mark_line(p, vec2(.52, -.65), vec2(.52, -.84), .035));
		symbol = max(symbol, mark_line(p, vec2(.65, -.55), vec2(.83, -.62), .035));
		symbol = max(symbol, mark_line(p, vec2(.65, -.41), vec2(.79, -.29), .035));
	} else if (kind == 3) {
		float diamond = abs(p.x) + abs(p.y);
		symbol = 1.0 - smoothstep(.065, .065 + max(fwidth(diamond), .008), abs(diamond - .7));
		symbol = max(symbol, mark_line(p, vec2(-.7, 0.0), vec2(.7, 0.0), .035));
		symbol = max(symbol, mark_line(p, vec2(0.0, -.7), vec2(.3, 0.0), .035));
		symbol = max(symbol, mark_line(p, vec2(0.0, .7), vec2(.3, 0.0), .035));
	} else if (kind == 4) {
		symbol = mark_line(p, vec2(-.58, -.52), vec2(.4, -.62), .05);
		symbol = max(symbol, mark_line(p, vec2(.4, -.62), vec2(.62, .42), .05));
		symbol = max(symbol, mark_line(p, vec2(.62, .42), vec2(-.42, .62), .05));
		symbol = max(symbol, mark_line(p, vec2(-.42, .62), vec2(-.58, -.52), .05));
		symbol = max(symbol, mark_line(p, vec2(-.1, -.56), vec2(.12, -.08), .035));
		symbol = max(symbol, mark_line(p, vec2(.12, -.08), vec2(-.25, .24), .035));
		symbol = max(symbol, mark_line(p, vec2(-.25, .24), vec2(-.06, .55), .035));
		symbol = max(symbol, mark_line(p, vec2(.12, -.08), vec2(.54, .06), .035));
	} else if (kind == 5) {
		symbol = (1.0 - smoothstep(.4, .44, abs(p.x))) * step(-.04, p.y) * step(p.y, .6);
		symbol = max(symbol, mark_ring(p - vec2(0.0, -.05), .32, .075) * step(p.y, -.04));
		symbol *= smoothstep(.065, .1, length(p - vec2(0.0, .22)));

	}
	return symbol;
}

vec3 modifier_spectrum(float t) {
	return .55 + .45 * cos(6.283185 * (t + vec3(0.0, .67, .33)));
}

vec3 modifier_color(int kind) {
	if (kind == 1) { return vec3(1.0, .72, .12); }
	if (kind == 2) { return vec3(1.0, .29, .12); }
	if (kind == 3) { return vec3(.7, .45, 1.0); }
	if (kind == 4) { return vec3(.4, .86, 1.0); }
	if (kind == 5) { return vec3(1.0, .65, .21); }
	return vec3(1.0, .18, .3);
}
