extends SceneTree

const CODE := preload("res://scripts/codigo_partida.gd")
const GEN := preload("res://scripts/plano_procedural.gd")
const SAVE := preload("res://scripts/partida_local.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func run() -> void:
	if FileAccess.file_exists(SAVE.FILE):
		quit(2)
		return
	for value in [0,42,98,99,117,2147483647]:
		for revision in [1,2]:
			for active in [false,true]:
				var start := {"semilla":value,"generador":revision}
				if active:
					start.encuentro = {}
				var code := CODE.encode(start)
				var decoded := CODE.decode(code.to_lower().replace("-",""))
				check(decoded == start,"Ida y vuelta "+code)
				var a := GEN.new(value,revision)
				var b := GEN.new(decoded.semilla,decoded.generador)
				check(a.rooms == b.rooms and a.columns == b.columns and a.corridors == b.corridors and a.tags == b.tags and a.reserved == b.reserved and a.exit_room == b.exit_room and a.exit_wall == b.exit_wall,"Plano "+code)
				check(CODE.identity_seed(value)==CODE.identity_seed(decoded.semilla),"Identidad")
				for index in [7,8,9,10,12,13,14,15]:
					var typo := code
					typo[index] = "1" if code[index]=="0" else "0"
					check(CODE.decode(typo).has("error"),"Cambio no detectado")
				if value == 98 and active and revision == 2:
					print(code)
	for raw in ["","BRP-01","BRP-02-1234-5678","BRP-01-IOUL-5678"]:
		check(CODE.decode(raw).has("error"),"Entrada inválida "+raw)
	var scene = load("res://scenes/nivel_0.tscn").instantiate()
	var start := {"semilla":98,"generador":2,"encuentro":{}}
	scene.next_snapshot = CODE.decode(CODE.encode(start))
	root.add_child(scene)
	check(scene.companion.question=="despertar" and scene.chart.visited.size()==1,"Inicio")
	scene.handle_key(KEY_1)
	scene.open_menu()
	var saved := SAVE.read()
	check(CODE.encode(saved)==CODE.encode(start) and saved.encuentro.respuestas.despertar==1,"Separar progreso")
	scene.menu.show_codes()
	scene.menu.field.text = CODE.encode({"semilla":117,"generador":1})
	scene.menu.submit_code()
	check(scene.menu.confirm_new.visible,"Confirmación ausente")
	scene.menu.confirm_new.canceled.emit()
	check(SAVE.read()==saved and scene.menu.pending_start.is_empty(),"Cancelación")
	scene.free()
	await create_timer(.4).timeout
	print("Errores: ",failures)
	quit(1 if failures else 0)
