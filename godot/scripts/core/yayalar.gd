extends Node3D
# Şehir canlılığı: yayalar KALDIRIMDA yürür, arabalar ASFALTTA sağ şeritte sürer.
# Ağ: data/yol_ag.json (yol eksenleri, ~2 m aralıklı noktalar). Kavşaklarda rastgele dönülür.
const YAYA_SAYI := 60
const ARABA_SAYI := 22
const Olcu := preload("res://scripts/core/yol_olcu.gd")
const Araba := preload("res://scripts/core/araba_model.gd")
const KALDIRIM := Olcu.KALDIRIM
const MENZIL := 110.0
const HUCRE := 8.0
const Cubuk := preload("res://scripts/core/cubuk.gd")
const Stil := preload("res://scripts/core/mahalle_stil.gd")
const ADLAR := ["Tom", "Frank", "Sal", "Jim", "Carl", "Ben", "Joe", "Sam", "Max", "Leo", "Nick", "Paul", "Ray", "Walt", "Mary", "Rose", "Ida", "Nell", "Grace", "Ruth", "Pearl", "Edna", "Lena", "Dora", "Vera"]
const SOYADLAR := ["Moran", "Rossi", "Cohen", "Walsh", "Novak", "Keller", "Ortiz", "Byrne", "Hayes", "Lund", "Berg", "Pike", "Costa", "Doyle", "Fink", "Grady", "Ivanov", "Marsh", "Quinn", "Stone"]
var _hov_etiket: Label3D
var _hov_sure := 0.0
var test_fare := Vector2(-1, -1)   # test: sahte fare konumu
var harita: Node
var oyuncu: Node3D
var oyun: Node
var kamera: Node
var _yol: Array = []           # {p: PackedVector2Array, w}
var _hash := {}                # Vector2i -> Array[Vector2i(yol, nokta)]
var _noktalar: Array = []      # tüm (yol, nokta) çiftleri
var _ajan: Array = []
var _far_mat: StandardMaterial3D
var trafik: Node

func _ad_uret() -> String:
	return "%s %s" % [ADLAR[randi() % ADLAR.size()], SOYADLAR[randi() % SOYADLAR.size()]]

func kur(h: Node, o: Node3D, oy: Node, ka: Node) -> void:
	harita = h
	oyuncu = o
	oyun = oy
	kamera = ka
	_agi_yukle()
	if _yol.is_empty():
		return
	_gorselleri_kur()
	trafik = Node3D.new()
	trafik.set_script(load("res://scripts/core/trafik.gd"))
	add_child(trafik)
	trafik.kur(harita, _yol, _hash)

func _agi_yukle() -> void:
	var f := FileAccess.open("res://data/yol_ag.json", FileAccess.READ)
	if f == null:
		return
	var d: Array = JSON.parse_string(f.get_as_text())
	for y in d:
		var p := PackedVector2Array()
		for q in y["pts"]:
			p.append(Vector2(q[0], q[1]))
		if p.size() < 3:
			continue
		var yi := _yol.size()
		_yol.append({"p": p, "w": Olcu.asfalt(float(y["w"]))})
		for i in p.size():
			var key := Vector2i(int(floor(p[i].x / HUCRE)), int(floor(p[i].y / HUCRE)))
			if not _hash.has(key):
				_hash[key] = []
			_hash[key].append(Vector2i(yi, i))
			_noktalar.append(Vector2i(yi, i))

