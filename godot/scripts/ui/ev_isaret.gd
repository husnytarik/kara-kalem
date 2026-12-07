extends Control
# Ekran üstü yön göstergesi: evin ve (işin varsa) iş yerinin konumu. Ekrandaysa işaret + mesafe, dışındaysa kenarda ok.

var oyun: Node
var sokak: Node
var _zaman := 0.0
const KENAR := 36.0
const UST := 84.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_d: float) -> void:
	_zaman = Time.get_ticks_msec() / 1000.0   # oyun duraklasa da işaretler canlı kalsın
	queue_redraw()

func _draw() -> void:
	if oyun == null or sokak == null or oyun.harita == null or sokak.oyuncu.iceride >= 0:
		return
	if sokak.arayuz.modal:   # pencere ya da sinematik açıkken üstüne binmesin
		return
	if oyun._ev >= 0:
		var ev_renk := Color("e0b24a")
		var ev_yazi := "Ev · %d m" % int(_uzaklik(oyun._ev))
		if sokak.gruplar.guvenli_mi():
			ev_yazi = "Ev · GÜVENLİ MAHALLE"
			ev_renk = Color("6fcf7a")
		_isaret(oyun._ev, ev_yazi, ev_renk, false, 0.0)
	var isyeri: int = int(oyun.mes["is"].get("bina", -1))
	if isyeri >= 0:
		_isaret(isyeri, "İş (J) · %d m" % int(_uzaklik(isyeri)), Color("8cc4f5"), true, 34.0)
	var sira := 0
	for e in oyun.firsat_k.liste():
		var b: int = e["bina"]
		var kalan: String = oyun.firsat_k.sure_yazi((e["bas"] if oyun.t < e["bas"] else e["son"]) - oyun.t)
		var talep: bool = e["tip"] == "talep"
		var on := "TALEP" if talep else ("FIRSAT" if oyun.t < e["bas"] else "ŞİMDİ")
		sira += 1
		_isaret(b, "%s · %s" % [on, kalan], Color("ff7a60") if talep else Color("9fe08a"), false, 34.0 + 30.0 * sira, true)

func _uzaklik(i: int) -> float:
	return sokak.oyuncu.global_position.distance_to(oyun.harita.yerler[i]["pos"])

# ic: kenar oku alan içine bu kadar çekilir (ev oku ile üst üste binmesin).
func _isaret(i: int, yazi: String, renk: Color, is_mi: bool, ic: float, unlem: bool = false) -> void:
	var kam: Camera3D = sokak.kamera.kamera()
	if kam == null:
		return
	var yer: Vector3 = oyun.harita.yerler[i]["pos"]
	var dunya := yer + Vector3(0, 14, 0)
	var boy := get_viewport_rect().size
	var p := kam.unproject_position(dunya)
	var arkada := kam.is_position_behind(dunya)
	var alan := Rect2(KENAR, UST, boy.x - 2.0 * KENAR - 360.0, boy.y - UST - KENAR - 40.0)   # sağ panelin soluna kadar
	if unlem:
		alan = alan.grow_individual(-290.0, 0.0, 0.0, 0.0)   # sol kutuların üstüne binmesin
	if alan.size.x <= 0.0 or alan.size.y <= 0.0:
		return
	var font := ThemeDB.fallback_font
	if not arkada and alan.has_point(p):
		var s := 1.0 + 0.08 * sin(_zaman * 4.0)
		var ust := p + Vector2(0, -6)
		var koyu := Color(0.1, 0.08, 0.05)
		if unlem:
			# süreli iş: köşegen levha ve ünlem
			draw_colored_polygon(PackedVector2Array([ust + Vector2(0, -15) * s, ust + Vector2(14, 0) * s, ust + Vector2(0, 15) * s, ust + Vector2(-14, 0) * s]), renk)
			draw_rect(Rect2(ust + Vector2(-2, -8) * s, Vector2(4, 10) * s), koyu)
			draw_rect(Rect2(ust + Vector2(-2, 5) * s, Vector2(4, 4) * s), koyu)
		elif is_mi:
			# iş simgesi: evrak çantası
			draw_rect(Rect2(ust + Vector2(-6, -11) * s, Vector2(12, 7) * s), renk, false, 3.0)
			draw_rect(Rect2(ust + Vector2(-13, -6) * s, Vector2(26, 19) * s), renk)
			draw_rect(Rect2(ust + Vector2(-13, 1) * s, Vector2(26, 2) * s), koyu)
		else:
			# ev simgesi: çatı + gövde
			draw_colored_polygon(PackedVector2Array([ust + Vector2(-14, 0) * s, ust + Vector2(0, -13) * s, ust + Vector2(14, 0) * s]), renk)
			draw_rect(Rect2(ust + Vector2(-9, 0) * s, Vector2(18, 13) * s), renk)
			draw_rect(Rect2(ust + Vector2(-3, 5) * s, Vector2(6, 8) * s), koyu)
		draw_string_outline(font, p + Vector2(-80, 26), yazi, HORIZONTAL_ALIGNMENT_CENTER, 160, 14, 6, Color.BLACK)
		draw_string(font, p + Vector2(-80, 26), yazi, HORIZONTAL_ALIGNMENT_CENTER, 160, 14, renk)
		return
	# ekran dışında: oyuncudan eve yönde, alan kenarına kenetlenmiş ok
	alan = alan.grow(-ic)
	var merkez := alan.get_center()
	var yon := p - merkez
	if arkada:
		yon = -yon
	if yon.length() < 1.0:
		yon = Vector2.UP
	yon = yon.normalized()
	var t := 1e9
	if absf(yon.x) > 0.0001:
		t = minf(t, (alan.size.x * 0.5) / absf(yon.x))
	if absf(yon.y) > 0.0001:
		t = minf(t, (alan.size.y * 0.5) / absf(yon.y))
	var k := merkez + yon * t
	var dik := Vector2(-yon.y, yon.x)
	draw_colored_polygon(PackedVector2Array([k + yon * 16.0, k - yon * 10.0 + dik * 12.0, k - yon * 10.0 - dik * 12.0]), renk)
	var yp := k - yon * 30.0 + Vector2(-34, 5)
	yp.x = clampf(yp.x - 46.0, 4.0, boy.x - 164.0)
	draw_string_outline(font, yp, yazi, HORIZONTAL_ALIGNMENT_CENTER, 160, 14, 6, Color.BLACK)
	draw_string(font, yp, yazi, HORIZONTAL_ALIGNMENT_CENTER, 160, 14, renk)
