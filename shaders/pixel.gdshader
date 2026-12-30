shader_type canvas_item;
uniform sampler2D frame : hint_screen_texture, filter_nearest;
void fragment() {
	vec3 rgb = texture(frame,SCREEN_UV).rgb;
	vec2 p = SCREEN_UV - .5;
	float v = 1.0 - smoothstep(.08,.55,dot(p,p))*.79;
	float dither = fract(dot(mod(floor(FRAGCOORD.xy),4.),vec2(.5,.75)));
	COLOR = vec4(floor(pow(rgb,vec3(1.12))*v*44. + dither)/44.,1.);
}
