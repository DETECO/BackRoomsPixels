extends RefCounted

# Cada rama incluye el silencio (índice cero). Los destinos esperan su contexto.
const NODES := {
	"despertar":{"requires":[],"text":["Te desmayaste. ¿Me oyes?", "Sí. Gracias", "¿Dónde estamos?"],
		"branches":[{"to":"ruido"},{"to":"ruido","trust":1,"say":"Despacio. Te ayudo."},{"to":"ruido","say":"No sé. Antes había una escalera."}]},
	"ruido":{"requires":["despertar"],"text":["¿Oíste eso detrás de mí?", "Espera un poco", "Sigue conmigo"],
		"branches":[{"to":"ruta"},{"to":"ruta","wait":4.0,"say":"Me quedo aquí un momento."},{"to":"ruta","trust":1,"say":"Voy detrás de ti."}]},
	"ruta":{"requires":["ruido"],"text":["Hay otro camino. ¿Vamos juntos?", "Vamos juntos", "Voy por mi cuenta"],
		"branches":[{"to":"aviso"},{"to":"aviso","trust":1,"say":"No nos perdamos de vista."},{"to":"","flag":"solo","say":"Está bien. Me quedo aquí."}]},
	"aviso":{"requires":["ruta"],"text":["¡Espera! No te veo bien.", "Aquí estoy", "Te espero adelante"],
		"branches":[{"to":""},{"to":"","trust":1,"say":"Ya te veo."},{"to":"","say":"¡No te alejes!"}]},
	"hallazgo":{"requires":["despertar"],"text":["Ya volví. ¿Te cuento qué vi?", "Cuéntame", "Ahora no"],
		"branches":[{"to":"ruido"},{"to":"ruido","flag":"compartido"},{"to":"ruido"}]},
}

static func valid(graph: Dictionary) -> bool:
	for id in graph:
		var node: Dictionary = graph[id]
		if node.get("text",[]).size()!=3 or node.get("branches",[]).size()!=3:
			return false
		for required in node.requires:
			if not graph.has(required) or required == id:
				return false
		for edge in node.branches:
			if not edge.has("to") or (edge.to != "" and not graph.has(edge.to)):
				return false
		if node.branches[0].size()!=1:
			return false
	return true

static func available(id: String, replies: Dictionary) -> bool:
	if not NODES.has(id) or replies.has(id):
		return false
	for required in NODES[id].requires:
		if not replies.has(required):
			return false
	return true
