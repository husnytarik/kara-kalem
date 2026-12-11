extends Node3D
# Harita sahnesinin (scenes/city/harita.tscn) çalışma zamanı beyni. Haritayı sen düzenlersin:
#   • Arazi: assets/environment/terrain/yukseklik.png ve renk.png (resim programında boya)
#   • Binalar: sahnede "Binalar" altındaki Bina düğümleri (taşı, çoğalt, boyutlandır, model ekle)
#   • Mahalleler: data/bolgeler.json (adı ve sınırları)
# Bu betik sahneyi okuyup yol ızgarasını, bina listesini ve mahalle sınırlarını kurar.

var bolgeler := {}                     # id -> {ad, x0, z0, x1, z1}
var yerler: Array[Dictionary] = []     # {ad, bolge, ozel, pos, aabb}
var _arazi: Node3D
var meydan: Node3D
var _iskeleler: Array[AABB] = []
var dolgu: Array[AABB] = []            # süs binalar (işletme değil; yine de engel ve görüş kesici)
var _dolgu_obb: Array = []             # {xf, yerel}: dönük süs binalar için tam kutu
var _izgara: AStarGrid2D
# Arka plan yol bulma: uzun bir A* 30-60 ms sürüyor, ana döngüde yapılırsa oyun tekliyor.
var _yol_kilit := Mutex.new()    # AStarGrid2D aynı anda iki aramayı kaldırmaz
var _is_kilit := Mutex.new()
var _is_var := Semaphore.new()
var _isler: Array = []           # [başlangıç, hedef, geri çağrı]
var _isci: Thread
var _isci_dur := false
var _gx0 := 0
var _gz0 := 0
const Yukleme := preload("res://scripts/ui/yukleme.gd")

func _ready() -> void:
	_arazi = get_node("Arazi")
	_bolgeleri_oku()
	# Sokak donanımı (köprü/iskele güverteleri, su, lamba, ağaç) yol bulmadan ÖNCE kurulur.
	Yukleme.nefes(0.3)
	var dekor := Node3D.new()
	dekor.set_script(load("res://scripts/core/sehir_dekor.gd"))
	dekor.harita = self
	add_child(dekor)
	Yukleme.nefes(0.36)
	meydan = Node3D.new()
	meydan.set_script(load("res://scripts/core/meydan.gd"))
	meydan.harita = self
	add_child(meydan)
	for n in get_tree().get_nodes_in_group("bina"):
		Yukleme.nefes(0.38)
		var a: AABB = n.dunya_aabb()
		var yerel := AABB(Vector3(-n.boyut.x / 2.0, 0, -n.boyut.z / 2.0), n.boyut)
		if n.dolgu:
			dolgu.append(a)
			_dolgu_obb.append({"xf": n.global_transform, "ters": n.global_transform.affine_inverse(), "yerel": yerel, "aabb": a})
			continue
		var mb: String = bolge_at(n.global_position)
		yerler.append({"ad": n.ad, "bolge": mb if mb != "" else n.bolge, "ozel": n.ozel, "pos": n.global_position, "aabb": a,
			"xf": n.global_transform, "ters": n.global_transform.affine_inverse(), "yerel": yerel})
	var modelli := Node3D.new()   # süs binalara 3D model (yakında), uzakta kutu
	modelli.set_script(load("res://scripts/core/bina_model.gd"))
	add_child(modelli)
	modelli.kur(self, get_tree().get_nodes_in_group("bina"))
	set_meta("bina_model", modelli)
	for n in get_tree().get_nodes_in_group("iskele"):
		var m := n as MeshInstance3D
		_iskeleler.append(m.global_transform * m.mesh.get_aabb())
	var yollar := Node3D.new()   # köprü güverteleri bilindikten sonra: asfalt köprünün üstünden geçer
	yollar.set_script(load("res://scripts/core/yol_seritleri.gd"))
	yollar.harita = self
	add_child(yollar)
	_izgara_kur()
	_yaya_agirlik()

func _bolgeleri_oku() -> void:
	var f := FileAccess.open("res://data/bolgeler.json", FileAccess.READ)
	if f == null:
		push_error("data/bolgeler.json okunamadı")
		return
	bolgeler = JSON.parse_string(f.get_as_text())

# ---------- yükseklik, mahalle ----------
func yuk(x: float, z: float, iskele: bool = true) -> float:
	if iskele:
		for a in _iskeleler:
			if x >= a.position.x and x <= a.end.x and z >= a.position.z and z <= a.end.z:
				return a.end.y
	return _arazi.yuk(x, z)

