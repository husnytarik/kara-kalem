extends CanvasLayer
# Sinematik altyapısı: siyah bantlar, altyazı ve kareden kareye süzülen kamera. Oyun bu sırada durur.
# Kullanım: sinema.oynat(sokak, [kare, kare, ...])
#   kare = {"poz": Vector3, "mesafe": float, "yaw": float, "pitch": float, "sure": saniye, "yazi": String, "donme": rad/sn}
# Tıklama, Boşluk veya Esc sahneyi geçer.

const Tema := preload("res://scripts/ui/tema.gd")
const BANT := 90.0

signal bitti

var sokak: Node
var kareler: Array = []
var _i := 0
var _gecen := 0.0
var _son_us := 0
var _yazi: Label
var _once := {}
var _kapandi := false

static func oynat(s: Node, k: Array) -> CanvasLayer:
	var n: CanvasLayer = load("res://scripts/ui/sinema.gd").new()
	n.sokak = s
	n.kareler = k
	s.add_child(n)
	return n

func _ready() -> void:
	layer = 50
	if kareler.is_empty():
		queue_free()
		return
	var kok := Control.new()
	kok.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kok.mouse_filter = Control.MOUSE_FILTER_STOP
	kok.theme = Tema.tema()
	kok.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			kapat())
	add_child(kok)
	for ust in [true, false]:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if ust else Control.PRESET_BOTTOM_WIDE)
		if ust:
			b.offset_bottom = BANT
		else:
			b.offset_top = -BANT
		kok.add_child(b)
	_yazi = Label.new()
	_yazi.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_yazi.offset_top = -BANT
	_yazi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_yazi.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_yazi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_yazi.add_theme_font_size_override("font_size", 24)
	_yazi.add_theme_color_override("font_color", Color(0.94, 0.9, 0.8))
	kok.add_child(_yazi)
	var gec := Label.new()
	gec.text = "Geçmek için tıkla"
	gec.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	gec.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	gec.offset_top = 32
	gec.offset_right = -24
	gec.modulate = Color(1, 1, 1, 0.45)
	kok.add_child(gec)
	var kam: Node3D = sokak.kamera
	_once = {"yaw": kam.rotation.y, "arayuz": sokak.arayuz.visible}
	sokak.arayuz.modal = true
	sokak.arayuz.visible = false
	sokak.modal_duraklat(true)
	# sahnede görüş sisi ve grup etiketleri olmasın
	_once["sis"] = sokak.gorus.acik
	_sis_ayarla(false)
	for g in sokak.gruplar.liste:
		(g["dugum"] as Node3D).visible = false
	_son_us = Time.get_ticks_usec()
	_uygula(0.0)

func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		if e.pressed and e.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
			kapat()
		get_viewport().set_input_as_handled()

func _process(_d: float) -> void:
	if _kapandi or kareler.is_empty():
		return
	var simdi := Time.get_ticks_usec()
	var dt := minf(0.1, float(simdi - _son_us) / 1000000.0)   # gerçek süre: oyun durduğu için delta sıfır
	_son_us = simdi
	_gecen += dt
	var k: Dictionary = kareler[_i]
	if _gecen >= float(k.get("sure", 4.0)):
		_gecen = 0.0
		_i += 1
		if _i >= kareler.size():
			kapat()
			return
	_uygula(_gecen)

func _uygula(gecen: float) -> void:
	var k: Dictionary = kareler[_i]
	var sure: float = k.get("sure", 4.0)
	var o: Dictionary = kareler[maxi(0, _i - 1)]
	var a := smoothstep(0.0, 1.0, clampf(gecen / (sure * 0.6), 0.0, 1.0))   # önceki kareden süzülerek gel
	var poz: Vector3 = (o["poz"] as Vector3).lerp(k["poz"], a)
	sokak.kamera.sinema = {
		"poz": poz,
		"mesafe": lerpf(o.get("mesafe", 80.0), k.get("mesafe", 80.0), a) - gecen * 1.5,
		"yaw": lerp_angle(o.get("yaw", 0.0), k.get("yaw", 0.0), a) + float(k.get("donme", 0.04)) * gecen,
		"pitch": lerpf(o.get("pitch", -0.8), k.get("pitch", -0.8), a),
	}
	_yazi.text = k.get("yazi", "")
	_yazi.modulate.a = clampf(minf(gecen / 0.6, (sure - gecen) / 0.5), 0.0, 1.0)

func _sis_ayarla(acik: bool) -> void:
	sokak.gorus.acik = acik
	sokak.gorus.guncelle()
	sokak.gorus._gorunurluk()

func kapat() -> void:
	if _kapandi:
		return
	_kapandi = true
	var kam: Node3D = sokak.kamera
	kam.sinema = {}
	kam.sinema_bitti(float(_once["yaw"]))
	sokak.arayuz.visible = _once["arayuz"]
	sokak.arayuz.modal = false
	sokak.modal_duraklat(false)
	_sis_ayarla(_once["sis"])
	bitti.emit()
	queue_free()
