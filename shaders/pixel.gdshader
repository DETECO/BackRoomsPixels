shader_type canvas_item;
uniform sampler2D frame : hint_screen_texture, filter_nearest;
void fragment() {
	// Lift the horizon above the thumb controls and crop excess ceiling on tall screens.
	vec2 uv = SCREEN_UV;
	uv.y = 0.5 + (uv.y - 0.41) * 0.74;
	vec3 rgb = texture(frame,uv).rgb;
	rgb = mix(rgb,vec3(dot(rgb,vec3(0.299,0.587,0.114))),0.18);
	vec2 p = SCREEN_UV - .5;
	float v = 1.0 - smoothstep(.08,.55,dot(p,p))*.79;
	v *= 0.56 + 0.44 * smoothstep(0.0,0.28,SCREEN_UV.y);
	v *= 0.96 + 0.04 * mod(floor(FRAGCOORD.y),2.0);
	float dither = fract(dot(mod(floor(FRAGCOORD.xy),4.),vec2(.5,.75)));
	COLOR = vec4(floor(pow(rgb,vec3(1.12))*v*44. + dither)/44.,1.);
}