func merkez(id: String) -> Vector3:
	var b: Dictionary = bolgeler[id]
	var c := poly_agirlik(b)
	return Vector3(c.x, yuk(c.x, c.y), c.y)

# Mahalle çokgeninin ağırlık merkezi (çokgen yoksa dikdörtgen merkezi).
func poly_agirlik(b: Dictionary) -> Vector2:
	var pl: Array = b.get("poly", [])
	if pl.size() < 3:
		return Vector2((b["x0"] + b["x1"]) / 2.0, (b["z0"] + b["z1"]) / 2.0)
	var A := 0.0
	var cx := 0.0
	var cz := 0.0
	for i in pl.size():
		var p: Array = pl[i]
		var q: Array = pl[(i + 1) % pl.size()]
		var cr: float = p[0] * q[1] - q[0] * p[1]
		A += cr
		cx += (p[0] + q[0]) * cr
		cz += (p[1] + q[1]) * cr
	if absf(A) < 0.001:
		return Vector2((b["x0"] + b["x1"]) / 2.0, (b["z0"] + b["z1"]) / 2.0)
	return Vector2(cx / (3.0 * A), cz / (3.0 * A))

func bolge_at(p: Vector3) -> String:
	for id in bolgeler:
		var b: Dictionary = bolgeler[id]
		if p.x >= b["x0"] and p.x < b["x1"] and p.z >= b["z0"] and p.z < b["z1"]:
			var pl: Array = b.get("poly", [])
			if pl.size() < 3 or _poly_ici(pl, p.x, p.z):
				return id
	return ""

func _poly_ici(pl: Array, x: float, z: float) -> bool:
	var ic := false
	var j := pl.size() - 1
	for i in pl.size():
		var a: Array = pl[i]
		var c: Array = pl[j]
		if (a[1] > z) != (c[1] > z) and x < (c[0] - a[0]) * (z - a[1]) / (c[1] - a[1]) + a[0]:
			ic = not ic
		j = i
	return ic

# ---------- yol bulma (1 m'lik ızgara, A*) ----------
# Yürünür: mahalle sınırları içi. Kapalı: binalar, kaideler. Açık: iskeleler.
func _rect(a: AABB, pay: float) -> Rect2i:
	var x0 := int(floor(a.position.x - pay)) - _gx0
	var z0 := int(floor(a.position.z - pay)) - _gz0
	var x1 := int(ceil(a.end.x + pay)) - _gx0
	var z1 := int(ceil(a.end.z + pay)) - _gz0
	return Rect2i(x0, z0, x1 - x0, z1 - z0)

const SU_ESIK := 0.3

# Dönük bir binanın taban izini (1 m pay ile) ızgarada kapat.
func _kutu_kapat(xf: Transform3D, yerel: AABB, kaba: Variant) -> void:
	var ters := xf.affine_inverse()
	var a: AABB = kaba if kaba != null else xf * yerel
	if kaba == null:
		a = AABB(xf * Vector3(yerel.position.x, 0, yerel.position.z), Vector3.ZERO)
		for sx in [0.0, 1.0]:
			for sz in [0.0, 1.0]:
				a = a.expand(xf * Vector3(yerel.position.x + sx * yerel.size.x, 0, yerel.position.z + sz * yerel.size.z))
	var r := _rect(a, 1.0)
	for gz in range(r.position.y, r.end.y):
		for gx in range(r.position.x, r.end.x):
			if not _izgara.is_in_boundsv(Vector2i(gx, gz)):
				continue
			var l := ters * Vector3(_gx0 + gx + 0.5, 0, _gz0 + gz + 0.5)
			if absf(l.x - (yerel.position.x + yerel.size.x / 2.0)) <= yerel.size.x / 2.0 + 1.0 and absf(l.z - (yerel.position.z + yerel.size.z / 2.0)) <= yerel.size.z / 2.0 + 1.0:
				_izgara.set_point_solid(Vector2i(gx, gz), true)

