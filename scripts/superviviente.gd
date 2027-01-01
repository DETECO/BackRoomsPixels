extends Node3D

# Una malla por articulación. Los detalles comparten material y color por vértice.
const CLOTH := "465b59"
const SHADE := "344343"
const SKIN := "bd8667"
const HAIR := "302522"
const DENIM := "37404b"
var surface := SurfaceTool.new()
var fabric := StandardMaterial3D.new()
var chest: Node3D
var head: Node3D
var hips: Array[Node3D] = []
var knees: Array[Node3D] = []
var shoes: Array[Node3D] = []
var shoulders: Array[Node3D] = []
var elbows: Array[Node3D] = []
var time := 0.0
var stride := 0.0
var motion := 0.0
var speaking := 0.0

func joint(parent: Node3D, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.position = at
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return pivot

func finish(parent: Node3D) -> void:
	surface.generate_normals()
	surface.index()
	var part := MeshInstance3D.new()
	part.mesh = surface.commit()
	part.material_override = fabric
	parent.add_child(part)
	surface.clear()

# Perfiles de abajo arriba (altura, semiancho, profundidad, desplazamiento frontal).
func form(color: String, sections: Array, x := 0.0, sides := 8) -> void:
	var rings: Array[PackedVector3Array] = []
	for section in sections:
		var ring := PackedVector3Array()
		for i in sides:
			var angle := TAU*i/sides
			ring.append(Vector3(x+section[1]*sin(angle),section[0],section[3]+section[2]*cos(angle)))
		rings.append(ring)
	surface.set_color(Color(color))
	for j in range(1,rings.size()):
		var low := rings[j-1]
		var high := rings[j]
		for i in sides:
			var k := (i+1)%sides
			for v in [low[i],high[i],low[k],low[k],high[i],high[k]]:
				surface.add_vertex(v)
	for i in range(1,sides-1):
		for v in [rings[0][0],rings[0][i],rings[0][i+1],rings[-1][0],rings[-1][i+1],rings[-1][i]]:
			surface.add_vertex(v)

func detail(color: String, x: float, y: float, z: float, w: float, h: float, d: float) -> void:
	form(color,[[y-h/2,w/2,d/2,z],[y+h/2,w/2,d/2,z]],x,6)

func _ready() -> void:
	fabric.vertex_color_use_as_albedo = true
	fabric.roughness = 1
	fabric.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	fabric.distance_fade_min_distance = .36
	fabric.distance_fade_max_distance = .95
	chest = joint(self,Vector3.ZERO)
	form(DENIM,[[-.085,.157,.101,0],[.08,.16,.115,0]])
	form(CLOTH,[[-.026,.184,.132,0],[.04,.194,.139,0],[.12,.17,.115,0],[.33,.205,.145,0],[.45,.222,.118,0],[.51,.115,.094,0]],0,10)
	form(SHADE,[[-.04,.182,.134,0],[-.008,.193,.138,0]])
	# Capucha caída, cremallera y mochila de lona.
	form(SHADE,[[.325,.12,.075,-.122],[.47,.19,.14,-.062],[.543,.145,.114,-.035]])
	form("68746a",[[.46,.144,.14,-.015],[.514,.16,.139,-.02],[.548,.114,.108,-.025]])
	form("253335",[[.01,.009,.012,.138],[.12,.009,.012,.115],[.33,.009,.012,.146],[.47,.009,.012,.12]])
	detail("ab9d80",0,.414,.137,.014,.038,.011)
	form("76523b",[[.025,.142,.078,-.18],[.08,.173,.098,-.19],[.374,.165,.09,-.18],[.443,.116,.07,-.164]])
	detail("533c32",0,.174,-.271,.288,.165,.101)
	detail("997353",0,.244,-.316,.22,.017,.02)
	detail("bca584",.055,.193,-.322,.071,.042,.01)
	for s in [-1,1]:
		form("513d30",[[.095,.018,.027,.089],[.265,.032,.028,.115],[.455,.029,.025,.105],[.486,.025,.082,.04]],s*.128)
		detail("a39071",s*.128,.308,.143,.045,.028,.013)
		detail("c4b391",s*.051,.417,.141,.008,.137,.011)
	form("9e684f",[[.479,.075,.073,.018],[.618,.071,.077,.04]])
	finish(chest)
	head = joint(chest,Vector3(0,.58,.043))
	form(SKIN,[[-.045,.049,.06,.04],[-.012,.081,.09,.022],[.06,.099,.107,.01],[.148,.094,.106,0],[.19,.071,.075,0]],0,10)
	form("795346",[[-.05,.046,.05,.046],[-.029,.068,.083,.023],[-.005,.083,.091,.022]])
	form(HAIR,[[.005,.094,.078,-.047],[.111,.112,.124,-.011],[.176,.106,.116,.002],[.208,.066,.074,0],[.214,.031,.036,0]],0,10)
	form("44312a",[[.088,.019,.019,.103],[.13,.084,.046,.088],[.179,.072,.055,.061]],.024)
	detail("372925",-.057,.117,.097,.07,.04,.042)
	for s in [-1,1]:
		detail("ac7359",s*.095,.034,.009,.031,.063,.037)
		detail("4c342c",s*.041,.085,.113,.053,.014,.017)
		detail("734d40",s*.041,.061,.112,.05,.021,.015)
		detail("241e20",s*.04,.063,.12,.025,.012,.009)
	form("ad7055",[[.016,.019,.02,.119],[.07,.01,.009,.113]])
	detail("53352e",0,-.001,.117,.064,.009,.013)
	finish(head)
	for s in [-1,1]:
		build_side(s)

func build_side(s: int) -> void:
	var hip := joint(self,Vector3(.095*s,0,0))
	hips.append(hip)
	form(DENIM,[[-.465,.072,.075,0],[-.33,.08,.086,0],[-.11,.099,.108,0],[.04,.09,.092,0]])
	finish(hip)
	var knee := joint(hip,Vector3(0,-.445,0))
	knees.append(knee)
	form(DENIM,[[-.43,.067,.066,0],[-.33,.061,.064,0],[-.136,.08,.084,-.014],[.035,.072,.079,0]])
	form("47515a",[[-.082,.069,.08,0],[-.057,.077,.081,.002],[-.04,.074,.078,0]])
	detail("272d34",0,-.4,0,.158,.041,.15)
	finish(knee)
	var shoe := joint(knee,Vector3(0,-.435,0))
	shoes.append(shoe)
	form("807664",[[-.084,.08,.15,.06],[-.061,.081,.153,.06]])
	form("352e2b",[[-.063,.081,.154,.06],[-.021,.075,.143,.055],[.041,.065,.08,0]])
	finish(shoe)
	var shoulder := joint(chest,Vector3(s*.212,.427,0))
	shoulders.append(shoulder)
	form(CLOTH,[[-.325,.063,.07,0],[-.145,.073,.083,0],[-.023,.082,.087,0],[.044,.052,.06,0]])
	finish(shoulder)
	var elbow := joint(shoulder,Vector3(0,-.289,0))
	elbows.append(elbow)
	form(CLOTH,[[-.235,.049,.053,0],[-.151,.06,.066,0],[-.055,.071,.071,0],[.028,.063,.066,0]])
	form("61716a",[[-.106,.068,.072,0],[-.09,.069,.074,0],[-.071,.067,.07,0]])
	detail(SHADE,0,-.239,0,.12,.062,.113)
	form(SKIN,[[-.405,.023,.033,.017],[-.359,.035,.049,.009],[-.307,.032,.048,0],[-.252,.027,.035,0]])
	detail("ae7659",-.029*s,-.335,.036,.032,.074,.036)
	finish(elbow)

func animate(dt: float, distance: float, turn: float, talking: bool, inspecting := false) -> void:
	time += dt
	var speed := distance/maxf(dt,.001)
	var pace := clampf((speed-1.6)/2.4,0,1)
	var cycle := lerpf(1.36,2.12,pace)
	stride = fmod(stride+distance/cycle,1.0)
	motion = lerpf(motion,clampf(speed/1.4,0,1),1-exp(-dt*15))
	speaking = lerpf(speaking,float(talking),1-exp(-dt*5))
	var breath := sin(time*2.65)
	var sway := sin(stride*TAU)*motion
	position.x = .022*sway+.011*sin(time*1.3)*(1-motion)
	position.y = .923+.019*motion*cos(stride*TAU*2)
	chest.position.y = .006*breath
	chest.rotation = Vector3(.055+.06*motion+.035*speaking+.009*breath,.10*sway,-.03*sway)
	head.rotation = Vector3(.048+.03*speaking*sin(time*5)-.05*motion,clampf(turn,-.45,.45)+.068*sin(time*1.7),-.055*speaking)
	if inspecting:
		head.rotation.x -= .47*clampf(1.0-motion,0,1)
	for i in 2:
		var side := -1 if i == 0 else 1
		var t := fmod(stride+.5*i,1.0)
		# El pie de apoyo retrocede exactamente la distancia recorrida por la cadera.
		var support := lerpf(.49,.32,pace)
		var swing := clampf((t-support)/(1-support),0,1)
		var reach := cycle*support
		var forward := cycle*(support*.5-t) if t < support else reach*(smoothstep(0,1,swing)-.5)
		var lift := sin(PI*swing)*lerpf(.105,.24,pace)
		var z := lerpf(side*.052,forward,motion)
		var down := position.y-.084-lift*motion
		var length := minf(.8799,Vector2(z,down).length())
		var bend := acos(clampf((length*length+.445*.445-.435*.435)/(.89*length),-1,1))
		hips[i].rotation.x = -atan2(z,down)-bend
		knees[i].rotation.x = bend+asin(clampf(.445*sin(bend)/.435,-1,1))
		shoes[i].rotation.x = -hips[i].rotation.x-knees[i].rotation.x+lift*motion
		shoulders[i].rotation.z = side*.132
		shoulders[i].rotation.x = .14+z*1.35+.14*motion
		elbows[i].rotation.x = -.33-.55*motion-(.42*speaking if i == 0 else .08)

# Solo pose visual. Los pies y el objetivo de navegación no cambian.
func assist(dt: float, t: float, value: int) -> void:
	var cue := 4.79+.08*posmod(value,3)
	var lean := smoothstep(3.34,4.62,t)*(1-smoothstep(5.58,6.94,t))
	var reach := smoothstep(cue,cue+.56,t)*(1-smoothstep(5.89,6.81,t))
	var nod := smoothstep(cue+.24,cue+.45,t)*(1-smoothstep(cue+.45,cue+.81,t))
	animate(dt,0,-.23*lean,t >= 5.22)
	chest.rotation.x += .27*lean
	head.rotation.x += .21*lean+.086*nod
	shoulders[0].rotation.x -= .95*reach
	shoulders[0].rotation.z -= .12*reach
	elbows[0].rotation.x += .38*reach

# La marcha sigue la distancia del recorrido. Los pies conservan el rumbo
# mientras el torso y la cabeza se vuelven en momentos distintos.
func stroll(dt: float, distance: float, t: float, gesture: int, slip: float) -> void:
	var glance := smoothstep(.25,.98,t)*(1-smoothstep(1.96,2.78,t))
	var laugh := glance*pow(sin((t-.9)*8.0),2) if gesture==2 else 0.0
	var nod := smoothstep(.89,1.13,t)*(1-smoothstep(1.13,1.49,t)) if gesture==1 else 0.0
	var point := smoothstep(3.09,3.67,t)*(1-smoothstep(4.66,5.38,t))
	var check_back := smoothstep(4.35,4.99,t)*(1-smoothstep(5.15,5.80,t))
	var talking := (t>.42 and t<2.35) or (t>3.06 and t<5.23)
	animate(dt,distance,0,talking)
	chest.rotation.y += .89*glance+.32*check_back+.14*point
	head.rotation.y += 1.23*glance+.8*check_back+.22*point
	head.rotation.x += .13*laugh+.21*nod-.13*point+.27*slip
	chest.rotation.x += .07*laugh+.13*slip
	chest.position.y -= .029*laugh
	shoulders[1].rotation.x = lerpf(shoulders[1].rotation.x,-1.65,point)
	elbows[1].rotation.x = lerpf(elbows[1].rotation.x,-.12,point)
	shoulders[1].rotation.z += .31*point
	shoulders[0].rotation.x -= .88*slip
	shoulders[1].rotation.z += .72*slip

func stumble(dt: float, t: float, value: int) -> void:
	assist(dt,t,value)
	var flinch := 1-smoothstep(3.1,3.45,t)
	var squat := smoothstep(3.02,3.28,t)*(1-smoothstep(5.05,5.95,t))
	var bend := 1.08*squat
	# Acortar la altura de la cadera según la flexión de ambas rodillas.
	position.y -= .88*(1-cos(bend))
	chest.rotation.x += .34*squat+.24*flinch
	chest.rotation.y += .18*flinch
	head.rotation.x += .15*flinch
	head.rotation.x += .23*squat-.29*smoothstep(4.42,4.9,t)*squat
	for i in 2:
		var side := -1 if i==0 else 1
		hips[i].rotation.x -= bend + (.78+.47*side)*flinch
		knees[i].rotation.x += 2*bend+(.94+.25*side)*flinch
		shoes[i].rotation.x -= bend
		shoulders[i].rotation.z += side*flinch*(.66+.32*side)
		shoulders[i].rotation.x -= flinch*(1.01-.44*side)+squat*.29
