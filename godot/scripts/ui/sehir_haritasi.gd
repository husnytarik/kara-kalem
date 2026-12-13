extends Control
# Şehir planı (B): eski bir kâğıt harita gibi üstten 2D görünüm. Sokaklar ve mahalle sınırları herkesin bildiği
# matbu plandır; binalar ancak gördüğün yerlerde çizilir. Kim nerede hâkim, hangi dükkân kime öder, karargâh
# nerede: hepsi EN SON NE ÖĞRENDİYSEN odur (istihbarat "not" kayıtları). Gerçek değişse de sen yeniden
# öğrenene kadar harita eski halini gösterir.

const Tema := preload("res://scripts/ui/tema.gd")
const KAGIT := Color(0.89, 0.82, 0.64)
const KAGIT_KOYU := Color(0.74, 0.62, 0.42)
const MUREKKEP := Color(0.2, 0.14, 0.08)
const SOLUK := Color(0.42, 0.33, 0.22)
const SOKAK := Color(0.91, 0.85, 0.69)
const SU := Color(0.52, 0.6, 0.55)
const BINA := Color(0.66, 0.54, 0.36)
const YER := Color(0.56, 0.42, 0.25)
const SAG_GEN := 400.0

var oyun: Node
var arayuz: Node
var sokak: Node
var H: Node3D       # harita
var I: RefCounted   # istihbarat

var _tuval: Control
var _dunya: Node2D      # sabit katman: dünya koordinatında bir kez çizilir, kaydırma/zum = dönüşüm
var _ust: Control       # her karede çizilen ince katman (işaretler, hover, yazılar)
var _c: CanvasItem      # o an çizilen katman
var _sag: VBoxContainer
var _bilgi: VBoxContainer
var _lejant: VBoxContainer
var _font: Font

var _zoom := 1.0
var _merkez := Vector2.ZERO
var _sinir := Rect2()
var _ilk := true
var _son_boy := Vector2.ZERO
var _surukle := false
var _bas_pos := Vector2.ZERO
var _fare := Vector2(-1, -1)
var _hover := -1          # bina (yerler indeksi)
var _hover_b := ""        # mahalle
var _sec := -1
var _sec_b := ""

# önceden hesaplananlar (harita açıkken zaman durur; bir kez yeter)
var _yollar: Array = []        # [PackedVector2Array, asfalt]
var _bina_poly: Array = []     # yerler: PackedVector2Array (dünya)
var _bina_gor: PackedByteArray
var _dolgu_poly: Array = []    # keşfedilmiş süs binalar
var _bolge_renk := {}
var _bolge_poly := {}
var _su_tex: ImageTexture
var _sis_tex: ImageTexture
var _kagit_tex: Texture2D
var _alan := Rect2()            # arazi dünya dikdörtgeni (dokular buna oturur)
var _hq := {}                   # bina -> [aile, not]

static var _yol_onbellek: Array = []
static var _su_onbellek: ImageTexture
static var _kagit_onbellek: Texture2D

func kur(o: Node, a: Node, s: Node) -> void:
	oyun = o
	arayuz = a
	sokak = s
	H = o.harita
	I = o.ist_k
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Tema.tema()
	_font = Tema.yazi_tipi()
	_hazirla()
	var arka := ColorRect.new()
	arka.color = Color(0.09, 0.07, 0.05)
	arka.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(arka)
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 0)
	add_child(hb)
	_tuval = Control.new()
	_tuval.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tuval.clip_contents = true
	_tuval.mouse_filter = Control.MOUSE_FILTER_STOP
	_tuval.draw.connect(_kagit_ciz)
	_tuval.resized.connect(func():
		if _ilk: _sigdir()
		_yeniden())
	_tuval.gui_input.connect(_girdi)
	_tuval.mouse_exited.connect(func():
		_fare = Vector2(-1, -1)
		_hover = -1
		_hover_b = ""
		_yeniden())
	hb.add_child(_tuval)
	_dunya = Node2D.new()
	_dunya.draw.connect(_dunya_ciz)
	_tuval.add_child(_dunya)
	_ust = Control.new()
	_ust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ust.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ust.draw.connect(_ciz)
	_tuval.add_child(_ust)
	var sag := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.84, 0.76, 0.58)
	sb.border_color = Color(0.3, 0.22, 0.13)
	sb.border_width_left = 4
	sb.set_content_margin_all(14)
	sag.add_theme_stylebox_override("panel", sb)
	sag.custom_minimum_size = Vector2(SAG_GEN, 0)
	hb.add_child(sag)
	_sag = VBoxContainer.new()
	_sag.add_theme_constant_override("separation", 6)
	sag.add_child(_sag)
	var ust := HBoxContainer.new()
	_sag.add_child(ust)
	var bas := _l(ust, "ŞEHİR PLANI", 22, MUREKKEP)
	bas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_b(ust, "Kapat (B)", kapat)
	_l(_sag, "Harita yalnızca bildiklerindir. Gördüğün sokakların binaları çizilir; hâkimler, karargâhlar ve haraç ağı en son öğrendiğin haliyle kalır.", 12, SOLUK)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sag.add_child(sc)
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 4)
	sc.add_child(sv)
	_bilgi = VBoxContainer.new()
	_bilgi.add_theme_constant_override("separation", 4)
	sv.add_child(_bilgi)
	_cizgi(sv)
	_lejant = VBoxContainer.new()
	_lejant.add_theme_constant_override("separation", 2)
	sv.add_child(_lejant)
	_lejant_kur()
	var bid: String = H.bolge_at(sokak.oyuncu.global_position)
	_sec_b = bid
	_bilgi_kur()