func _gorselleri_kur() -> void:
	var gov_renk := ["8a6a50", "9a7a58", "5a7aa0", "b04a40", "6a9a6a", "c8b48a", "55555e"]
	var gov_mat: Array = []
	for c in gov_renk:
		gov_mat.append(Color(c))
	for i in YAYA_SAYI:
		var n: Node3D = Cubuk.kisi(gov_mat[i % gov_mat.size()])
		n.scale = Vector3.ONE * 2.0
		n.visible = false
		add_child(n)
		_ajan.append({"n": n, "araba": false, "yol": -1, "s": 0.0, "yon": 1, "taraf": 1.0, "hiz": randf_range(1.2, 1.9),
			"kay": Vector3.ZERO, "faz": randf() * 6.28, "bekle": 0.0, "serbest": 0.0, "yaw": 0.0, "id": i, "ad": _ad_uret()})
	# arabalar
	_far_mat = StandardMaterial3D.new()
	_far_mat.albedo_color = Color(1, 0.9, 0.6)
	_far_mat.emission_enabled = true
	_far_mat.emission = Color(1, 0.85, 0.5)
	_far_mat.emission_energy_multiplier = 0.0
	var renkler := ["141416", "141416", "1c2c22", "42161a", "1a2436", "6a5c40", "2e2e34"]
	for i in ARABA_SAYI:
		var n := Node3D.new()
		var tip: String = Araba.TIPLER[i % Araba.TIPLER.size()]
		n.add_child(Araba.araba(tip, Color(renkler[i % renkler.size()]), _far_mat))
		n.visible = false
		add_child(n)
		_ajan.append({"n": n, "araba": true, "yol": -1, "s": 0.0, "yon": 1, "taraf": 1.0, "hiz": randf_range(6.0, 9.5),
			"kay": Vector3.ZERO, "faz": 0.0, "bekle": 0.0, "serbest": 0.0, "yaw": 0.0, "id": i, "ad": _ad_uret()})

# Ajanı oyuncunun yakınında rastgele bir yol noktasına koyar.
func _yerlestir(a: Dictionary) -> bool:
	var c: Vector3 = oyuncu.global_position
	for deneme in 25:
		var q: Vector2i = _noktalar[randi() % _noktalar.size()]
		var p: Vector2 = (_yol[q.x]["p"] as PackedVector2Array)[q.y]
		var uz: float = Vector2(p.x - c.x, p.y - c.z).length()
		if uz < 25.0 or uz > MENZIL:
			continue
		if a["araba"]:   # üst üste doğma: başka araç 10 m içindeyse başka nokta dene
			var dolu := false
			for b in _ajan:
				if b["araba"] and int(b["id"]) != int(a["id"]) and (b["n"] as Node3D).visible and (b["n"] as Node3D).global_position.distance_to(Vector3(p.x, (b["n"] as Node3D).global_position.y, p.y)) < 10.0:
					dolu = true
					break
			if dolu:
				continue
		var bid: String = harita.bolge_at(Vector3(p.x, 0, p.y))
		var st: Dictionary = Stil.al(bid)
		if not a["araba"] and deneme < 20 and randf() > float(st["kalabalik"]):
			continue
		_giydir(a, bid, st)
		a["yol"] = q.x
		a["s"] = float(q.y)
		a["yon"] = 1 if randf() < 0.5 else -1
		a["taraf"] = 1.0 if randf() < 0.5 else -1.0
		a["kay"] = Vector3.ZERO
		a["serbest"] = 0.0
		a["v"] = float(a["hiz"]) * 0.5
		a.erase("arc")
		return true
	return false

func _konum(a: Dictionary) -> Dictionary:
	var yl: Dictionary = _yol[a["yol"]]
	var p: PackedVector2Array = yl["p"]
	var s: float = clampf(a["s"], 0.0, float(p.size() - 1) - 0.001)
	var i := int(s)
	var f := s - float(i)
	var t: Vector2 = (p[i + 1] - p[i]).normalized() * float(a["yon"])   # gidiş yönü
	var sag := Vector2(-t.y, t.x)
	var yan: float
	if a["araba"]:
		yan = float(yl["w"]) * 0.25
		if float(yl["w"]) >= Olcu.DORT_SERIT:
			yan = float(yl["w"]) * (0.125 if int(a["id"]) % 2 == 0 else 0.375)
	else:
		yan = float(yl["w"]) * 0.5 + KALDIRIM * 0.5
		sag *= signf(a["taraf"])
	var m: Vector2 = p[i].lerp(p[i + 1], f) + sag * yan
	return {"x": m.x, "z": m.y, "t": t}

