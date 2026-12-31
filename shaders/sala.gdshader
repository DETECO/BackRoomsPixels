shader_type spatial;

uniform int surface_kind;
uniform int damp_mode = 0;
varying vec3 world;
varying vec3 world_normal;

float grain(vec2 p) {
	return fract(52.982 * fract(dot(p, vec2(.06711, .005837))));
}

float mottling(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	float a = mix(grain(cell), grain(cell+vec2(1.,0.)), f.x);
	float b = mix(grain(cell+vec2(0.,1.)), grain(cell+vec2(1.)), f.x);
	return mix(a,b,f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec2 uv = world.xz;
	vec3 color;
	ROUGHNESS = .91;
	if (surface_kind == 0) {
		uv = mix(vec2(world.z,world.y),world.xy,step(abs(world_normal.x),abs(world_normal.z)));
		float paper = mottling(uv * 1.65) * .12 + mottling(uv * 17.) * .055;
		float fiber = grain(floor(uv*70.)) * .065;
		color = vec3(.66,.55,.294) * (.88 + paper + fiber);
		color *= .84 + .16 * smoothstep(.05,.54,world.y);
		if (world.y < .075) {
			color = vec3(.30,.238,.115) * (.92 + fiber);
		}
		if (abs(world.x+3.94) < .15 && abs(world.z+6.) < .30) {
			float mark = abs(world.z+6. + (world.y-1.3)*.19);
			if (abs(world.y-1.3) < .30 && fract(mark*13.) < .14) {
				color *= .67;
			}
		}
	} else if (surface_kind == 1) {
		color = vec3(.43,.36,.195) * (.83 + .22*mottling(uv*.68) + .11*grain(floor(uv*51.)));
		vec2 damp_edge = min(uv - vec2(-2.,-24.),vec2(8.,-15.) - uv);
		float damp = damp_mode == 0 ? smoothstep(0.,1.25,min(damp_edge.x,damp_edge.y)) : float(damp_mode == 2);
		color *= mix(1.,.72 + .22*mottling(uv*2.9),damp);
		ROUGHNESS = mix(.91,.69,damp);
	} else {
		vec2 tile = abs(fract(uv / 1.16)-.5);
		float seam = smoothstep(.475,.494,max(tile.x,tile.y));
		color = vec3(.56,.51,.37) * (1. - .45*seam) * (.94 + .12*mottling(uv*1.4));
	}
	ALBEDO = color;
}
