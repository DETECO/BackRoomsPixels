extends Control

signal first_gesture
signal new_requested
signal code_requested(start: Dictionary)
const CODE := preload("res://scripts/codigo_partida.gd")
const SAVE := preload("res://scripts/partida_local.gd")
var code_page := VBoxContainer.new()
var field := LineEdit.new()
var feedback := Label.new()
var share := Button.new()
var pending_start := {}
signal saved_requested
signal play_requested
signal audition_requested(damp: bool)
signal room_requested(large: bool)

const PIXEL_FONT := preload("res://ui/VT323.ttf")
const AMBER := Color("f2cc81")
const IVORY := Color("f4ead4")

var margins := MarginContainer.new()
var home := VBoxContainer.new()
var settings := VBoxContainer.new()
var picture_settings := VBoxContainer.new()
var sound_settings := VBoxContainer.new()
var sound_scroll := ScrollContainer.new()
var picture_buttons: Array[Button] = []
var confirmation := CheckButton.new()
var reduced := CheckButton.new()
var heartbeat_slider := HSlider.new()
var confirm_new := ConfirmationDialog.new()
var status := Label.new()
var saved := Button.new()
var enter := Button.new()
var fresh := Button.new()
var credits := AcceptDialog.new()
var footer := HBoxContainer.new()
var brand := TextureRect.new()
var monitor := TextureRect.new()
var desk := TextureRect.new()
var crt := ShaderMaterial.new()
var in_session := false
var entry_title := "Mapa original"
var system_quiet := false
var adjust := Button.new()
var swap_hand := CheckButton.new()
var enable_audio := CheckButton.new()
var sliders: Array[HSlider] = []
var value_labels: Array[Label] = []
var viewport_bounds := Rect2()
var texture := GradientTexture2D.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := TextureRect.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.gradient = Gradient.new()
	texture.fill_from = Vector2(.5,0)
	texture.fill_to = Vector2(.5,1)
	backdrop.texture = texture
	add_child(backdrop)
	for visual in [brand,monitor,desk]:
		visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(visual)
	brand.texture = preload("res://ui/marca.webp")
	monitor.texture = preload("res://ui/monitor.webp")
	desk.texture = preload("res://ui/mesa.webp")
	crt.shader = preload("res://ui/monitor.gdshader")
	monitor.material = crt
	if OS.has_feature("web"):
		system_quiet = str(JavaScriptBridge.eval("String(window.matchMedia('(prefers-reduced-motion: reduce)').matches)")) == "true"
	home.item_rect_changed.connect(layout_crt)
	home.visibility_changed.connect(update_margins)
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margins)
	var content := VBoxContainer.new()
	margins.add_child(content)
	content.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(home)
	content.add_child(settings)
	content.add_child(code_page)
	home.add_theme_constant_override("separation",7)
	settings.add_theme_constant_override("separation",8)
	theme = create_theme()
	build_home()
	build_codes()
	build_settings()
	resized.connect(update_margins)
	update_margins()
	show_home(false)

func _input(event: InputEvent) -> void:
	if visible and event.is_pressed() and (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey):
		first_gesture.emit()
		set_process_input(false)

func set_safe_bounds(bounds: Rect2) -> void:
	viewport_bounds = bounds
	update_margins()

func update_margins() -> void:
	var bounds := viewport_bounds if viewport_bounds.has_area() else Rect2(Vector2.ZERO,size)
	margins.add_theme_constant_override("margin_left",roundi(bounds.position.x)+(54 if home.visible else 24))
	margins.add_theme_constant_override("margin_right",roundi(maxf(0,size.x-bounds.end.x))+(54 if home.visible else 24))
	margins.add_theme_constant_override("margin_top",roundi(bounds.position.y)+20)
	margins.add_theme_constant_override("margin_bottom",roundi(maxf(0,size.y-bounds.end.y))+26)
	sound_scroll.custom_minimum_size.y = clampf(bounds.size.y-225,235,432)

	layout_crt()

func layout_crt() -> void:
	var bounds := viewport_bounds if viewport_bounds.has_area() else Rect2(Vector2.ZERO,size)
	var available := home.global_position.y-bounds.position.y
	var width := minf(bounds.size.x,available*.89)
	var left := bounds.get_center().x-width*.5
	var top := bounds.position.y+maxf(0,(available-width*1.12)*.58)
	for visual in [brand,monitor,desk]:
		visual.visible = home.visible and width > 0
		if visual.visible:
			visual.position = Vector2(left,top).round()
			visual.size = Vector2(width,width*visual.texture.get_height()/488.).round()
			top = visual.position.y+visual.size.y
	if home.visible:
		crt.set_shader_parameter("quiet",system_quiet or Ajustes.reduced_motion)