func _kavsak(a: Dictionary) -> void:
	var p: PackedVector2Array = _yol[a["yol"]]["p"]
	var i: int = clampi(int(round(a["s"])), 0, p.size() - 1)
	var m: Vector2 = p[i]
	var key := Vector2i(int(floor(m.x / HUCRE)), int(floor(m.y / HUCRE)))
	var aday: Array = []
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var k := key + Vector2i(dx, dz)
			if not _hash.has(k):
				continue
			for q in _hash[k]:
				if q.x != a["yol"] and (_yol[q.x]["p"] as PackedVector2Array)[q.y].distance_to(m) < 3.0:
					aday.append(q)
	if aday.is_empty():
		return
	if randf() > 0.55:
		a["serbest"] = 8.0
		return
	var q: Vector2i = aday[randi() % aday.size()]
	var onceki: Dictionary = _konum(a)
	a["yol"] = q.x
	a["s"] = float(q.y)
	a["yon"] = 1 if randf() < 0.5 else -1
	a["taraf"] = 1.0 if randf() < 0.5 else -1.0
	if a["araba"]:   # dönüş: kavşakta yumuşak yay (kuadratik Bezier), çıkışta yeni çizgide devam
		var pn: PackedVector2Array = _yol[q.x]["p"]
		a["s"] = clampf(float(q.y) + float(a["yon"]) * 3.0, 0.0, float(pn.size() - 1) - 0.01)
		var cik: Dictionary = _konum(a)
		var t0: Vector2 = onceki["t"]
		var t1: Vector2 = cik["t"]
		if t0.dot(t1) > -0.5:
			var p0 := Vector2(float(onceki["x"]), float(onceki["z"]))
			var p2 := Vector2(float(cik["x"]), float(cik["z"]))
			var den: float = t0.x * t1.y - t0.y * t1.x
			var p1 := (p0 + p2) * 0.5
			if absf(den) > 0.1:
				var d02 := p2 - p0
				var al: float = clampf((d02.x * t1.y - d02.y * t1.x) / den, 0.0, 18.0)
				p1 = p0 + t0 * al
			a["arc"] = {"p0": p0, "p1": p1, "p2": p2, "u": 0.0, "len": maxf((p0.distance_to(p1) + p1.distance_to(p2) + p0.distance_to(p2)) * 0.5, 1.0), "s": a["s"]}
			a["serbest"] = 8.0
			return
		a["s"] = float(q.y)
	var yeni: Dictionary = _konum(a)
	a["kay"] = Vector3(float(onceki["x"]) - float(yeni["x"]), 0, float(onceki["z"]) - float(yeni["z"]))
	a["serbest"] = 8.0

# --- Araç hareketi: IDM benzeri takip (öndeki araç + kırmızı ışık/polis durma çizgisi) ---
const A_MAX := 3.0
const B_FREN := 4.0
const S0 := 2.0
const T_ARA := 1.1
const ARAC_BOY := 4.6

func _araba_hizi(a: Dictionary, n: Node3D, delta: float, v0: float) -> float:
	var v: float = float(a.get("v", v0))
	var yaw: float = a["yaw"]
	var ileri := Vector3(sin(yaw), 0, cos(yaw))
	var sag := Vector3(-ileri.z, 0, ileri.x)
	var bos := 1e9
	var lider_v := 0.0
	# öndeki araç: aynı yöne giden, aynı şeritte, 30 m içinde
	for b in _ajan:
		if not b["araba"] or int(b["id"]) == int(a["id"]) or not (b["n"] as Node3D).visible or int(b["yol"]) < 0:
			continue
		var fark: Vector3 = (b["n"] as Node3D).global_position - n.global_position
		fark.y = 0
		var df: float = fark.dot(ileri)
		if df <= 0.5 or df > 30.0 or absf(fark.dot(sag)) > 1.7:
			continue
		var yb: float = float((b["n"] as Node3D).rotation.y)
		if Vector3(sin(yb), 0, cos(yb)).dot(ileri) < 0.5:
			continue
		var bg: float = df - ARAC_BOY
		if bg < bos:
			bos = bg
			lider_v = float(b.get("v", 0.0))
	# kırmızı/sarı ışık ya da polis eli: durma çizgisi hareketsiz engel
	var ik: Dictionary = trafik.one_bak(Vector2(n.global_position.x, n.global_position.z), Vector2(ileri.x, ileri.z), 32.0)
	if not ik.is_empty() and int(ik["durum"]) != 0 and float(ik["d"]) > float(ik["w"]) * 0.5 + 1.2:
		var cg: float = float(ik["d"]) - float(ik["w"]) * 0.5 - 1.2 - 2.2
		if cg < bos and (cg > 0.3 or v < 2.0):
			bos = maxf(cg, 0.1)
			lider_v = 0.0
	var acc: float = A_MAX * (1.0 - pow(v / maxf(v0, 0.5), 4.0))
	if bos < 1e8:
		var ss: float = S0 + maxf(0.0, v * T_ARA + v * (v - lider_v) / (2.0 * sqrt(A_MAX * B_FREN)))
		acc -= A_MAX * pow(ss / maxf(bos, 0.1), 2.0)
	acc = clampf(acc, -9.0, A_MAX)
	v = maxf(0.0, v + acc * delta)
	if bos < 0.6 and v < 0.3:
		v = 0.0
	a["v"] = v
	return v