func kapat() -> void:
	arayuz.harita_kapandi()
	queue_free()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE, KEY_B]:
		get_viewport().set_input_as_handled()
		kapat()

# ---------- hazırlık ----------
func _hazirla() -> void:
	var ar: Node = H.get_node("Arazi")
	_alan = Rect2(ar.x0, ar.z0, ar.genislik, ar.derinlik)
	var x0 := 1e9
	var z0 := 1e9
	var x1 := -1e9
	var z1 := -1e9
	var ids: Array = H.bolgeler.keys()
	ids.sort()
	for k in ids.size():
		var id: String = ids[k]
		var b: Dictionary = H.bolgeler[id]
		x0 = minf(x0, b["x0"])
		z0 = minf(z0, b["z0"])
		x1 = maxf(x1, b["x1"])
		z1 = maxf(z1, b["z1"])
		var pl := PackedVector2Array()
		for q in b.get("poly", []):
			pl.append(Vector2(q[0], q[1]))
		if pl.size() < 3:
			pl = PackedVector2Array([Vector2(b["x0"], b["z0"]), Vector2(b["x1"], b["z0"]), Vector2(b["x1"], b["z1"]), Vector2(b["x0"], b["z1"])])
		_bolge_poly[id] = pl
		# her mahalleye eski atlaslardaki gibi soluk bir boya
		_bolge_renk[id] = Color.from_hsv(fmod(k * 0.381966, 1.0), 0.5, 0.8)
	_sinir = Rect2(x0, z0, x1 - x0, z1 - z0)
	_yollari_oku()
	var g: Node = sokak.gorus
	_bina_gor.resize(H.yerler.size())
	for i in H.yerler.size():
		var y: Dictionary = H.yerler[i]
		_bina_poly.append(_kose(y["xf"], y["yerel"]))
		_bina_gor[i] = 1 if g.bina_kesfedildi(i) else 0
	for ob in H._dolgu_obb:
		var a: AABB = ob["aabb"]
		if _kutu_kesif(g, a):
			_dolgu_poly.append(_kose(ob["xf"], ob["yerel"]))
	_su_kur(ar)
	_sis_kur(g)
	_kagit_kur()
	for f in oyun.NPC:
		var n: Dictionary = I.hq_not(f)
		if not n.is_empty() and int(n["y"]) >= 0:
			_hq[int(n["y"])] = [f, n]

# Süs bina keşfedildi mi: kutunun 1.5 m dışındaki halkada görülmüş bir hücre var mı
# (bina içi hücreler hiç görülmez, sadece cephesi sokaktan görülür).
func _kutu_kesif(g: Node, a: AABB) -> bool:
	if not g.acik:
		return true
	var x0 := a.position.x - 1.5
	var x1 := a.end.x + 1.5
	var z0 := a.position.z - 1.5
	var z1 := a.end.z + 1.5
	var x := x0
	while x <= x1:
		if g.kesfedildi(Vector3(x, 0, z0)) or g.kesfedildi(Vector3(x, 0, z1)):
			return true
		x += 2.0
	var z := z0
	while z <= z1:
		if g.kesfedildi(Vector3(x0, 0, z)) or g.kesfedildi(Vector3(x1, 0, z)):
			return true
		z += 2.0
	return false

func _kose(xf: Transform3D, yerel: AABB) -> PackedVector2Array:
	var p := PackedVector2Array()
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var w: Vector3 = xf * Vector3(yerel.position.x + c.x * yerel.size.x, 0, yerel.position.z + c.y * yerel.size.z)
		p.append(Vector2(w.x, w.z))
	return p

