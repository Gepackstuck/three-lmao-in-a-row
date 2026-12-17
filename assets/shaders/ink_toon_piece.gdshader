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

void fragment() {
	ALBEDO = mix(base_color, vec3(1.0,.95,.8), clamp(flash,0.0,1.0)*.8);
	// Thin branching crystals, with wide untouched areas for the piece's color.
	vec3 p = local_position * 19.0;
	float branch = abs(sin(p.x + sin(p.z * .7) * 1.4));
	float cross_branch = abs(sin(p.z * 1.7 + p.x * .6));
	float crystal = (1.0 - smoothstep(.025, .09, branch)) * step(.25, sin(p.z * .8));
	crystal = max(crystal, (1.0 - smoothstep(.02, .065, cross_branch)) * step(.8, sin(p.x)));
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 4.0);
	float ice = frost * clamp(crystal * .72 + edge * .45, 0.0, .8);
	ALBEDO = mix(ALBEDO, vec3(.8, .96, 1.0), ice);
	METALLIC = metalness;
	ROUGHNESS = mix(.3, .18, frost);
	SPECULAR = .4;
	CLEARCOAT = .4;
	CLEARCOAT_ROUGHNESS = .25;
	EMISSION = base_color * glow * .3;
}