func style_key(key: Button, small := false) -> void:
	key.add_theme_font_override("font",PIXEL_FONT)
	key.add_theme_font_size_override("font_size",20 if small else 25)
	key.custom_minimum_size.y = 44
	key.add_theme_stylebox_override("normal",box(Color.TRANSPARENT,Color.TRANSPARENT) if small else box(Color("15170ff5"),Color("68674c")))
	var focus := box(Color("1b230f"),Color("d4f48a"),2)
	focus.shadow_color = Color("bded5438")
	focus.shadow_size = 6
	for state in ["focus","hover"]:
		key.add_theme_stylebox_override(state,focus)
		key.add_theme_color_override("font_"+state+"_color",Color("e4ffab"))

func build_home() -> void:
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.hide()
	home.add_child(status)
	saved.text = "Continuar"
	saved.pressed.connect(saved_requested.emit)
	saved.hide()
	home.add_child(saved)
	confirm_new.title = "Nueva partida"
	confirm_new.dialog_text = "Se reemplazará la partida guardada."
	confirm_new.ok_button_text = "Empezar"
	confirm_new.cancel_button_text = "Cancelar"
	confirm_new.confirmed.connect(begin_confirmed)
	confirm_new.canceled.connect(func(): pending_start = {})
	add_child(confirm_new)
	fresh.text = "Nueva partida"
	fresh.pressed.connect(request_new)
	home.add_child(fresh)
	var code_key := button("Introducir código",show_codes)
	home.add_child(code_key)
	adjust.text = "Ajustes"
	adjust.pressed.connect(show_settings)
	home.add_child(adjust)
	share.pressed.connect(copy_code)
	home.add_child(share)
	for key in [saved,fresh,code_key,adjust,share]:
		style_key(key)
	share.add_theme_font_size_override("font_size",20)
	home.add_child(footer)
	enter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enter.pressed.connect(play_requested.emit)
	footer.add_child(enter)
	credits.title = "BackRoomsPixels"
	credits.dialog_text = "Diseño · Iván Vivanco\nProgramación · Codex\nDirección · Dot Peppa"
	add_child(credits)
	var info := button("Créditos",func(): credits.popup_centered())
	style_key(info,true)
	footer.add_child(info)

func request_new(start := {}) -> void:
	pending_start = start
	if FileAccess.file_exists(SAVE.FILE):
		confirm_new.popup_centered()
	else:
		begin_confirmed()

func begin_confirmed() -> void:
	var start := pending_start
	pending_start = {}
	if start.is_empty():
		new_requested.emit()
	else:
		code_requested.emit(start)

func build_codes() -> void:
	code_page.add_theme_constant_override("separation",10)
	var title := Label.new()
	title.text = "Código de partida"
	title.add_theme_font_override("font",PIXEL_FONT)
	title.add_theme_font_size_override("font_size",34)
	title.add_theme_color_override("font_color",AMBER)
	code_page.add_child(title)
	field.placeholder_text = "BRP-01-XXXX-XXXX"
	field.custom_minimum_size.y = 48
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.text_submitted.connect(func(_text: String): submit_code())
	code_page.add_child(field)
	if OS.has_feature("web"):
		code_page.add_child(button("Escribir o pegar",web_input))
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size.y = 54
	code_page.add_child(feedback)
	code_page.add_child(button("Iniciar con código",submit_code))
	code_page.add_child(button("Volver",back))

func show_codes() -> void:
	if not in_session and not str(share.get_meta("code","")).is_empty():
		if share.get_parent() != code_page:
			share.reparent(code_page,false)
			code_page.move_child(share,1)
		share.show()
	home.hide()
	code_page.show()
	field.clear()
	feedback.text = "Recrea el inicio de la partida. Las decisiones serán tuyas."
	field.grab_focus()

func web_input() -> void:
	# El teclado virtual de Godot no siempre está disponible en Safari.
	var value: Variant = JavaScriptBridge.eval("window.prompt('Código de partida', '')")
	if value is String:
		field.text = value