# Kavşak dönüş yayı üzerinde ilerle; konum + yön döndürür. Yay bitince yeni çizgide devam.
func _yay_ilerle(a: Dictionary, adim: float) -> Dictionary:
	var arc: Dictionary = a["arc"]
	var u: float = minf(float(arc["u"]) + adim / float(arc["len"]), 1.0)
	arc["u"] = u
	var p0: Vector2 = arc["p0"]
	var p1: Vector2 = arc["p1"]
	var p2: Vector2 = arc["p2"]
	var m: Vector2 = p0 * (1.0 - u) * (1.0 - u) + p1 * 2.0 * u * (1.0 - u) + p2 * u * u
	var d: Vector2 = (p1 - p0) * 2.0 * (1.0 - u) + (p2 - p1) * 2.0 * u
	var t: Vector2 = d.normalized() if d.length() > 0.001 else Vector2(0, 1)
	if u >= 1.0:
		a.erase("arc")
	return {"x": m.x, "z": m.y, "t": t}

func _process(delta: float) -> void:
	if oyuncu == null or _yol.is_empty():
		return
	_fare_isim(delta)
	_konusma(delta)
	_gazeteci_guncelle(delta)
	var uz: float = kamera.mesafe
	var saat: float = fmod(float(oyun.t), float(oyun.DAY)) / 60.0
	# yoğunluk: gündüz tam, akşam azalır, gece neredeyse ıssız
	var kis_y: float = 1.0
	var kis_a: float = 1.0
	if saat < 5.0 or saat >= 23.0:
		kis_y = 0.04
		kis_a = 0.15
	elif saat < 7.0:
		kis_y = 0.25
		kis_a = 0.4
	elif saat >= 21.0:
		kis_y = 0.1
		kis_a = 0.3
	elif saat >= 19.0:
		kis_y = 0.4
		kis_a = 0.6
	elif saat >= 17.0:
		kis_y = 0.8
	var hv: Dictionary = oyun.hava()
	var yagmur: bool = hv["tur"] == "yagmur" and float(hv["yog"]) > 0.15
	var karli: bool = hv["tur"] == "kar" and float(hv["yog"]) > 0.15
	var hava_hiz := 1.0
	if yagmur:
		kis_y *= 0.6
		hava_hiz = 1.3
	elif karli:
		kis_y *= 0.65
		hava_hiz = 0.75
	var gizle: bool = uz > 260.0
	_far_mat.emission_energy_multiplier = 3.0 if (saat < 6.5 or saat > 18.5) else 0.0
	var c: Vector3 = oyuncu.global_position
	var hesap := 0
	var yk := 0
	var ak := 0
	for a in _ajan:
		var n: Node3D = a["n"]
		var araba: bool = a["araba"]
		var sira: int = ak if araba else yk
		if araba:
			ak += 1
		else:
			yk += 1
		var kota: int = int(float(ARABA_SAYI if araba else YAYA_SAYI) * (kis_a if araba else kis_y))
		if gizle or sira >= kota:
			n.visible = false
			a["yol"] = -1
			continue
		if a["yol"] < 0 or n.global_position.distance_to(c) > MENZIL * 1.5:
			if hesap < 4 and _yerlestir(a):
				hesap += 1
				var k0: Dictionary = _konum(a)
				var x0: float = k0["x"]
				var z0: float = k0["z"]
				n.global_position = Vector3(x0, harita.yuk(x0, z0), z0)
				n.visible = true
				a["bekle"] = 0.0
			else:
				n.visible = false
			continue
		if a["bekle"] > 0.0:
			a["bekle"] -= delta
			continue
		var hiz: float = a["hiz"]
		if araba:
			if karli or yagmur:
				hiz *= 0.8
			hiz = _araba_hizi(a, n, delta, hiz)
		else:
			# yaya: kendi ekseni yeşil değilse karşıdan karşıya geçmek için bekler
			hiz *= hava_hiz
			_semsiye(a, yagmur)
			var k1: Dictionary = _konum(a)
			var ik2: Dictionary = trafik.one_bak(Vector2(k1["x"], k1["z"]), k1["t"], 8.0)
			if not ik2.is_empty() and int(ik2["durum"]) == 2:
				var g: float = float(ik2["d"]) - float(ik2["w"]) * 0.5
				if g > 0.3 and g < 1.6:
					hiz = 0.0
		var p: PackedVector2Array = _yol[a["yol"]]["p"]
		var onceki_i := int(a["s"])
		var k: Dictionary
		if araba and a.has("arc"):
			k = _yay_ilerle(a, hiz * delta)
		else:
			a["s"] += float(a["yon"]) * hiz * delta / 2.0
			a["serbest"] = maxf(0.0, float(a["serbest"]) - hiz * delta)
			if a["s"] <= 0.0 or a["s"] >= float(p.size() - 1):
				a["yon"] = -int(a["yon"])
				a["s"] = clampf(a["s"], 0.01, float(p.size() - 1) - 0.01)
				if not araba and randf() < 0.5:
					a["taraf"] = -float(a["taraf"])
			elif int(a["s"]) != onceki_i and a["serbest"] <= 0.0:
				_kavsak(a)
			if araba and a.has("arc"):
				k = _yay_ilerle(a, 0.0)
			else:
				k = _konum(a)
		a["kay"] = (a["kay"] as Vector3).move_toward(Vector3.ZERO, 4.0 * delta)
		var hx: float = float(k["x"]) + (a["kay"] as Vector3).x
		var hz: float = float(k["z"]) + (a["kay"] as Vector3).z
		var t: Vector2 = k["t"]
		n.global_position = Vector3(hx, harita.yuk(hx, hz), hz)
		var hedef_yaw: float = atan2(t.x, t.y)
		if araba:
			a["yaw"] = lerp_angle(a["yaw"], hedef_yaw, 6.0 * delta)
			n.rotation.y = a["yaw"]
		else:
			n.rotation.y = lerp_angle(n.rotation.y, hedef_yaw, 8.0 * delta)
			a["faz"] += delta * 9.0
			n.get_child(0).position.y = absf(sin(a["faz"])) * 0.07
		n.visible = true