func _yollari_oku() -> void:
	if not _yol_onbellek.is_empty():
		_yollar = _yol_onbellek
		return
	var f := FileAccess.open("res://data/yol_grafi.json", FileAccess.READ)
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	for e in d["kenarlar"]:
		var pts: Array = e["pts"]
		var p := PackedVector2Array()
		for j in pts.size():
			var v := Vector2(pts[j][0], pts[j][1])
			if p.size() >= 2 and j < pts.size() - 1:
				var a := p[p.size() - 2]
				var b := p[p.size() - 1]
				if absf((b - a).normalized().cross((v - b).normalized())) < 0.02:
					p[p.size() - 1] = v   # düz gidiyor: son noktayı ileri taşı
					continue
			p.append(v)
		if p.size() >= 2:
			_yollar.append([p, float(e.get("asfalt", 8.0))])
	_yol_onbellek = _yollar

func _su_kur(ar: Node) -> void:
	if _su_onbellek != null:
		_su_tex = _su_onbellek
		return
	var im: Image = ar.yukseklik_resmi()
	var w := int(_alan.size.x / 4.0)
	var h := int(_alan.size.y / 4.0)
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var esik := int(ceil((H.SU_ESIK - ar.min_h) / (ar.max_h - ar.min_h) * 255.0))
	var iw := im.get_width()
	var ih := im.get_height()
	var veri := im.get_data()
	var tek := im.get_format() == Image.FORMAT_L8
	for z in h:
		var jz := mini(int((z + 0.5) / h * ih), ih - 1)
		for x in w:
			var jx := mini(int((x + 0.5) / w * iw), iw - 1)
			var v: int = veri[jz * iw + jx] if tek else int(im.get_pixel(jx, jz).r * 255.0)
			if v < esik:
				out.set_pixel(x, z, Color(SU, 0.75))
	_su_tex = ImageTexture.create_from_image(out)
	_su_onbellek = _su_tex

func _sis_kur(g: Node) -> void:
	var gw: int = g._w
	var gh: int = g._h
	var w := gw / 2
	var h := gh / 2
	var veri := PackedByteArray()
	veri.resize(w * h * 4)
	if g.acik:
		var ks: PackedByteArray = g.kesif
		var i := 0
		for z in h:
			var sat := (z * 2) * gw
			for x in w:
				var k := sat + x * 2
				if ks[k] == 0 and ks[k + 1] == 0 and ks[k + gw] == 0:
					veri[i] = 153; veri[i + 1] = 128; veri[i + 2] = 87; veri[i + 3] = 107
				i += 4
	_sis_tex = ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, veri))

const KAGIT_YOL := "res://assets/ui/harita/kagit.png"

func _kagit_kur() -> void:
	if _kagit_onbellek == null and ResourceLoader.exists(KAGIT_YOL):
		_kagit_onbellek = load(KAGIT_YOL)
	_kagit_tex = _kagit_onbellek

func _kagit_ciz() -> void:
	if _kagit_tex != null:
		_tuval.draw_texture_rect(_kagit_tex, Rect2(Vector2.ZERO, _tuval.size), false)
	else:
		_tuval.draw_rect(Rect2(Vector2.ZERO, _tuval.size), KAGIT)

# ---------- koordinat ----------
func _e(w: Vector2) -> Vector2:
	return (w - _merkez) * _zoom + _tuval.size * 0.5

func _d(e: Vector2) -> Vector2:
	return (e - _tuval.size * 0.5) / _zoom + _merkez

func _sigdir() -> void:
	_merkez = _sinir.get_center()
	_zoom = minf(_tuval.size.x / _sinir.size.x, _tuval.size.y / _sinir.size.y) * 0.94