func _izgara_kur() -> void:
	_gx0 = int(floor(_arazi.x0))
	_gz0 = int(floor(_arazi.z0))
	_izgara = AStarGrid2D.new()
	_izgara.region = Rect2i(0, 0, int(_arazi.genislik), int(_arazi.derinlik))
	_izgara.cell_size = Vector2.ONE
	_izgara.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_izgara.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_izgara.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_izgara.update()
	_izgara.fill_solid_region(_izgara.region, true)
	for id in bolgeler:
		var b: Dictionary = bolgeler[id]
		_izgara.fill_solid_region(Rect2i(int(b["x0"]) - _gx0, int(b["z0"]) - _gz0, int(b["x1"] - b["x0"]), int(b["z1"] - b["z0"])), false)
	# su (göl, nehir) yürünmez; iskele ve köprüler aşağıda yeniden açılır
	var yim: Image = _arazi.yukseklik_resmi()
	var yw := yim.get_width()
	var yh := yim.get_height()
	var yv := yim.get_data()
	var esik := int(ceil((SU_ESIK - _arazi.min_h) / (_arazi.max_h - _arazi.min_h) * 255.0))
	for gz in int(_arazi.derinlik):
		Yukleme.nefes(0.41)
		var j := mini(int((gz + 0.5) / _arazi.derinlik * yh), yh - 1) * yw
		for gx in int(_arazi.genislik):
			if yv[j + mini(int((gx + 0.5) / _arazi.genislik * yw), yw - 1)] < esik:
				_izgara.set_point_solid(Vector2i(gx, gz), true)
	for n in get_tree().get_nodes_in_group("kaide"):
		var m := n as MeshInstance3D
		_izgara.fill_solid_region(_rect(m.global_transform * m.mesh.get_aabb(), 1.0), true)
	for y in yerler:
		Yukleme.nefes(0.42)
		_kutu_kapat(y["xf"], y["yerel"], y["aabb"])
	for o in _dolgu_obb:
		Yukleme.nefes(0.43)
		_kutu_kapat(o["xf"], o["yerel"], null)
	for a in _iskeleler:
		var r := _rect(a, -0.5)
		r.position.y -= 1
		r.size.y += 1
		_izgara.fill_solid_region(r, false)

# Yaya ağırlıkları (yol grafiği = tek kaynak, data/yol_grafi.json): kaldırım en ucuz, yol ortası biraz pahalı
# (karşıya geçilebilir ama kaldırım tercih edilir), yol dışı (bina arası boşluk, arka bahçe) pahalı.
# Böylece A* binalar arasındaki dar boşluklara girmez; yine de her yerden geçilebilir.
const AG_KALDIRIM := 1.0
const AG_YOL := 1.6
const AG_DIS := 3.0
const AG_KALDIRIM_GENIS := 3.2   # asfalt kenarından itibaren kaldırım bandı (m)

var _bant := PackedByteArray()
func _yaya_agirlik() -> void:
	var f := FileAccess.open("res://data/yol_grafi.json", FileAccess.READ)
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	var w: int = _izgara.region.size.x
	var hh: int = _izgara.region.size.y
	# her hücre için: en yakın kenara göre "bant" (0 yok, 1 kaldırım, 2 yol)
	_bant.resize(w * hh)
	var bant := _bant
	for e in d["kenarlar"]:
		var yari: float = float(e["asfalt"]) * 0.5
		var r: float = yari + AG_KALDIRIM_GENIS
		var pts: Array = e["pts"]
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			var ab := b - a
			var l2 := maxf(ab.length_squared(), 0.0001)
			var gx0 := maxi(int(floor(minf(a.x, b.x) - r)) - _gx0, 0)
			var gx1 := mini(int(ceil(maxf(a.x, b.x) + r)) - _gx0, w - 1)
			var gz0 := maxi(int(floor(minf(a.y, b.y) - r)) - _gz0, 0)
			var gz1 := mini(int(ceil(maxf(a.y, b.y) + r)) - _gz0, hh - 1)
			for gz in range(gz0, gz1 + 1):
				for gx in range(gx0, gx1 + 1):
					var c := Vector2(_gx0 + gx + 0.5, _gz0 + gz + 0.5)
					var t := clampf((c - a).dot(ab) / l2, 0.0, 1.0)
					var dist := c.distance_to(a + ab * t)
					if dist > r:
						continue
					var k := gz * w + gx
					if dist <= yari:
						bant[k] = 2
					elif bant[k] == 0:
						bant[k] = 1
	for gz in hh:
		if gz % 64 == 0:
			Yukleme.nefes(0.46)
		for gx in w:
			var v := Vector2i(gx, gz)
			if _izgara.is_point_solid(v):
				continue
			var m := bant[gz * w + gx]
			_izgara.set_point_weight_scale(v, AG_YOL if m == 2 else (AG_KALDIRIM if m == 1 else AG_DIS))