# ---------- mahalleye göre görünüm ----------
var _mat_onbellek := {}

func _boya(renk: String) -> StandardMaterial3D:
	if not _mat_onbellek.has(renk):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(renk)
		m.roughness = 0.85
		_mat_onbellek[renk] = m
	return _mat_onbellek[renk]

func _parca(ebeveyn: Node3D, ust: float, alt: float, boy: float, y: float) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = ust
	c.bottom_radius = alt
	c.height = boy
	c.radial_segments = 10
	c.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.position.y = y
	ebeveyn.add_child(mi)
	return mi

func _giydir(a: Dictionary, bid: String, st: Dictionary) -> void:
	a["bolge"] = bid
	var n: Node3D = a["n"]
	var adlar: Array = st["ad"] if not (st["ad"] as Array).is_empty() else ADLAR
	var soylar: Array = st["soy"] if not (st["soy"] as Array).is_empty() else SOYADLAR
	a["ad"] = "%s %s" % [adlar[randi() % adlar.size()], soylar[randi() % soylar.size()]]
	if a["araba"]:
		var tip: String = st["arac"][randi() % st["arac"].size()]
		var renk: String = st["arac_renk"][randi() % st["arac_renk"].size()]
		var model: String = tip
		if tip == "taksi":
			model = "sedan"
			renk = "c9a227"
		elif tip == "polis":
			model = "sedan"
			renk = "0e1424"
		for c in n.get_children():
			n.remove_child(c)
			c.queue_free()
		var govde: MeshInstance3D = Araba.araba(model, Color(renk), _far_mat)
		n.add_child(govde)
		if tip == "taksi" or tip == "polis":
			var kt := BoxMesh.new()
			kt.size = Vector3(0.7, 0.22, 0.3)
			kt.material = _boya("f2ead0" if tip == "taksi" else "b3202a")
			var tabela := MeshInstance3D.new()
			tabela.mesh = kt
			tabela.position = Vector3(0, 2.15, -0.5)
			govde.add_child(tabela)
			a["ad"] = ("Taksi · " if tip == "taksi" else "Polis · ") + String(a["ad"])
		return
	var tut: Node3D = n.get_child(0)
	var govde_mi: MeshInstance3D = tut.get_child(0)
	govde_mi.material_override = _boya(st["giysi"][randi() % st["giysi"].size()])
	if not a.has("sapka"):
		var s := Node3D.new()
		tut.add_child(s)
		_parca(s, 0.24, 0.24, 0.04, 1.70)   # siper
		_parca(s, 0.14, 0.16, 0.16, 1.80)   # tepe
		a["sapka"] = s
	var sp: Node3D = a["sapka"]
	sp.visible = randf() < float(st["sapka_oran"])
	var tur: String = st["sapka"]
	var siper: MeshInstance3D = sp.get_child(0)
	var tepe: MeshInstance3D = sp.get_child(1)
	siper.scale = Vector3.ONE * (0.82 if tur == "kasket" else 1.15)
	tepe.scale = Vector3(1.0, 2.2 if tur == "silindir" else (0.6 if tur == "kasket" else 1.0), 1.0)
	tepe.position.y = 1.88 if tur == "silindir" else (1.75 if tur == "kasket" else 1.80)
	var sr: String = "141416" if tur == "silindir" else ["2a241e", "3a3128", "1c1c20", "4a3a2a"][randi() % 4]
	siper.material_override = _boya(sr)
	tepe.material_override = _boya(sr)

