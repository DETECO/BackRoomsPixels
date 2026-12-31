extends RefCounted

# BRP-01 conserva la generación de C2.1. Siete cifras en base 32 y un control.
const DIGITS := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const MAX_ROOT := 2147483647

static func checksum(payload: String) -> String:
	var check := 1
	for digit in payload:
		check = (check*3 + DIGITS.find(digit)) % 32
	return DIGITS[check]

static func encode(data: Dictionary) -> String:
	var root: int = data.get("semilla",-1)
	var revision: int = data.get("generador",0)
	if root < 0 or root > MAX_ROOT or revision not in [1,2]:
		return ""
	var mode := (revision-1)*2 + int(data.get("encuentro") is Dictionary)
	var value := (mode << 31) | root
	var payload := ""
	for i in 7:
		payload = DIGITS[value & 31] + payload
		value >>= 5
	return "BRP-01-"+payload.left(4)+"-"+payload.substr(4)+checksum(payload)

static func decode(raw: String) -> Dictionary:
	var code := raw.strip_edges().to_upper().replace(" ","").replace("-","")
	if not code.begins_with("BRP") or code.length() != 13:
		return {"error":"Usa el formato BRP-01-XXXX-XXXX."}
	if code.substr(3,2) != "01":
		return {"error":"Versión de código no compatible."}
	var payload := code.substr(5,7)
	var value := 0
	for digit in payload:
		var index := DIGITS.find(digit)
		if index < 0:
			return {"error":"Carácter inválido. Evita I, L, O y U."}
		value = (value << 5) | index
	if checksum(payload) != code.right(1):
		return {"error":"El código no coincide. Revisa las cifras."}
	var mode := value >> 31
	if mode > 3:
		return {"error":"Modo de partida no compatible."}
	var start := {"semilla":value & MAX_ROOT,"generador":1+(mode >> 1)}
	if mode & 1:
		start.encuentro = {}
	return start

# Flujo reservado para el catálogo futuro, independiente de las tiradas del plano.
static func identity_seed(root: int) -> int:
	return (root*1664525 + 1013904223) & MAX_ROOT
