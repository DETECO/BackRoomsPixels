shader_type spatial;
uniform int surface_kind;
varying vec3 world;

float grain(vec2 p) {
	return fract(52.982 * fract(dot(p, vec2(.06711,.005837))));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 uv = world.xz;
	vec3 color;
	ROUGHNESS = .91;
	if (surface_kind == 0) {
		uv = vec2(world.x + world.z, world.y);
		vec2 p = floor(uv * 48.) / 48.;
		float zig = abs(fract(p.x * 2.) - .5);
		float band = step(.48, fract(p.y * 3. + zig));
		color = mix(vec3(.84,.63,.22), vec3(.57,.38,.095), band);
		color *= .58 + .42 * smoothstep(0., .36, min(world.y,3.-world.y));
		// Four staggered cuts in the paper beside the dark passage.
		if (world.z > -.01 && world.x < -1.5) {
			float cut = p.x + 2.38 - (p.y-1.2)*.33;
			float tip = abs(p.y-1.32) + abs(cut-.21)*.45;
			if (cut > 0. && cut < .47 && tip < .48 && fract(cut*8.) < .54-tip) {
				color *= .075;
			}
		}
		if (world.y < .135) {
			color = vec3(.18,.093,.038) + .08 * step(.11,world.y);
		}
	} else if (surface_kind == 1) {
		color = vec3(.34,.218,.102);
		float wet = sin(uv.y*2.+sin(uv.x*4.)) + sin(uv.x*3.) + grain(floor(uv*32.));
		if (wet > 1.1) {
			ROUGHNESS = .18;
			color *= .64;
		}
	} else {
		vec2 tile = fract(uv * vec2(1.,1.5));
		color = vec3(.55,.49,.35) * (.27 + .73 * step(.027,min(tile.x,tile.y)));
	}
	ALBEDO = color * (.65 + grain(floor(uv*54.))*.55 + grain(floor(uv*6.))*.18);
}