# Yağmurda yayaların çoğu şemsiye açar.
func _semsiye(a: Dictionary, yagmur: bool) -> void:
	var ac: bool = yagmur and int(a["id"]) % 3 != 0
	if not a.has("semsiye"):
		if not ac:
			return
		var s := Node3D.new()
		(a["n"] as Node3D).get_child(0).add_child(s)
		var kubbe := _parca(s, 0.02, 0.55, 0.2, 2.12)
		kubbe.material_override = _boya(["17171b", "17171b", "4a1c22", "1f2f45"][int(a["id"]) % 4])
		var sap := _parca(s, 0.015, 0.015, 0.8, 1.7)
		sap.position.x = 0.14
		sap.material_override = _boya("3a3128")
		a["semsiye"] = s
	(a["semsiye"] as Node3D).visible = ac

# ---------- fare üstünde isim (küçük, sadece bilgi) ----------
func _etiket_hazirla() -> void:
	_hov_etiket = Label3D.new()
	_hov_etiket.font = load("res://scripts/ui/tema.gd").yazi_tipi()
	_hov_etiket.font_size = 30
	_hov_etiket.pixel_size = 0.028
	_hov_etiket.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hov_etiket.no_depth_test = true
	_hov_etiket.outline_size = 8
	_hov_etiket.modulate = Color(0.92, 0.9, 0.82, 0.92)
	_hov_etiket.render_priority = 3
	_hov_etiket.visible = false
	add_child(_hov_etiket)