func submit_code() -> void:
	var start := CODE.decode(field.text)
	if start.has("error"):
		feedback.text = start.error
		field.grab_focus()
		return
	field.text = CODE.encode(start)
	request_new(start)

func set_share(data: Dictionary) -> void:
	var code := CODE.encode(data)
	share.visible = not code.is_empty()
	share.text = "Copiar  ·  "+code
	share.set_meta("code",code)

func copy_code() -> void:
	var code: String = share.get_meta("code")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""(() => {
			const value = %s;
			const manual = () => window.prompt('Selecciona y copia el código',value);
			if (!navigator.clipboard) return manual();
			navigator.clipboard.writeText(value).catch(manual);
		})()""" % JSON.stringify(code))
	else:
		DisplayServer.clipboard_set(code)

func build_settings() -> void:
	var title := Label.new()
	title.text = "Ajustes"
	title.add_theme_font_override("font",PIXEL_FONT)
	title.add_theme_font_size_override("font_size",39)
	title.add_theme_color_override("font_color",AMBER)
	settings.add_child(title)
	var tabs := HBoxContainer.new()
	var categories := ButtonGroup.new()
	for name in ["Imagen y control","Sonido"]:
		var tab := button(name,show_settings_section.bind(name == "Sonido"))
		tab.toggle_mode = true
		tab.button_group = categories
		tab.set_pressed_no_signal(name != "Sonido")
		tabs.add_child(tab)
	settings.add_child(tabs)
	settings.add_child(picture_settings)
	sound_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sound_scroll.custom_minimum_size.y = 345
	sound_scroll.follow_focus = true
	sound_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sound_scroll.add_child(sound_settings)
	settings.add_child(sound_scroll)
	build_picture_settings()
	build_sound_settings()
	sound_scroll.hide()
	settings.add_child(button("Volver",back))

func build_picture_settings() -> void:
	picture_settings.add_theme_constant_override("separation",7)
	var group := ButtonGroup.new()
	var names := ["VHS vintage","VHS moderno","Moderno nítido"]
	for i in names.size():
		var preset := button(names[i],Ajustes.set_picture.bind(i))
		preset.toggle_mode = true
		preset.button_group = group
		picture_buttons.append(preset)
		picture_settings.add_child(preset)
	confirmation.text = "Confirmar con doble toque o clic"
	confirmation.custom_minimum_size.y = 44
	confirmation.toggled.connect(Ajustes.set_double_press)
	picture_settings.add_child(confirmation)
	swap_hand.text = "Mando para mano izquierda"
	swap_hand.custom_minimum_size.y = 44
	swap_hand.toggled.connect(Ajustes.set_hand)
	picture_settings.add_child(swap_hand)
	reduced.text = "Movimiento reducido"
	reduced.custom_minimum_size.y = 44
	reduced.toggled.connect(Ajustes.set_reduced_motion)
	picture_settings.add_child(reduced)

func build_sound_settings() -> void:
	sound_settings.add_theme_constant_override("separation",5)
	var names := ["Volumen general","Pasos","Ambiente"]
	for i in names.size():
		var heading := HBoxContainer.new()
		var label := Label.new()
		label.text = names[i]
		heading.add_child(label)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value := Label.new()
		value_labels.append(value)
		heading.add_child(value)
		sound_settings.add_child(heading)
		var slider := HSlider.new()
		slider.custom_minimum_size.y = 44
		slider.max_value = 100
		slider.step = 1
		slider.value_changed.connect(change_volume.bind(i))
		slider.drag_ended.connect(func(changed: bool) -> void:
			if changed:
				Ajustes.save())
		sliders.append(slider)
		sound_settings.add_child(slider)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	row.add_child(button("Probar seca",func() -> void: audition_requested.emit(false)))
	row.add_child(button("Probar húmeda",func() -> void: audition_requested.emit(true)))
	sound_settings.add_child(row)
	var rooms := HBoxContainer.new()
	rooms.add_theme_constant_override("separation",8)
	rooms.add_child(button("Oír pasillo",func() -> void: room_requested.emit(false)))
	rooms.add_child(button("Oír sala",func() -> void: room_requested.emit(true)))
	sound_settings.add_child(rooms)
	enable_audio.text = "Sonido activado"
	enable_audio.custom_minimum_size.y = 44
	enable_audio.toggled.connect(func(active: bool) -> void: AudioServer.set_bus_mute(0,not active))
	sound_settings.add_child(enable_audio)
	var heartbeat_label := Label.new()
	heartbeat_label.text = "Latidos"
	sound_settings.add_child(heartbeat_label)
	heartbeat_slider.max_value = 100
	heartbeat_slider.step = 1
	heartbeat_slider.custom_minimum_size.y = 44
	heartbeat_slider.value_changed.connect(Ajustes.set_heartbeat)
	heartbeat_slider.drag_ended.connect(func(changed: bool) -> void:
		if changed:
			Ajustes.save())
	sound_settings.add_child(heartbeat_slider)

func button(text: String, action: Callable) -> Button:
	var control := Button.new()
	control.text = text
	control.custom_minimum_size.y = 46
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.pressed.connect(action)
	return control

func show_home(in_progress: bool) -> void:
	texture.gradient.set_color(0,Color("11130d"))
	texture.gradient.set_color(1,Color("090a06"))
	in_session = in_progress
	enter.text = "Continuar" if in_progress else entry_title
	var parent: Control = home if in_progress else footer
	if enter.get_parent() != parent:
		enter.reparent(parent,false)
	parent.move_child(enter,1 if in_progress else 0)
	style_key(enter,not in_progress)
	share.visible = in_progress and not str(share.get_meta("code","")).is_empty()
	if share.get_parent() != home and in_progress:
		share.reparent(home,false)
		home.move_child(share,footer.get_index())

	settings.hide()
	code_page.hide()
	home.show()
	show()
	Input.emulate_mouse_from_touch = true
	layout_crt()
	var primary := enter if in_progress else (saved if saved.visible else fresh)
	primary.grab_focus.call_deferred()

func show_settings() -> void:
	home.hide()
	for i in sliders.size():
		sliders[i].set_value_no_signal(Ajustes.volumes[i]*100.0)
		value_labels[i].text = "%d %%" % roundi(sliders[i].value)
	enable_audio.set_pressed_no_signal(not AudioServer.is_bus_mute(0))
	swap_hand.set_pressed_no_signal(Ajustes.left_handed)
	confirmation.set_pressed_no_signal(Ajustes.double_press)
	reduced.set_pressed_no_signal(Ajustes.reduced_motion)
	heartbeat_slider.set_value_no_signal(Ajustes.heartbeat_volume*100.0)
	picture_buttons[Ajustes.picture].set_pressed_no_signal(true)
	settings.show()
	show_settings_section(sound_scroll.visible)

func show_settings_section(sound: bool) -> void:
	sound_scroll.visible = sound
	picture_settings.visible = not sound
	texture.gradient.set_color(0,Color(.049,.040,.025,.67 if sound else .10))
	texture.gradient.set_color(1,Color(.034,.027,.016,.99))
	if sound:
		sliders[0].grab_focus()
	else:
		picture_buttons[Ajustes.picture].grab_focus()

func back() -> void:
	Ajustes.save()
	show_home(in_session)

func resume_game() -> void:
	hide()
	Input.emulate_mouse_from_touch = false

func change_volume(value: float, index: int) -> void:
	Ajustes.set_volume(index,value/100)
	value_labels[index].text = "%d %%" % roundi(value)

func create_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 16
	for type in ["Label","Button","CheckButton"]:
		result.set_color("font_color",type,IVORY)
	result.set_color("font_hover_color","Button",Color("fff7dc"))
	result.set_color("font_pressed_color","Button",Color("20180c"))
	result.set_stylebox("normal","Button",box(Color("211a10"),Color("76603b")))
	result.set_stylebox("hover","Button",box(Color("392d1a"),AMBER))
	result.set_stylebox("pressed","Button",box(AMBER,AMBER))
	result.set_stylebox("focus","Button",box(Color.TRANSPARENT,Color("f1d69a"),2))
	result.set_stylebox("slider","HSlider",box(Color("332a1c"),Color("6f5c3a")))
	result.set_stylebox("grabber_area","HSlider",box(Color("937446"),Color("937446")))
	result.set_stylebox("grabber_area_highlight","HSlider",box(Color("d4a964"),Color("d4a964")))
	return result

func box(fill: Color, border: Color, stroke := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(stroke)
	style.set_corner_radius_all(4)
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	style.content_margin_left = 11
	style.content_margin_right = 11
	return style
