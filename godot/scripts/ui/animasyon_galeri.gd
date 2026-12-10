extends CanvasLayer
# F8: karakterin tüm animasyonlarını oyunda izle. Listeden seç, fareyle döndür, Esc/F8 kapatır.

var _km: Node3D
var _liste: ItemList
var _kok: Node3D
var _kam: Camera3D
var _etiket: Label

func _init() -> void:
	layer = 90
	var ar := ColorRect.new()
	ar.color = Color(0.06, 0.06, 0.08, 0.96)
	ar.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ar)
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 12)
	ar.add_child(hb)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_child(svc)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	svc.add_child(sv)
	_kok = Node3D.new()
	sv.add_child(_kok)
	_kam = Camera3D.new()
	_kam.position = Vector3(0, 1.1, 3.6)
	_kam.fov = 40
	sv.add_child(_kam)
	var isik := DirectionalLight3D.new()
	isik.rotation_degrees = Vector3(-40, 30, 0)
	sv.add_child(isik)
	var we := WorldEnvironment.new()
	var en := Environment.new()
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color(0.16, 0.17, 0.2)
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color(0.6, 0.6, 0.6)
	we.environment = en
	sv.add_child(we)
	var zemin := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	zemin.mesh = pm
	sv.add_child(zemin)
	_km = load("res://scripts/characters/karakter_model.gd").new()
	_kok.add_child(_km)
	_km.kur("res://assets/characters/base/BaseCharacter.glb", 1.8, false)
	_km.rotation.y = deg_to_rad(25)   # yuz_donus modelin kendisinde; model kameraya bakmıyor olabilir, sürükle
	var sag := VBoxContainer.new()
	sag.custom_minimum_size = Vector2(380, 0)
	hb.add_child(sag)
	_etiket = Label.new()
	_etiket.text = "Animasyonlar (F8/Esc: kapat)"
	sag.add_child(_etiket)
	_liste = ItemList.new()
	_liste.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sag.add_child(_liste)
	for n in _km.oynatici.get_animation_list():
		if n != "RESET":
			_liste.add_item(String(n).replace("GR_BC_", ""))
			_liste.set_item_metadata(_liste.item_count - 1, n)
	_liste.item_selected.connect(_sec)
	svc.gui_input.connect(func(e):
		if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_km.rotation.y += e.relative.x * 0.01)
	if _liste.item_count > 0:
		var i := maxi(0, _bul("Stand_Idle_None"))
		_liste.select(i)
		_sec(i)

func _bul(ad: String) -> int:
	for i in _liste.item_count:
		if _liste.get_item_text(i) == ad:
			return i
	return -1

func _sec(i: int) -> void:
	var n: String = _liste.get_item_metadata(i)
	var a: Animation = _km.oynatici.get_animation(n)
	a.loop_mode = Animation.LOOP_LINEAR
	_km.oynatici.speed_scale = 1.0
	_km._oyna(n, 0.15)
	_etiket.text = "%s  (%.1f sn)   — sürükle: döndür · F8/Esc: kapat" % [String(n).replace("GR_BC_", ""), a.length]

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and (e.keycode == KEY_F8 or e.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		queue_free()