# Doğrulama (--yoltest): rastgele bina çiftleri arası yolların ne kadarı yol/kaldırım bandında, ne kadarı yol dışı.
func yaya_test(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var toplam := 0.0
	var disari := 0.0
	var yolsuz := 0
	var t0 := Time.get_ticks_msec()
	for k in n:
		var a: Dictionary = yerler[rng.randi() % yerler.size()]
		var b: Dictionary = yerler[rng.randi() % yerler.size()]
		var y := yol_bul(kapi_nokta(yerler.find(a), a["pos"]), kapi_nokta(yerler.find(b), a["pos"]))
		if y.size() < 2:
			yolsuz += 1
			continue
		for i in y.size() - 1:
			var l := y[i].distance_to(y[i + 1])
			var adim := maxi(int(l), 1)
			for j in adim:
				var q := y[i].lerp(y[i + 1], float(j) / adim)
				toplam += l / adim
				var hc := _hucre(q)
				if _bant.is_empty() or _bant[hc.y * _izgara.region.size.x + hc.x] == 0:
					disari += l / adim
	print("YOLTEST yol: ", n - yolsuz, "/", n, "  toplam m: ", int(toplam), "  yol disi %: ", snappedf(100.0 * disari / maxf(toplam, 1.0), 0.1), "  ms: ", Time.get_ticks_msec() - t0)

# Görüş/yürüme için: bu nokta bina, kaide ya da mahalle dışı mı?
func engelli(p: Vector3) -> bool:
	return _izgara.is_point_solid(_hucre(p))

func _hucre(p: Vector3) -> Vector2i:
	var r := _izgara.region.size
	return Vector2i(clampi(int(floor(p.x)) - _gx0, 0, r.x - 1), clampi(int(floor(p.z)) - _gz0, 0, r.y - 1))

func _acik(c: Vector2i) -> Vector2i:
	if not _izgara.is_point_solid(c):
		return c
	for r in range(1, 60):
		var en := Vector2i(-1, -1)
		var en_d := 1e9
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var q := c + Vector2i(dx, dz)
				if _izgara.is_in_boundsv(q) and not _izgara.is_point_solid(q) and float(dx * dx + dz * dz) < en_d:
					en = q
					en_d = float(dx * dx + dz * dz)
		if en.x >= 0:
			return en
	return c

# Verilen noktaya en yakın yürünebilir nokta (başlangıç/ışınlama için).
func serbest_nokta(p: Vector3) -> Vector3:
	var c := _acik(_hucre(p))
	c = _ana_hucre(c)
	var x := _gx0 + c.x + 0.5
	var z := _gz0 + c.y + 0.5
	return Vector3(x, yuk(x, z), z)

# Bina çevresinde, "from" noktasına en yakın açık ve ana bölgeye bağlı nokta (binaya hangi yandan yaklaşılıyorsa o yan).
func kapi_nokta(i: int, from: Vector3) -> Vector3:
	var ab: AABB = yerler[i]["aabb"]
	var en := Vector3.ZERO
	var en_d := 1e18
	var pay := 1.5
	var x0 := ab.position.x - pay
	var x1 := ab.end.x + pay
	var z0 := ab.position.z - pay
	var z1 := ab.end.z + pay
	var aday: Array = []
	var x := x0
	while x <= x1:
		aday.append(Vector2(x, z0))
		aday.append(Vector2(x, z1))
		x += 1.5
	var z := z0
	while z <= z1:
		aday.append(Vector2(x0, z))
		aday.append(Vector2(x1, z))
		z += 1.5
	if _bilesen.is_empty():
		_bilesen_kur()
	_ana_hucre(_acik(_hucre(yerler[i]["pos"])))   # ana bölge numarasını belirler
	var w: int = _izgara.region.size.x
	for q in aday:
		var c := _hucre(Vector3(q.x, 0, q.y))
		if not _izgara.is_in_boundsv(c) or _izgara.is_point_solid(c):
			continue
		if _ana_no != 0 and _bilesen[c.y * w + c.x] != _ana_no:
			continue
		var d: float = (q.x - from.x) * (q.x - from.x) + (q.y - from.z) * (q.y - from.z)
		if d < en_d:
			en_d = d
			en = Vector3(q.x, 0, q.y)
	if en_d > 1e17:
		return serbest_nokta(yerler[i]["pos"])
	return serbest_nokta(en)

# Hücre kapalı bir cep içindeyse (binalar arasında sıkışık), en yakın ana (en büyük) bileşen hücresine kaydır.
var _ana_no := 0
func _ana_hucre(c: Vector2i) -> Vector2i:
	if _bilesen.is_empty():
		_bilesen_kur()
	var w: int = _izgara.region.size.x
	if _bilesen[c.y * w + c.x] == _ana_no:
		return c
	for r in range(1, 80):
		var bu := Vector2i(-1, -1)
		var bd := 1e9
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var q := c + Vector2i(dx, dz)
				if _izgara.is_in_boundsv(q) and _bilesen[q.y * w + q.x] == _ana_no and float(dx * dx + dz * dz) < bd:
					bu = q
					bd = float(dx * dx + dz * dz)
		if bu.x >= 0:
			return bu
	return c

# Yürünebilir hücreleri bağlı bileşenlere ayır (bir kez; ulaşılamayan hedefte pahalı A* taramasını önler).
var _bilesen := PackedInt32Array()
func _bilesen_kur() -> void:
	var w: int = _izgara.region.size.x
	var hh: int = _izgara.region.size.y
	_ana_no = 0
	_bilesen.resize(w * hh)
	_bilesen.fill(0)
	var no := 0
	var ana_boy := 0   # en büyük bileşen = ana yol ağı
	for bas in w * hh:
		if bas % 2048 == 0:
			Yukleme.nefes()
		if _bilesen[bas] != 0 or _izgara.is_point_solid(Vector2i(bas % w, bas / w)):
			continue
		no += 1
		var yig := PackedInt32Array([bas])
		_bilesen[bas] = no
		var adim := 0
		while not yig.is_empty():
			adim += 1
			if adim % 2048 == 0:
				Yukleme.nefes(0.52 + 0.18 * minf(float(adim) / (w * hh), 1.0))
			var c: int = yig[yig.size() - 1]
			yig.resize(yig.size() - 1)
			var cx := c % w
			var cz := c / w
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = cx + d.x
				var nz: int = cz + d.y
				if nx < 0 or nz < 0 or nx >= w or nz >= hh:
					continue
				var k: int = nz * w + nx
				if _bilesen[k] == 0 and not _izgara.is_point_solid(Vector2i(nx, nz)):
					_bilesen[k] = no
					yig.append(k)
		if adim > ana_boy:
			ana_boy = adim
			_ana_no = no

# Hedef hücreye yol yoksa (kapalı cep), başlangıçla aynı bölgedeki en yakın açık hücreye yol ara.
func _yakin_ulasilabilir(ga: Vector2i, gb: Vector2i) -> Array[Vector2i]:
	if _bilesen.is_empty():
		_bilesen_kur()
	var w: int = _izgara.region.size.x
	var no: int = _bilesen[ga.y * w + ga.x]
	var bos: Array[Vector2i] = []
	if no == 0:
		return bos
	for r in range(1, 80):
		var en := Vector2i(-1, -1)
		var en_d := 1e9
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var q := gb + Vector2i(dx, dz)
				if not _izgara.is_in_boundsv(q) or _bilesen[q.y * w + q.x] != no:
					continue
				var d := float(dx * dx + dz * dz)
				if d < en_d:
					en = q
					en_d = d
		if en.x >= 0:
			return _izgara.get_id_path(ga, en)
	return bos

# yol_bul'un bekletmeyen hali: sonuç hazır olunca geri.call(yol) ana döngüde çağrılır.
func yol_iste(a: Vector3, b: Vector3, geri: Callable) -> void:
	if _isci == null:
		if _bilesen.is_empty():
			_bilesen_kur()
		_isci = Thread.new()
		_isci.start(_isci_dongu, Thread.PRIORITY_LOW)
	_is_kilit.lock()
	_isler.append([a, b, geri])
	_is_kilit.unlock()
	_is_var.post()

func _isci_dongu() -> void:
	while true:
		_is_var.wait()
		_is_kilit.lock()
		var dur := _isci_dur
		var istek: Array = [] if dur else _isler.pop_front()
		_is_kilit.unlock()
		if dur:
			return
		var yol := yol_bul(istek[0], istek[1])
		(istek[2] as Callable).call_deferred(yol)

func _exit_tree() -> void:
	if _isci == null:
		return
	_is_kilit.lock()
	_isci_dur = true
	_is_kilit.unlock()
	_is_var.post()
	_isci.wait_to_finish()
	_isci = null

# Dünya koordinatından dünya koordinatına yol (köşe noktaları). Boşsa ulaşılamaz.
func yol_bul(a: Vector3, b: Vector3) -> PackedVector3Array:
	_yol_kilit.lock()
	var yol := _yol_hesapla(a, b)
	_yol_kilit.unlock()
	return yol

func _yol_hesapla(a: Vector3, b: Vector3) -> PackedVector3Array:
	var cikti := PackedVector3Array()
	var ga := _acik(_hucre(a))
	var gb := _acik(_hucre(b))
	if _bilesen.is_empty():
		_bilesen_kur()
	var w: int = _izgara.region.size.x
	var ham: Array[Vector2i] = []
	if _bilesen[ga.y * w + ga.x] == _bilesen[gb.y * w + gb.x]:
		ham = _izgara.get_id_path(ga, gb)   # farklı bölgedeyse A* boşuna tüm haritayı tarar
	if ham.is_empty() and ga != gb:
		ham = _yakin_ulasilabilir(ga, gb)
	for i in ham.size():
		var p: Vector2i = ham[i]
		if i > 0 and i < ham.size() - 1:
			var sonraki: Vector2i = ham[i + 1]
			if sonraki - p == p - ham[i - 1]:
				continue   # düz giden noktaları at
		var x := _gx0 + p.x + 0.5
		var z := _gz0 + p.y + 0.5
		cikti.append(Vector3(x, yuk(x, z), z))
	return cikti

# ---------- savaş alanı seçimi ----------
# Konuma en yakın savaş seviyesi. Önce sahnede senin koyduğun "savas_alani" düğümleri (150 m içinde),
# yoksa kural: iskele/liman mahallesi -> liman, bir binanın kapısındaysan -> ic, aksi halde sokak.
func savas_alani(p: Vector3) -> Dictionary:
	var en: Node = null
	var en_uz := 150.0
	for n in get_tree().get_nodes_in_group("savas_alani"):
		var d: float = (n as Node3D).global_position.distance_to(p)
		if d < en_uz:
			en_uz = d
			en = n
	if en != null:
		return {"tur": en.tur, "sahne": en.sahne.resource_path if en.sahne else ""}
	if bolge_at(p) == "docks":
		return {"tur": "liman", "sahne": ""}
	for y in yerler:
		if (y["aabb"] as AABB).grow(3.0).has_point(Vector3(p.x, y["aabb"].position.y + 1.0, p.z)):
			return {"tur": "ic", "sahne": ""}
	return {"tur": "sokak", "sahne": ""}

# ---------- seçim (fare) ----------
# Işının çarptığı bina (yerler indeksi) ya da -1.
func yer_isinla(o: Vector3, n: Vector3) -> int:
	var en := -1
	var en_d := 1e9
	for i in yerler.size():
		var y: Dictionary = yerler[i]
		if (y["aabb"] as AABB).intersects_ray(o, n) == null:   # ucuz ön eleme (dünya kutusu)
			continue
		var ters: Transform3D = y["ters"]
		var h = (y["yerel"] as AABB).intersects_ray(ters * o, ters.basis * n)
		if h != null:
			var d := (ters * o).distance_to(h)
			if d < en_d:
				en_d = d
				en = i
	for ob in _dolgu_obb:   # süs bina önündeyse tıklama ona çarpar
		if (ob["aabb"] as AABB).intersects_ray(o, n) == null:
			continue
		var t2: Transform3D = ob["ters"]
		var h2 = (ob["yerel"] as AABB).intersects_ray(t2 * o, t2.basis * n)
		if h2 != null and (t2 * o).distance_to(h2) < en_d:
			return -1
	return en

# Işının araziyle kesiştiği nokta (adım adım ilerleyerek).
func arazi_isinla(o: Vector3, n: Vector3) -> Variant:
	var t := 0.0
	var onceki := 0.0
	while t < 1500.0:
		var p := o + n * t
		if p.y <= yuk(p.x, p.z, false):
			var lo := onceki
			var hi := t
			for k in 12:
				var mid := (lo + hi) / 2.0
				var q := o + n * mid
				if q.y <= yuk(q.x, q.z, false):
					hi = mid
				else:
					lo = mid
			var r := o + n * hi
			return Vector3(r.x, yuk(r.x, r.z), r.z)
		onceki = t
		t += 2.0
	return null