# ---------- girdi ----------
func _girdi(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		_ilk = false
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			var once := _d(e.position)
			var taban := minf(_tuval.size.x / _sinir.size.x, _tuval.size.y / _sinir.size.y)
			_zoom = clampf(_zoom * (1.18 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18), taban * 0.7, taban * 14.0)
			_merkez += once - _d(e.position)
			_yeniden()
		elif e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if e.pressed:
				_bas_pos = e.position
				_surukle = false
			elif not _surukle and e.button_index == MOUSE_BUTTON_LEFT:
				_tikla(e.position)
	elif e is InputEventMouseMotion:
		_fare = e.position
		if e.button_mask != 0 and (_surukle or e.position.distance_to(_bas_pos) > 5.0):
			_surukle = true
			_merkez -= e.relative / _zoom
		_hover_bul()
		_yeniden()

func _hover_bul() -> void:
	var w := _d(_fare)
	_hover = -1
	for i in H.yerler.size():
		if _bina_gor[i] == 0:
			continue
		var a: AABB = H.yerler[i]["aabb"]
		if w.x < a.position.x - 1.0 or w.x > a.end.x + 1.0 or w.y < a.position.z - 1.0 or w.y > a.end.z + 1.0:
			continue
		if Geometry2D.is_point_in_polygon(w, _bina_poly[i]):
			_hover = i
			break
	_hover_b = H.bolge_at(Vector3(w.x, 0, w.y))

func _tikla(p: Vector2) -> void:
	_fare = p
	_hover_bul()
	if _hover >= 0:
		_sec = _hover
		_sec_b = H.yerler[_hover]["bolge"]
	elif _hover_b != "":
		_sec = -1
		_sec_b = _hover_b
	_bilgi_kur()
	_yeniden()

# ---------- çizim ----------
func _yeniden() -> void:
	if _dunya == null:
		return
	_dunya.position = _tuval.size * 0.5 - _merkez * _zoom
	_dunya.scale = Vector2(_zoom, _zoom)
	_ust.queue_redraw()

# Sabit katman (dünya metresiyle): bir kez çizilir, GPU'da kalır.
func _dunya_ciz() -> void:
	_c = _dunya
	var t := _dunya
	for id in _bolge_poly:
		t.draw_colored_polygon(_bolge_poly[id], Color(_bolge_renk[id], 0.34))
	t.draw_texture_rect(_su_tex, _alan, false)
	var ink := Color(MUREKKEP, 0.55)
	for y in _yollar:
		t.draw_polyline(y[0], ink, float(y[1]) + 2.5)
	for y in _yollar:
		t.draw_polyline(y[0], SOKAK, float(y[1]))
	for p in _dolgu_poly:
		t.draw_colored_polygon(p, Color(BINA, 0.75))
		_kapali(p, Color(MUREKKEP, 0.5), 0.6)
	for i in H.yerler.size():
		if _bina_gor[i] == 0:
			continue
		t.draw_colored_polygon(_bina_poly[i], _bina_renk(i))
		_kapali(_bina_poly[i], Color(MUREKKEP, 0.85), 0.9)
	t.draw_texture_rect(_sis_tex, _alan, false)
	for id in _bolge_poly:
		var pe: PackedVector2Array = _bolge_poly[id]
		var hk: String = I.hakim_gor(id)
		if hk != "?" and hk != "" and oyun.FAK.has(hk):
			_kapali(_icer(pe, 7.0), Color(oyun.FAK[hk]["renk"], 0.75), 7.0)
		_kesikli(pe, Color(MUREKKEP, 0.55), 3.0, 22.0)

# İnce katman (ekran pikseli): seçim, hover, işaretler, yazılar.
func _ciz() -> void:
	_c = _ust
	var t := _ust
	for id in [_sec_b, _hover_b]:
		if id != "" and _bolge_poly.has(id):
			var pe := _ekr(_bolge_poly[id])
			if id == _sec_b:
				t.draw_colored_polygon(pe, Color(_bolge_renk[id], 0.16))
			_kesikli(pe, Color(MUREKKEP, 0.85), 2.2 if id == _sec_b else 1.6)
	for i in [_hover, _sec]:
		if i >= 0 and _bina_gor[i] == 1:
			_kapali(_ekr(_bina_poly[i]), Color(0.72, 0.08, 0.04), 3.2 if i == _sec else 2.4)
	_isaretler()
	_bolge_adlari()
	_kartus()
	_pusula(Vector2(70, t.size.y - 80))
	_ipucu()

func _ekr(p: PackedVector2Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	r.resize(p.size())
	var h := _tuval.size * 0.5
	for i in p.size():
		r[i] = (p[i] - _merkez) * _zoom + h
	return r

func _kapali(pe: PackedVector2Array, c: Color, w: float) -> void:
	var k := pe.duplicate()
	k.append(pe[0])
	_c.draw_polyline(k, c, w)

# Çokgeni ağırlık merkezine doğru biraz içeri çek (hâkim rengi sınırın iç kenarında dursun).
func _icer(pe: PackedVector2Array, px: float) -> PackedVector2Array:
	var c := Vector2.ZERO
	for q in pe:
		c += q
	c /= pe.size()
	var r := PackedVector2Array()
	for q in pe:
		var d := c - q
		r.append(q + d.normalized() * minf(px, d.length() * 0.5))
	return r

func _kesikli(pe: PackedVector2Array, c: Color, w: float, ara := 9.0) -> void:
	for i in pe.size():
		_c.draw_dashed_line(pe[i], pe[(i + 1) % pe.size()], c, w, ara)

func _bina_renk(i: int) -> Color:
	if i == oyun._ev:
		return Color(0.85, 0.66, 0.22)
	if _hq.has(i):
		var f: String = _hq[i][0]
		return Color(0.25, 0.22, 0.2) if _hq[i][1].get("yok", false) else (oyun.FAK[f]["renk"] as Color).darkened(0.15)
	var n: Dictionary = I.isy_not(i) if oyun.isy.has(i) else {}
	var k: String = n.get("k", "")
	if k == "sahip":
		return Color(0.88, 0.68, 0.2)
	if k == "haraci":
		return Color(0.82, 0.72, 0.42)
	if oyun.FAK.has(k):
		return YER.lerp(oyun.FAK[k]["renk"], 0.55)
	return YER

func _isaretler() -> void:
	var t := _c
	# karargâhlar
	for i in _hq:
		var f: String = _hq[i][0]
		var p := _e(_merkez2(i))
		_yildiz(p, 9.0, oyun.FAK[f]["renk"], _hq[i][1].get("yok", false))
	for f in oyun.NPC:
		var n: Dictionary = I.hq_not(f)
		if not n.is_empty() and int(n["y"]) < 0 and H.bolgeler.has(n["b"]):
			var c := _e(H.poly_agirlik(H.bolgeler[n["b"]])) + Vector2(0, 26)
			t.draw_circle(c, 11.0, Color(oyun.FAK[f]["renk"], 0.35))
			t.draw_arc(c, 11.0, 0, TAU, 20, oyun.FAK[f]["renk"], 1.5)
			t.draw_string(_font, c + Vector2(-4, 5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUREKKEP)
	# iş yerin
	var M: Dictionary = oyun.mes
	if not M["is"].is_empty() and int(M["is"].get("bina", -1)) >= 0:
		var q := _e(_merkez2(int(M["is"]["bina"])))
		t.draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), Color(0.2, 0.35, 0.65))
		t.draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), MUREKKEP, false, 1.0)
	# ev
	if oyun._ev >= 0:
		var q := _e(_merkez2(oyun._ev))
		t.draw_colored_polygon(PackedVector2Array([q + Vector2(-7, 0), q + Vector2(0, -8), q + Vector2(7, 0)]), Color(0.55, 0.12, 0.08))
		t.draw_rect(Rect2(q + Vector2(-5, 0), Vector2(10, 7)), Color(0.55, 0.12, 0.08))
	# sen
	var op: Vector3 = sokak.oyuncu.global_position
	var o2 := _e(Vector2(op.x, op.z))
	t.draw_circle(o2, 7.0, Color(0.75, 0.1, 0.05, 0.9))
	t.draw_arc(o2, 10.5, 0, TAU, 24, MUREKKEP, 1.5)
	t.draw_string(_font, o2 + Vector2(13, 5), "Sen", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUREKKEP)
	# yakında bina adları
	if _zoom > 2.2:
		var fs := int(clampf(_zoom * 4.0, 10.0, 15.0))
		for i in H.yerler.size():
			if _bina_gor[i] == 0:
				continue
			var q := _e(_merkez2(i))
			if q.x < -50 or q.y < -20 or q.x > _tuval.size.x + 50 or q.y > _tuval.size.y + 20:
				continue
			var ad: String = H.yerler[i]["ad"]
			var gw := _font.get_string_size(ad, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			t.draw_string_outline(_font, q + Vector2(-gw / 2.0, fs * 0.35), ad, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(KAGIT, 0.85))
			t.draw_string(_font, q + Vector2(-gw / 2.0, fs * 0.35), ad, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, MUREKKEP)

func _merkez2(i: int) -> Vector2:
	var p: Vector3 = H.yerler[i]["pos"]
	return Vector2(p.x, p.z)

func _yildiz(c: Vector2, r: float, renk: Color, terk: bool) -> void:
	var p := PackedVector2Array()
	for k in 10:
		var a := -PI / 2.0 + k * PI / 5.0
		p.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	_c.draw_colored_polygon(p, Color(renk, 0.35) if terk else renk)
	_kapali(p, MUREKKEP, 1.2)
	if terk:
		_c.draw_line(c - Vector2(r, r), c + Vector2(r, r), Color(0.6, 0.05, 0.05), 2.0)
		_c.draw_line(c + Vector2(-r, r), c + Vector2(r, -r), Color(0.6, 0.05, 0.05), 2.0)

func _bolge_adlari() -> void:
	var fs := int(clampf(_zoom * 18.0, 11.0, 30.0))
	for id in _bolge_poly:
		var c := _e(H.poly_agirlik(H.bolgeler[id]))
		var ad := ""
		for ch in String(H.bolgeler[id]["ad"]).to_upper():
			ad += ch + " "
		ad = ad.strip_edges()
		var w := _font.get_string_size(ad, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_c.draw_string_outline(_font, c - Vector2(w / 2.0, 0), ad, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(KAGIT, 0.6))
		_c.draw_string(_font, c - Vector2(w / 2.0, 0), ad, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(MUREKKEP, 0.75))
		var hk: String = I.hakim_gor(id)
		if hk != "?" and oyun.FAK.has(hk) and fs >= 12:
			var alt: String = oyun.hakim_ad(hk)
			var aw := _font.get_string_size(alt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 5).x
			_c.draw_string(_font, c + Vector2(-aw / 2.0, fs * 0.75), alt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 5, (oyun.FAK[hk]["renk"] as Color).darkened(0.45))

func _kartus() -> void:
	var r := Rect2(18, 18, 300, 74)
	_c.draw_rect(r, Color(KAGIT, 0.92))
	_c.draw_rect(r, MUREKKEP, false, 2.0)
	_c.draw_rect(r.grow(-4), MUREKKEP, false, 1.0)
	_yazi_orta("ŞEHİR PLANI", Vector2(r.get_center().x, r.position.y + 30), 22)
	_yazi_orta("bildiklerin · " + oyun.gaz_k.tarih_yazi(int(oyun.tarih()["gun"])), Vector2(r.get_center().x, r.position.y + 54), 12)

func _yazi_orta(s: String, c: Vector2, fs: int) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_c.draw_string(_font, c - Vector2(w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, MUREKKEP)

func _pusula(c: Vector2) -> void:
	var t := _c
	t.draw_arc(c, 34.0, 0, TAU, 40, Color(MUREKKEP, 0.7), 1.5)
	t.draw_arc(c, 28.0, 0, TAU, 40, Color(MUREKKEP, 0.5), 1.0)
	for k in 4:
		var a := k * PI / 2.0 - PI / 2.0
		var u := Vector2(cos(a), sin(a))
		var y := Vector2(-u.y, u.x)
		var p := PackedVector2Array([c + u * 44.0, c + y * 6.0, c - y * 6.0])
		t.draw_colored_polygon(p, MUREKKEP if k == 0 else Color(MUREKKEP, 0.45))
	_yazi_orta("K", c + Vector2(0, -50), 15)

func _ipucu() -> void:
	if _fare.x < 0 or _surukle:
		return
	var satir: Array = []
	if _hover >= 0:
		satir.append(H.yerler[_hover]["ad"])
		satir.append(_bina_kisa(_hover))
	elif _hover_b != "":
		var hk: String = I.hakim_gor(_hover_b)
		satir.append(H.bolgeler[_hover_b]["ad"])
		satir.append("Hâkim: " + ("bilinmiyor" if hk == "?" else oyun.hakim_ad(hk)))
	if satir.is_empty():
		return
	var gw := 0.0
	for s in satir:
		gw = maxf(gw, _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	var r := Rect2(_fare + Vector2(18, 14), Vector2(gw + 18, satir.size() * 19 + 10))
	if r.end.x > _tuval.size.x:
		r.position.x = _fare.x - r.size.x - 10
	if r.end.y > _tuval.size.y:
		r.position.y = _fare.y - r.size.y - 10
	_c.draw_rect(r, Color(0.95, 0.9, 0.76, 0.96))
	_c.draw_rect(r, MUREKKEP, false, 1.5)
	for k in satir.size():
		_c.draw_string(_font, r.position + Vector2(9, 20 + k * 19), satir[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 15 if k == 0 else 13, MUREKKEP if k == 0 else SOLUK)

func _bina_kisa(i: int) -> String:
	if i == oyun._ev:
		return "Evin"
	if _hq.has(i):
		var f: String = _hq[i][0]
		return ("%s'nin ESKİ karargâhı (boş)" if _hq[i][1].get("yok", false) else "%s karargâhı") % oyun.hakim_ad(f)
	if not oyun.isy.has(i):
		return oyun.tur_ad(i)
	var n: Dictionary = I.isy_not(i)
	return "%s · %s" % [oyun.tur_ad(i), _kontrol_yazi(n)]

func _kontrol_yazi(n: Dictionary) -> String:
	if n.is_empty():
		return "kime ödediği bilinmiyor"
	var k: String = n["k"]
	var yas: String = "" if n.get("canli", false) else " (%s)" % I.bilgi_yasi(int(n["g"]))
	match k:
		"sahip": return "senin"
		"haraci": return "sana haraç veriyor"
		"bagimsiz": return "kimseye ödemiyor" + yas
		"": return "boş / sahipsiz" + yas
	return "%s'e ödüyor%s" % [oyun.hakim_ad(k), yas]

# ---------- sağ panel ----------
func _l(e: Node, s: String, fs: int = 14, c: Color = MUREKKEP) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", c)
	if e is VBoxContainer:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	e.add_child(l)
	return l

func _b(e: Node, s: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	e.add_child(b)
	return b

func _cizgi(e: Node) -> void:
	var c := ColorRect.new()
	c.color = Color(MUREKKEP, 0.6)
	c.custom_minimum_size = Vector2(0, 2)
	e.add_child(c)

func _bilgi_kur() -> void:
	for c in _bilgi.get_children():
		c.queue_free()
	if _sec >= 0:
		_bina_bilgi(_sec)
	elif _sec_b != "":
		_bolge_bilgi(_sec_b)
	else:
		_l(_bilgi, "Bir mahalleye ya da binaya tıkla.", 14, SOLUK)

func _bina_bilgi(i: int) -> void:
	var y: Dictionary = H.yerler[i]
	_l(_bilgi, y["ad"], 20)
	_l(_bilgi, "%s · %s" % [oyun.tur_ad(i), H.bolgeler[y["bolge"]]["ad"]], 13, SOLUK)
	if i == oyun._ev:
		_l(_bilgi, "Evin.", 14, Color(0.45, 0.1, 0.05))
	if _hq.has(i):
		var f: String = _hq[i][0]
		var n: Dictionary = _hq[i][1]
		if n.get("yok", false):
			_l(_bilgi, "%s'nin eski karargâhı. Son baktığında boştu (%s)." % [oyun.hakim_ad(f), I.bilgi_yasi(int(n["g"]))], 14, Color(0.5, 0.1, 0.05))
		else:
			_l(_bilgi, "★ %s karargâhı — en son %s doğrulandı." % [oyun.hakim_ad(f), I.bilgi_yasi(int(n["g"]))], 14, (oyun.FAK[f]["renk"] as Color).darkened(0.4))
	if oyun.isy.has(i):
		var n2: Dictionary = I.isy_not(i)
		_l(_bilgi, "Bağlılık: " + _kontrol_yazi(n2), 14)
		if n2.is_empty():
			_l(_bilgi, "İçeri gir ya da yakından bak, mahallede vakit geçir veya bir adamını keşfe yolla.", 12, SOLUK)
	var M: Dictionary = oyun.mes
	if not M["is"].is_empty() and int(M["is"].get("bina", -1)) == i:
		_l(_bilgi, "Burada çalışıyorsun.", 14, Color(0.15, 0.3, 0.6))
	var hb := HBoxContainer.new()
	_bilgi.add_child(hb)
	_b(hb, "Oraya git", func():
		sokak.oyuncu.git(H.kapi_nokta(i, sokak.oyuncu.global_position))
		sokak._gir_bina = i
		kapat())
	_b(hb, "Bina bilgisi", func():
		kapat()
		arayuz.bina_ac(i))

func _bolge_bilgi(id: String) -> void:
	var b: Dictionary = oyun.bolge[id]
	_l(_bilgi, H.bolgeler[id]["ad"], 20)
	var sv: int = I.seviye(id)
	var hk: String = I.hakim_gor(id)
	var n: Dictionary = I.b_not(id)
	var hy: String = "bilinmiyor" if hk == "?" else oyun.hakim_ad(hk)
	if hk != "?" and not n.is_empty() and hk != "oyuncu":
		hy += " (bilgi: %s)" % I.bilgi_yasi(int(n["g"]))
	_l(_bilgi, "Hâkim: " + hy, 15, (oyun.FAK[hk]["renk"] as Color).darkened(0.45) if oyun.FAK.has(hk) else MUREKKEP)
	_l(_bilgi, "İstihbarat: %s · Servet %s" % [["yok", "söylenti", "iyi", "tam"][sv], "★".repeat(int(b["servet"]))], 13, SOLUK)
	var oz: Dictionary = oyun.bolge_ozet(id)
	var bilinen := 0
	var dag := {}
	for i in oyun.isy:
		if H.yerler[i]["bolge"] != id:
			continue
		var k: String = I.isy_not(i).get("k", "?")
		if k == "?":
			continue
		bilinen += 1
		dag[k] = int(dag.get(k, 0)) + 1
	_l(_bilgi, "İşyeri: %d · bağlılığını bildiğin: %d" % [oz["esnaf"] + oz["ilan"], bilinen], 13)
	var p: Array = []
	for k in dag:
		p.append("%s %d" % ["Senin" if k == "sahip" else "Sana haraç" if k == "haraci" else "Bağımsız" if k == "bagimsiz" else "Boş" if k == "" else oyun.hakim_ad(k), dag[k]])
	if not p.is_empty():
		_l(_bilgi, " · ".join(p), 13, SOLUK)
	for f in oyun.NPC:
		var hn: Dictionary = I.hq_not(f)
		if not hn.is_empty() and hn["b"] == id:
			_l(_bilgi, "%s karargâhı bu mahallede%s." % [oyun.hakim_ad(f), "" if int(hn["y"]) >= 0 else " (binası bilinmiyor)"], 13, (oyun.FAK[f]["renk"] as Color).darkened(0.4))
	var km: Array = []
	for k in oyun.KOMSU.get(id, []):
		km.append(H.bolgeler[k]["ad"])
	_l(_bilgi, "Komşular: " + ", ".join(km), 12, SOLUK)
	_b(_bilgi, "Mahalle defteri", func():
		kapat()
		arayuz.bolge_ac(id))

func _lejant_kur() -> void:
	_l(_lejant, "MAHALLELER", 15)
	var ids: Array = H.bolgeler.keys()
	ids.sort_custom(func(a, b): return String(H.bolgeler[a]["ad"]) < String(H.bolgeler[b]["ad"]))
	for id in ids:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		_lejant.add_child(hb)
		var sw := ColorRect.new()
		sw.color = _bolge_renk[id]
		sw.custom_minimum_size = Vector2(16, 16)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(sw)
		var hk: String = I.hakim_gor(id)
		var bt := Button.new()
		bt.flat = true
		bt.focus_mode = Control.FOCUS_NONE
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bt.text = H.bolgeler[id]["ad"]
		bt.add_theme_color_override("font_color", MUREKKEP)
		bt.add_theme_color_override("font_hover_color", Color(0.6, 0.1, 0.05))
		bt.add_theme_font_size_override("font_size", 14)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.pressed.connect(func():
			_sec = -1
			_sec_b = id
			_merkez = H.poly_agirlik(H.bolgeler[id])
			var taban := minf(_tuval.size.x / _sinir.size.x, _tuval.size.y / _sinir.size.y)
			_zoom = maxf(_zoom, taban * 2.2)
			_bilgi_kur()
			_yeniden())
		hb.add_child(bt)
		var fd := ColorRect.new()
		fd.custom_minimum_size = Vector2(10, 10)
		fd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fd.color = oyun.FAK[hk]["renk"] if oyun.FAK.has(hk) else Color(0, 0, 0, 0)
		hb.add_child(fd)
		_l(hb, "?" if hk == "?" else ("—" if hk == "" else oyun.FAK[hk]["ad"].split(" ")[0]), 12, SOLUK)
	_cizgi(_lejant)
	_l(_lejant, "AİLELER", 15)
	for f in ["oyuncu"] + oyun.NPC:
		var hb := HBoxContainer.new()
		_lejant.add_child(hb)
		var sw := ColorRect.new()
		sw.color = oyun.FAK[f]["renk"]
		sw.custom_minimum_size = Vector2(16, 16)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(sw)
		var ek := ""
		if f != "oyuncu":
			var hn: Dictionary = I.hq_not(f)
			ek = " · karargâh: " + ("bilinmiyor" if hn.is_empty() else ("terk edilmiş" if hn.get("yok", false) else H.bolgeler[hn["b"]]["ad"] if H.bolgeler.has(hn["b"]) else "?"))
		_l(hb, oyun.FAK[f]["ad"] + ek, 13)
	_cizgi(_lejant)
	_l(_lejant, "İŞARETLER", 15)
	_l(_lejant, "★ karargâh (çarpılı: terk edilmiş)  ·  ⌂ ev  ·  ■ mavi: iş yerin  ·  kırmızı daire: sen", 12, SOLUK)
	_l(_lejant, "Bina rengi: altın = senin · açık altın = sana haraç · aile rengi = o aileye ödüyor (son bildiğin)", 12, SOLUK)
	_l(_lejant, "Tekerlek: yakınlaş · sürükle: kaydır · tıkla: bilgi", 12, SOLUK)