func _fare_isim(delta: float) -> void:
	_hov_sure -= delta
	if _hov_sure > 0.0:
		return
	_hov_sure = 0.06
	if _hov_etiket == null:
		_etiket_hazirla()
	var k: Camera3D = kamera.kamera()
	var fp := get_viewport().get_mouse_position() if test_fare.x < 0.0 else test_fare
	var o := k.project_ray_origin(fp)
	var d := k.project_ray_normal(fp)
	var en: Dictionary = {}
	var en_uz := 1e9
	for a in _ajan:
		var n: Node3D = a["n"]
		if not n.visible:
			continue
		var araba: bool = a["araba"]
		var p := n.global_position + Vector3(0, 1.4 if araba else 2.0, 0)
		var t := maxf((p - o).dot(d), 0.0)
		var uz := p.distance_to(o + d * t)
		if uz < (3.2 if araba else 1.9) and uz < en_uz:
			en_uz = uz
			en = a
	if en.is_empty():
		_hov_etiket.visible = false
		return
	var nn: Node3D = en["n"]
	_hov_etiket.text = ("Araba · %s" % en["ad"]) if en["araba"] else String(en["ad"])
	_hov_etiket.global_position = nn.global_position + Vector3(0, 3.6 if en["araba"] else 5.2, 0)
	_hov_etiket.visible = true

# Test: ekranda görünen en yakın yaya/arabayı bul, sahte fareyi üstüne koy.
func test_hedef(araba: bool) -> bool:
	var k: Camera3D = kamera.kamera()
	var vp := get_viewport().get_visible_rect().size
	var en := 1e9
	for a in _ajan:
		var n: Node3D = a["n"]
		if not n.visible or a["araba"] != araba:
			continue
		var y := n.global_position + Vector3(0, 1.4 if araba else 2.0, 0)
		if k.is_position_behind(y):
			continue
		var sp := k.unproject_position(y)
		if sp.x < 100 or sp.x > vp.x - 700 or sp.y < 120 or sp.y > vp.y - 150:
			continue
		var d := sp.distance_to(vp * 0.5)
		if d < en:
			en = d
			test_fare = sp
	return en < 1e9

# ---------- sakin konuşma baloncukları: kısa söylentiler, oyunun durumuna göre ----------
var _kb: Label3D
var _kb_sure := 0.0
var _kb_bekle := 6.0
var _kb_ajan: Dictionary = {}

func _soylenti(yer: String = "") -> String:
	var l: Array = ["Bu soğukta iş yok, para yok...", "Duydun mu? Yine bir ev soyulmuş.", "Gazeteyi okudun mu bugün?", "Kira yine arttı, bu böyle gitmez.", "Şu yeni gelen kim ola ki?"]
	var hv: Dictionary = oyun.hava()
	if hv["tur"] == "yagmur":
		l.append_array(["Bu yağmur hiç dinmeyecek mi?", "Şemsiyem yok, sırılsıklam oldum."])
	elif hv["tur"] == "kar":
		l.append_array(["Kar yine bastırdı...", "Ellerimi hissetmiyorum."])
	if oyun.mevsim() == "Yaz":
		l.append("Bu sıcakta insan nefes alamıyor.")
	if oyun.arama > 40.0:
		l.append_array(["Polisler bir yeri arıyormuş...", "Sokakta bir sürü polis var."])
	var sg: Dictionary = oyun.kis_k.salgin()
	if not sg.is_empty():
		l.append_array(["Hastalık yayılıyor, dışarı çıkmayın.", "Komşunun çocuğu da yatağa düştü."])
	var b: String = oyun.oyuncu_bolge
	if b != "" and oyun.bolge.has(b):
		var h: String = oyun.hakim_of(b)
		if h != "":
			l.append_array(["Buraların sahibi %s, bilirsin." % oyun.hakim_ad(h), "%s'a haraç vermeden dükkân açılmaz." % oyun.hakim_ad(h)])
		else:
			l.append("Buranın başında kimse yok, kafa kafaya gidiyoruz.")
	var yerli: Array = Stil.al(yer)["laf"]
	if not yerli.is_empty() and randf() < 0.5:
		l = yerli
	return l[randi() % l.size()]

