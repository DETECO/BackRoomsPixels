shader_type canvas_item;

uniform sampler2D frame : hint_screen_texture, filter_linear;
uniform int style = 1;
uniform float rift = 0.;
uniform float defocus = 0.;

float grain(vec2 cell) {
	return fract(sin(dot(cell,vec2(12.9898,78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	if (rift > 0.) {
		vec2 d = uv - .5;
		if (style == 0) {
			float tear = 1. - smoothstep(.0,.048,abs(uv.y - (.12 + .72*rift)));
			uv.x += rift * (.026*tear + .009*(grain(vec2(floor(uv.y * 36.),floor(TIME * 9.))) - .5));
		} else if (style == 1) {
			uv -= d * rift * .065;
			uv.x += rift * .011 * sin(uv.y * 11. - rift * 6.);
		} else {
			uv -= d * dot(d,d) * rift * .28;
		}
	}
	if (style == 2) {
		COLOR = vec4(texture(frame,uv).rgb,1.);
	} else {
		// Share the framing of both VHS profiles with the scene hit test.
		uv.y = .5 + (uv.y-.41)*.74;
		bool vintage = style == 0;
		vec2 raster = vintage ? vec2(210.,350.) : 1./SCREEN_PIXEL_SIZE;
		uv = (floor(uv*raster)+.5)/raster;
		float split = (vintage ? .005 : .0014) + rift * .003;
		vec3 rgb = vec3(
			texture(frame,uv + vec2(split,0.)).r,
			texture(frame,uv).g,
			texture(frame,uv - vec2(split,0.)).b
		);
		float luma = dot(rgb,vec3(.299,.587,.114));
		rgb = mix(rgb,vec3(luma),vintage ? .38 : .12);
		vec2 p = SCREEN_UV - .5;
		float vignette = 1. - smoothstep(.08,.55,dot(p,p))*(vintage ? .66 : .40);
		float line = mod(floor(SCREEN_UV.y*raster.y),2.);
		float band = 1. - smoothstep(0.,.04,abs(fract(SCREEN_UV.y - TIME*.085)-.5));
		float grit = grain(floor(SCREEN_UV*raster)+floor(TIME*14.));
		if (vintage) {
			rgb = rgb*vec3(.97,.93,.81) + vec3(.017,.012,.021);
			rgb *= .88+.12*line;
			rgb += (grit-.5)*.058+band*.022;
		} else {
			rgb *= .973+.027*line;
			rgb += (grit-.5)*.012;
		}
		COLOR = vec4(clamp(rgb*vignette,0.,1.),1.);
	}
	// Solo durante el quiebre y al abrir los ojos.
	if (defocus > 0.) {
		vec2 radius = SCREEN_PIXEL_SIZE * vec2(2.7, 3.6) * defocus;
		vec3 soft = texture(frame,uv+radius).rgb + texture(frame,uv-radius).rgb;
		radius.x *= -1.;
		soft += texture(frame,uv+radius).rgb + texture(frame,uv-radius).rgb;
		float edge = smoothstep(.14,.53,length(SCREEN_UV-.5));
		COLOR.rgb = mix(COLOR.rgb,soft*.25,.73*defocus) * (1.-.55*edge*defocus);
	}
}
