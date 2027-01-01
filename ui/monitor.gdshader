shader_type canvas_item;
render_mode unshaded;
uniform bool quiet = false;

// Tres ópticas sobre un solo atlas. Coordenadas en píxeles de la carátula.
void fragment() {
	vec2 p = UV * vec2(488.,381.);
	vec3 rgb = texture(TEXTURE,UV).rgb;
	bool upper = p.y < 190.;
	bool pool = !upper && p.x > 250.;
	vec2 start = upper ? vec2(61.,47.) : vec2(pool ? 253. : 61.,193.);
	vec2 span = upper ? vec2(371.,142.) : vec2(pool ? 174. : 186.,129.);
	vec2 q = (p-start)/span;
	vec2 edge = min(q,1.-q);
	if (!quiet && min(edge.x,edge.y)>0.) {
		float t = TIME;
		float id = upper ? 0. : (pool ? 2. : 1.);
		vec2 center = upper ? vec2(.61,.62) : vec2(.54,.58);
		float drift = sin(t*(.59+id*.11)+id*3.);
		float zoom = .044+.028*cos(t*.73+id);
		vec2 shift = (center-q)*zoom+vec2(.018*drift,.009*sin(t*.9+id));
		if (pool) {
			float water = smoothstep(.63,.81,q.y);
			shift.y += water*(.009*sin(q.y*70.+t*2.)+.006*sin(q.x*11.+q.y*47.-t*2.8));
		}
		float mask = smoothstep(.0,.062,min(edge.x,edge.y));
		// Dejar fijos los identificadores de cámara.
		mask *= max(smoothstep(.19,.28,q.y),smoothstep(77.,90.,p.x-start.x));
		float scan = fract(t*.21+id*.32);
		float band = smoothstep(.0,.006,.006-abs(q.y-scan));
		shift.x += band*.006;
		rgb = texture(TEXTURE,UV+shift*span*TEXTURE_PIXEL_SIZE*mask).rgb;
		float flicker = sin(t*3.3+id)*.033+.09*pow(.5+.5*cos(t*2.1+id),16.);
		rgb *= 1.+mask*(flicker+.065*drift+.07*band);
		if (!upper && !pool) {
			float haze = (1.-smoothstep(0.,.46,abs(q.y-.7+.09*sin(q.x*6.+t*.7))));
			rgb += vec3(.055,.061,.06)*haze*mask*(.55+.45*drift);
		}
	}
	COLOR = vec4(rgb,1.);
}
