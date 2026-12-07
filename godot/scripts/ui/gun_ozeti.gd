extends Control
# Gün sonu özeti: son özetten bu yana kasaya giren-çıkan para ve önemli olaylar. Sabah kendiliğinden açılır.

const Tema := preload("res://scripts/ui/tema.gd")
const KAGIT := Color(0.93, 0.89, 0.78)
const MUREKKEP := Color(0.13, 0.1, 0.07)
const SOLUK := Color(0.4, 0.34, 0.26)
const IYI := Color(0.12, 0.38, 0.14)
const KOTU := Color(0.62, 0.12, 0.12)
const UYARI := Color(0.55, 0.36, 0.05)

var oyun: Node
var arayuz: Node

func kur(o: Node, a: Node) -> void:
	oyun = o
	arayuz = a
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Tema.tema()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var kutu := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = KAGIT
	sb.border_color = Color(0.25, 0.2, 0.14)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(18)
	kutu.add_theme_stylebox_override("panel", sb)
	kutu.custom_minimum_size = Vector2(620, 560)
	kutu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	kutu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	kutu.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(kutu)
	var dik := VBoxContainer.new()
	dik.add_theme_constant_override("separation", 8)
	kutu.add_child(dik)
	_yaz(dik, "Günün özeti", 28, MUREKKEP)
	_yaz(dik, "%s · %s" % [oyun.tarih_yazi(), oyun.gaz_k.hava_yazi()], 14, SOLUK)
	var kaydir := ScrollContainer.new()
	kaydir.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kaydir.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dik.add_child(kaydir)
	var ic := VBoxContainer.new()
	ic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kaydir.add_child(ic)
	_para(ic)
	_olaylar(ic)
	var alt := HBoxContainer.new()
	alt.add_theme_constant_override("separation", 8)
	dik.add_child(alt)
	var oto := CheckBox.new()
	oto.text = "Her sabah göster"
	oto.button_pressed = not oyun.kasa_def.get("ozet_kapali", false)
	oto.focus_mode = Control.FOCUS_NONE
	for d in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		oto.add_theme_color_override(d, MUREKKEP)
	for d in ["normal", "pressed", "hover", "hover_pressed"]:   # temanın koyu düğme zemini kâğıtta okunmaz
		oto.add_theme_stylebox_override(d, StyleBoxEmpty.new())
	oto.toggled.connect(func(acik): oyun.kasa_def["ozet_kapali"] = not acik)
	oto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	alt.add_child(oto)
	var kapat := Button.new()
	kapat.text = "Güne başla"
	kapat.focus_mode = Control.FOCUS_NONE
	kapat.pressed.connect(func(): arayuz.ozet_kapandi())
	alt.add_child(kapat)

func _yaz(ebeveyn: Node, metin: String, punto: int, renk: Color) -> Label:
	var l := Label.new()
	l.text = metin
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", punto)
	l.add_theme_color_override("font_color", renk)
	ebeveyn.add_child(l)
	return l

func _satir(ebeveyn: Node, sol: String, sag: String, renk: Color) -> void:
	var h := HBoxContainer.new()
	ebeveyn.add_child(h)
	_yaz(h, sol, 15, MUREKKEP)
	var l := _yaz(h, sag, 15, renk)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _para(ic: Node) -> void:
	var O: Dictionary = oyun.kasa_def.get("ozet", {})
	var gelir := _grupla(O.get("g", {}))
	var gider := _grupla(O.get("c", {}))
	var gt := 0.0
	var ct := 0.0
	for k in gelir:
		gt += gelir[k]
	for k in gider:
		ct += gider[k]
	_yaz(ic, "Kasa", 19, MUREKKEP)
	for blok in [[gelir, "+", IYI], [gider, "−", KOTU]]:
		var d: Dictionary = blok[0]
		var ks: Array = d.keys()
		ks.sort_custom(func(a, b): return d[a] > d[b])
		for k in ks:
			if d[k] >= 0.5:
				_satir(ic, k, "%s%s" % [blok[1], oyun.para(d[k])], blok[2])
	if gt < 0.5 and ct < 0.5:
		_yaz(ic, "Kasada hareket olmadı.", 14, SOLUK)
	var net := gt - ct
	_satir(ic, "Net (temiz + kirli)", ("+" if net >= 0.0 else "−") + oyun.para(absf(net)), IYI if net >= 0.0 else KOTU)
	_satir(ic, "Şu an kasada", "%s temiz · %s kirli" % [oyun.para(oyun.temiz), oyun.para(oyun.kirli)], MUREKKEP)

# "Ana · ayrıntı" etiketlerini ana başlıkta toplar; temiz ve kirli birlikte.
func _grupla(d: Dictionary) -> Dictionary:
	var r := {}
	for et in d:
		var ana: String = String(et).split(" · ")[0]
		r[ana] = float(r.get(ana, 0.0)) + float(d[et][0]) + float(d[et][1])
	return r

func _olaylar(ic: Node) -> void:
	var bas: int = int(oyun.kasa_def.get("ozet", {}).get("bas", oyun.t - oyun.DAY))
	var l: Array = []
	for e in oyun.defter:
		if int(e["t"]) >= bas and e["tur"] != "info":
			l.append(e)
	ic.add_child(HSeparator.new())
	_yaz(ic, "Olup bitenler", 19, MUREKKEP)
	if l.is_empty():
		_yaz(ic, "Sakin bir gündü.", 14, SOLUK)
		return
	# önce kötü haberler, sonra uyarılar, sonra iyiler; en fazla 12 satır
	var sira := {"bad": 0, "warn": 1, "good": 2}
	l.sort_custom(func(a, b): return int(sira.get(a["tur"], 3)) < int(sira.get(b["tur"], 3)) if a["tur"] != b["tur"] else int(a["t"]) > int(b["t"]))
	for e in l.slice(0, 12):
		_yaz(ic, "• " + e["metin"], 14, {"bad": KOTU, "warn": UYARI, "good": IYI}.get(e["tur"], MUREKKEP))
	if l.size() > 12:
		_yaz(ic, "… ve %d olay daha (defterde)." % (l.size() - 12), 13, SOLUK)
