extends Node3D

# Decorados temporales. Solo se construye el elegido para esta partida.
enum Site { OFFICE, GARAGE, YARD }
const LINES := [
	[["¿Otra vez por las escaleras?", "Mira, ya arreglaron la luz."],
	 ["¿Trajiste el café esta vez?", "¿Viste esa luz del fondo?"]],
	[["¿Dónde dejamos el auto?", "Allá, junto a la barrera."],
	 ["Te dije que era el otro piso.", "Mira, se levantó sola."]],
	[["¿Un atajo por aquí? Ya, claro.", "Mira la luz del portón."],
	 ["La última vez nos perdimos.", "Es por ahí, por el portón."]]
]
const STEEL := Color("24323c")
const SAFETY := Color("e1a02e")
var site: int
var phrases: Array
var gesture: int
var signal_light: StandardMaterial3D
var barrier: Node3D
var light: OmniLight3D

func build(value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = value ^ 0x46524f4e54
	site = rng.randi_range(0,2)
	phrases = LINES[site][rng.randi_range(0,1)]
	gesture = rng.randi_range(0,2)
	match site:
		Site.OFFICE: build_hall()
		Site.GARAGE: garage()
		Site.YARD: yard()
	var z := -8.66 if site == Site.OFFICE else -9.76
	box(Vector3(-.74,2.59,z),Vector3(.56,.22,.09),STEEL)
	signal_light = box(Vector3(-.74,2.59,z+.05),Vector3(.48,.14,.04),Color("4b524e")).mesh.material
	signal_light.emission_enabled = true
	light = lamp(Vector3(-.74,2.45,z+.38),Color("a4eeca"),2.2,.5)

func incident(t: float) -> void:
	var glow := (1.0-smoothstep(4.24,4.63,t))*.85+smoothstep(4.92,5.32,t)
	signal_light.emission = Color("79ffb0")*glow
	light.light_energy = glow*.8
	if barrier != null:
		barrier.rotation.z = smoothstep(2.69,5.1,t)*.51

func box(at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = .72
	mesh.material = paint
	part.mesh = mesh
	part.position = at
	add_child(part)
	return part

func lamp(at: Vector3, tint: Color, reach: float, energy: float) -> OmniLight3D:
	var source := OmniLight3D.new()
	source.position = at
	source.light_color = tint
	source.omni_range = reach
	source.light_energy = energy
	add_child(source)
	return source

func garage() -> void:
	box(Vector3(0,-.08,-3),Vector3(16,.16,18),Color("53545a"))
	box(Vector3(0,2.98,-3),Vector3(16,.16,18),Color("46474a"))
	box(Vector3(0,1.5,-10),Vector3(16,3,.24),Color("66645e"))
	for side in [-1,1]:
		box(Vector3(side*1.66,.005,-3),Vector3(.09,.01,17),SAFETY)
		box(Vector3(side*1.96,2.67,-3),Vector3(.13,.13,17),Color("9d3529"))
		for z in [1,-3,-7]:
			var x: float = side*2.48
			box(Vector3(x,1.45,z),Vector3(.68,2.9,.68),Color("9d9583"))
			box(Vector3(x,.74,z),Vector3(.70,1.48,.70),SAFETY)
			for h in [.17,.54,1.26]:
				box(Vector3(x,h,z),Vector3(.72,.16,.72),STEEL)
			box(Vector3(side*4.8,.006,z),Vector3(5,.012,.08),Color("e6e2cb"))
	for z in [1,-3,-7]:
		box(Vector3(0,2.77,z),Vector3(14,.28,.36),Color("393839"))
		var strip := box(Vector3(0,2.59,z),Vector3(1.64,.05,.13),Color.WHITE)
		strip.mesh.material.emission_enabled = true
		strip.mesh.material.emission = Color("ffdaa3")
		lamp(Vector3(0,2.32,z),Color("ffc284"),5.1,1.55)
	box(Vector3(-1.63,.54,-9.08),Vector3(.39,1.08,.44),Color("d66221"))
	barrier = Node3D.new()
	add_child(barrier)
	barrier.position = Vector3(-1.63,1,-9.08)
	var arm := box(Vector3(1.55,0,0),Vector3(3.1,.13,.085),Color.WHITE)
	arm.reparent(barrier,false)
	for i in 5:
		var band := box(Vector3(.28+i*.61,0,0),Vector3(.3,.14,.09),Color("ae201a"))
		band.reparent(barrier,false)

func yard() -> void:
	# Cielo de tarde limitado a este decorado, sin tocar el entorno del nivel.
	var sky := box(Vector3(0,9,-24),Vector3(90,42,1),Color("bfd8e7"))
	sky.mesh.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box(Vector3(0,-.07,-3),Vector3(20,.14,24),Color("867d71"))
	box(Vector3(0,1.4,-10),Vector3(6,2.8,.2),Color("596471"))
	for i in 13:
		box(Vector3(0,.21+i*.202,-9.875),Vector3(5.9,.035,.08),STEEL)
	for side in [-1,1]:
		box(Vector3(side*1.78,.007,-3),Vector3(.10,.01,17),Color("f6ce72"))
		box(Vector3(side*2.64,1.64,-10),Vector3(.25,3.28,.5),STEEL)
		var color := Color("a6472b") if side==1 else Color("27617c")
		var x: float = side*3.68
		box(Vector3(x,1.34,-1.5),Vector3(2.25,2.68,12.4),color)
		for i in 24:
			box(Vector3(side*2.54,1.32,4.32-i*.51),Vector3(.10,2.54,.29),color.darkened(.27))
		for h in [.12,2.59]:
			box(Vector3(side*2.52,h,-1.5),Vector3(.12,.12,12.4),STEEL)
		box(Vector3(side*5.5,3.0,-13),Vector3(7,6,4),Color("ae937d"))
		for floor_id in 2:
			for i in 5:
				box(Vector3(side*(2.54+i),3.5+floor_id*1.48,-10.95),Vector3(.68,.83,.06),STEEL)
	for x in [-1.4,-.3]:
		box(Vector3(x,3.44,-16),Vector3(.47,6.88,.45),Color("b47a61"))
		box(Vector3(x,6.45,-16),Vector3(.49,.42,.47),Color("ebd5b9"))
	for z in [-4,-8]:
		box(Vector3(0,4.82,z),Vector3(13,.036,.04),STEEL)
	for z in [0,-5,-9]:
		lamp(Vector3(-1.35,3.8,z),Color("ffe4c0"),7.4,2.65)
		lamp(Vector3(2,2.7,z),Color("aaccee"),5.5,1.1)

# Vestíbulo de oficinas. La cámara del jugador conserva su pose de guardado.
func build_hall() -> void:
	var glass := Color("94b6ca")
	var metal := Color("26353e")
	box(Vector3(0,-.06,-3),Vector3(6,.12,16),Color("819097"))
	box(Vector3(0,3.26,-3),Vector3(6,.12,16),Color("cad4da"))
	box(Vector3(0,1.6,-9),Vector3(6,3.2,.1),Color("abbcc1"))
	box(Vector3(2.85,1.6,-3),Vector3(.1,3.2,14),Color("a1b1b5"))
	for i in range(-3,4):
		box(Vector3(i*.84,.001,-3),Vector3(.018,.003,14),metal)
	for i in range(12):
		box(Vector3(0,.001,2-i),Vector3(6,.003,.018),metal)
	for i in range(5):
		var z := 1.0-2.2*i
		box(Vector3(-2.8,1.6,z),Vector3(.12,3.2,2.2),glass)
		var window: MeshInstance3D = get_child(-1)
		window.mesh.material.emission_enabled = true
		window.mesh.material.emission = Color("779eb4")
		box(Vector3(-2.67,1.6,z-1.1),Vector3(.16,3.2,.1),metal)
		box(Vector3(2.75,1.08,z),Vector3(.15,.18,2.2),Color("245471"))
		box(Vector3(0,3.14,z),Vector3(.28,.05,1.52),Color.WHITE)
		var lamp: MeshInstance3D = get_child(-1)
		lamp.mesh.material.emission_enabled = true
		lamp.mesh.material.emission = Color("dceffd")
	# Alféizar, juntas y travesaños para que se perciba el avance lateral.
	box(Vector3(-2.64,.34,-3.4),Vector3(.26,.68,11),Color("747f89"))
	box(Vector3(-2.60,.71,-3.4),Vector3(.32,.05,11),metal)
	box(Vector3(-2.69,2.51,-3.4),Vector3(.1,.056,11),metal)
	box(Vector3(2.77,.09,-3.4),Vector3(.1,.18,11),metal)
	box(Vector3(0,2.4,-8.85),Vector3(2.14,.08,.12),metal)
	for side in [-1,1]:
		box(Vector3(.52*side,1.16,-8.89),Vector3(1.01,2.32,.12),metal)
		box(Vector3(.52*side,1.41,-8.8),Vector3(.85,1.56,.06),glass)
		box(Vector3(.15*side,1.08,-8.72),Vector3(.04,.46,.06),Color.WHITE)
	for i in 4:
		var z := -2.8-i*.82
		box(Vector3(2.15,.46,z),Vector3(.7,.12,.76),Color("255678"))
		box(Vector3(2.47,.8,z),Vector3(.11,.6,.76),Color("255678"))
		box(Vector3(2.15,.2,z),Vector3(.14,.4,.46),metal)
	for z in [0,-4,-7]:
		var source := OmniLight3D.new()
		source.position = Vector3(-1.55,2.14,z)
		source.light_color = Color("d8f0ff")
		source.omni_range = 6
		source.light_energy = 1.65
		add_child(source)
