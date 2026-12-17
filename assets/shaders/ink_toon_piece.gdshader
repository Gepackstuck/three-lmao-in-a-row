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

#include "res://assets/shaders/frost_pattern.gdshaderinc"

void fragment() {
	ALBEDO = mix(base_color, vec3(1.0,.95,.8), clamp(flash,0.0,1.0)*.8);
	float ice = 0.0;
	if (frost > .0) {
		vec2 p = local_position.xz + local_position.y * vec2(.23, .17);
		float crystals = 0.0;
		for (int i = 0; i < 4; i++) {
			float seed = frost_seed + float(i) * 17.0;
			vec2 origin = vec2(ice_hash(seed + 4.0), ice_hash(seed + 9.0)) - .5;
			vec2 q = p - origin * .85;
			crystals = max(crystals, ice_fern(q * 1.25, seed));
			if (i < 2) {
				crystals = max(crystals, ice_crystal(q, seed + 5.0));
			}
		}
		float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
		float grain = ice_hash(dot(floor(p * 170.0), vec2(17.0, 59.0)) + frost_seed);
		// Keep the colored surface visible between bright, matte ice needles.
		ice = frost * clamp(.10 + grain * .06 + crystals * .43 + edge * .08, 0.0, .65);
	}
	ALBEDO = mix(ALBEDO, vec3(.87, .97, 1.0), ice);
	METALLIC = mix(metalness, .08, frost);
	ROUGHNESS = mix(.3, .64, frost);
	SPECULAR = .4;
	CLEARCOAT = .4;
	CLEARCOAT_ROUGHNESS = .25;
	EMISSION = base_color * glow * .3;
}
