extends RefCounted

const FILE := "user://nivel0.cfg"
const FORMAT := 1
const GENERATOR := preload("res://scripts/plano_procedural.gd")

static func read() -> Dictionary:
	var config := ConfigFile.new()
	if config.load(FILE) != OK or config.get_value("partida","formato",0) != FORMAT:
		return {}
	var snapshot: Variant = config.get_value("partida","estado",{})
	if snapshot is not Dictionary or typeof(snapshot.get("semilla")) != TYPE_INT:
		return {}
	if snapshot.get("generador") not in [1,GENERATOR.VERSION]:
		return {}
	return snapshot

static func write(snapshot: Dictionary) -> Error:
	var config := ConfigFile.new()
	config.set_value("partida","formato",FORMAT)
	config.set_value("partida","estado",snapshot)
	var error := config.save(FILE+".tmp")
	if error != OK:
		return error
	return DirAccess.rename_absolute(FILE+".tmp",FILE)