func _konusma(delta: float) -> void:
	if _kb == null:
		_kb = Label3D.new()
		_kb.font = load("res://scripts/ui/tema.gd").yazi_tipi()
		_kb.font_size = 34
		_kb.pixel_size = 0.03
		_kb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_kb.no_depth_test = true
		_kb.outline_size = 12
		_kb.modulate = Color(1, 0.97, 0.85, 0.95)
		_kb.render_priority = 4
		_kb.visible = false
		add_child(_kb)
	if _kb_sure > 0.0:
		_kb_sure -= delta
		if _kb_sure <= 0.0 or _kb_ajan.is_empty() or not (_kb_ajan["n"] as Node3D).visible:
			_kb.visible = false
			_kb_sure = 0.0
		else:
			_kb.global_position = (_kb_ajan["n"] as Node3D).global_position + Vector3(0, 6.4, 0)
		return
	_kb_bekle -= delta
	if _kb_bekle > 0.0:
		return
	_kb_bekle = randf_range(7.0, 13.0)
	var saat: float = fmod(float(oyun.t), float(oyun.DAY)) / 60.0
	if saat < 6.0 or saat >= 23.0:
		return
	var en: Dictionary = {}
	var en_uz := 24.0
	for a in _ajan:
		if a["araba"]:
			continue
		var n: Node3D = a["n"]
		if not n.visible:
			continue
		var d := n.global_position.distance_to(oyuncu.global_position)
		if d > 6.0 and d < en_uz:
			en_uz = d
			en = a
	if en.is_empty():
		return
	_kb_ajan = en
	_kb.text = _soylenti(en.get("bolge", ""))
	_kb.visible = true
	_kb_sure = 5.0

# ---------- gazete satan çocuk: sabahları evin yakınında durur; tıklayınca gazete açılır ----------
var _gz: Node3D
var _gz_et: Label3D
var _gz_faz := 0.0
var _gz_ev := -2
var _gz_p := Vector3.ZERO

func _gazeteci_guncelle(delta: float) -> void:
	var saat: float = fmod(float(oyun.t), float(oyun.DAY)) / 60.0
	var ev: int = oyun._ev
	var acik: bool = saat >= 6.0 and saat < 12.0 and ev >= 0 and ev < harita.yerler.size()
	if _gz == null:
		if not acik:
			return
		_gz = Cubuk.kisi(Color("6b5a3a"), Color("d2a98a"))
		_gz.scale = Vector3.ONE * 2.0
		add_child(_gz)
		_gz_et = Label3D.new()
		_gz_et.font = load("res://scripts/ui/tema.gd").yazi_tipi()
		_gz_et.font_size = 34
		_gz_et.pixel_size = 0.03
		_gz_et.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_gz_et.no_depth_test = true
		_gz_et.outline_size = 12
		_gz_et.modulate = Color(1, 0.9, 0.55, 0.96)
		_gz_et.render_priority = 4
		_gz_et.text = "Gazete! Taze haberler!"
		add_child(_gz_et)
	_gz.visible = acik
	if not acik:
		_gz_et.visible = false
		return
	if _gz_ev != ev:
		_gz_ev = ev
		var kp: Vector3 = harita.kapi_nokta(ev, oyuncu.global_position)
		_gz_p = harita.serbest_nokta(kp + Vector3(2.5, 0, 2.5))
	var p: Vector3 = _gz_p
	_gz.global_position = p
	_gz_faz += delta
	_gz.get_child(0).position.y = absf(sin(_gz_faz * 3.0)) * 0.05
	var yakin: bool = oyuncu.global_position.distance_to(p) < 22.0
	_gz_et.visible = yakin and fmod(_gz_faz, 9.0) < 5.0
	_gz_et.global_position = p + Vector3(0, 5.2, 0)

# Fare ışını gazete çocuğuna değiyor mu? (sokak.gd tıklamada çağırır)
func gazeteci_isinla(o: Vector3, d: Vector3) -> bool:
	if _gz == null or not _gz.visible:
		return false
	var p: Vector3 = _gz.global_position + Vector3(0, 2.0, 0)
	var t := maxf((p - o).dot(d), 0.0)
	return p.distance_to(o + d * t) < 2.2
