shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(.8,.1,.2);
uniform vec3 shade_color : source_color = vec3(.1);
uniform vec3 rim_color : source_color = vec3(.8);
uniform vec3 ink_color : source_color = vec3(.02);
uniform float metalness = .22;
instance uniform float flash = 0.0;
instance uniform float glow = 0.0;

void fragment() {
	ALBEDO = mix(base_color, vec3(1.0,.95,.8), clamp(flash,0.0,1.0)*.8);
	METALLIC = metalness;
	ROUGHNESS = .3;
	SPECULAR = .4;
	CLEARCOAT = .4;
	CLEARCOAT_ROUGHNESS = .25;
	EMISSION = base_color * glow * .3;
}
