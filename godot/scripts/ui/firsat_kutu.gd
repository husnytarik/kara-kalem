extends PanelContainer
# Sol üstte, hedef kutusunun altında: bekletilen karar kartı ve süresi işleyen işler (geri sayım + Git).

var oyun: Node
var sokak: Node
var arayuz: CanvasLayer
var ust: Control           # altına yerleşeceğimiz hedef kutusu

const Tema := preload("res://scripts/ui/tema.gd")
const EN_COK := 4

var _v: VBoxContainer
var _imza := ""
var _satirlar: Array = []  # [{id, baslik: Label, sure: Label}]
var _bekle := 0.0

func _ready() -> void:
	add_theme_stylebox_override("panel", Tema.hud_panel("panel_cerceve", 24, 20))
	theme = Tema.tema()
	custom_minimum_size = Vector2(300, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_v = VBoxContainer.new()
	_v.add_theme_constant_override("separation", 4)
	add_child(_v)
	visible = false

func _process(_d: float) -> void:
	if oyun == null or ust == null:
		return
	position = Vector2(ust.position.x, ust.position.y + ust.size.y + 4.0)
	var simdi := Time.get_ticks_msec() / 1000.0
	if simdi < _bekle:
		return
	_bekle = simdi + 0.2
	var l: Array = oyun.firsat_k.liste().duplicate()
	l.sort_custom(func(a, b): return a["son"] < b["son"])
	l = l.slice(0, EN_COK)
	var kart: String = oyun.yol["bekleyen"] if oyun.yol.get("ertele", false) else ""
	visible = ust.visible and (kart != "" or not l.is_empty())
	if not visible:
		_imza = ""
		return
	var imza := str([kart, l.map(func(e): return e["id"])])
	if imza != _imza:
		_imza = imza
		_kur(kart, l)
	for s in _satirlar:
		if s["id"] < 0:
			s["sure"].text = "cevap için %s kaldı" % oyun.firsat_k.sure_yazi(oyun.kart_k.kalan_dk())
			continue
		var e: Dictionary = oyun.firsat_k.bul(s["id"])
		if e.is_empty():
			continue
		s["sure"].text = oyun.firsat_k.zaman_yazi(e)
		var acil: bool = e["son"] - oyun.t < 180 or (e["tip"] == "firsat" and oyun.firsat_k.acik(e))
		s["sure"].add_theme_color_override("font_color", Color("f0a050") if acil else Color("b8a888"))

func _kur(kart: String, l: Array) -> void:
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()
	_satirlar = []
	reset_size()
	if kart != "":
		_satir(-1, oyun.kart_k.baslik(kart), Color("e0b050"), "Aç", func(): arayuz.kart_ac(kart))
	for e in l:
		var id: int = e["id"]
		var renk := Color("e0705a") if e["tip"] == "talep" else Color("9fd08a")
		_satir(id, "%s · %s" % [oyun.firsat_k.ad(e), oyun.firsat_k.yer_ad(e)], renk, "Git", func():
			var k: Dictionary = oyun.firsat_k.bul(id)
			if not k.is_empty():
				sokak.firsat_git(k))

func _satir(id: int, baslik: String, renk: Color, dugme: String, fn: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_v.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var b := _yazi(v, 13, renk)
	b.text = baslik
	var s := _yazi(v, 12, Color("b8a888"))
	var d := Button.new()
	d.text = dugme
	d.focus_mode = Control.FOCUS_NONE
	d.add_theme_font_size_override("font_size", Tema.boyut(13))
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.pressed.connect(fn)
	h.add_child(d)
	_satirlar.append({"id": id, "sure": s})

func _yazi(ebeveyn: Node, boyut: int, renk: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", Tema.boyut(boyut))
	l.add_theme_color_override("font_color", renk)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2(190, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ebeveyn.add_child(l)
	return l
