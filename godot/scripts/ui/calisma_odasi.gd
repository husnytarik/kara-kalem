extends Node3D
# Ana menüdeki çalışma odası: sabit kameralı, tamamen kodla üretilen canlı 3D sahne.
# Oyun durumu `ozet` ile gelir (oda.gd); oda ona göre dolar: para, silah, adam (şapkalar), aranma, mahalle...
# Eşya yerleri sabittir; yalnızca modeller/malzemeler değişir (özelleştirme için `oda_ozel`).

const OdaMobilya := preload("res://scripts/core/oda_mobilya.gd")
const Oda := preload("res://scripts/core/oda.gd")

var _ozet: Dictionary = {}
var _ozel: Dictionary = {}
var _t := 0.0
var _kamera: Camera3D
var _lamba: OmniLight3D
var _siren: OmniLight3D
var _perdeler: Array = []
var _dk: Node3D
var _sa: Node3D
var _rng := RandomNumberGenerator.new()

# ---------- malzeme / parça yardımcıları ----------
func _mat(renk: Color, kaba: float = 0.8, metal: float = 0.0, emis: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = renk
	m.roughness = kaba
	m.metallic = metal
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = renk
		m.emission_energy_multiplier = emis
	return m

func _kutu(ebv: Node3D, boy: Vector3, poz: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = boy
	mi.mesh = bm
	mi.position = poz
	mi.material_override = m
	ebv.add_child(mi)
	return mi

func _sil(ebv: Node3D, yaricap: float, yuk: float, poz: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = yaricap
	cm.bottom_radius = yaricap
	cm.height = yuk
	cm.radial_segments = 16
	mi.mesh = cm
	mi.position = poz
	mi.rotation_degrees = rot
	mi.material_override = m
	ebv.add_child(mi)
	return mi

# Katalog modeli (assets/environment/furniture/katalog_v2/modeller/<tür>/<ad>.gltf). boy: hedef genişlik/yükseklik ölçeği (çarpan).
func _model(ebv: Node3D, ad: String, poz: Vector3, rot_y: float = 0.0, olcek: Vector3 = Vector3.ONE) -> Node3D:
	var yol := _model_yolu(ad)
	if yol == "":
		return null
	var n: Node3D = (load(yol) as PackedScene).instantiate()
	n.position = poz
	n.rotation_degrees.y = rot_y
	n.scale = olcek
	ebv.add_child(n)
	return n

const KATALOG_KLASOR := "res://assets/environment/furniture/katalog_v2/modeller/"
const TURLER := ["masa", "oturma", "hali", "depolama", "dekor", "duvar", "masa_ustu", "aydinlatma", "oda"]

func _model_yolu(ad: String) -> String:
	for t in TURLER:
		var yol := "%s%s/%s.gltf" % [KATALOG_KLASOR, t, ad]
		if ResourceLoader.exists(yol):
			return yol
	return ""

# Hazır oda modelindeki dokulu malzeme (parke, duvar kağıdı, lambri); kutulara dünya koordinatında döşenir.
func _oda_malzemeleri() -> Dictionary:
	var sonuc := {}
	var yol := _model_yolu("Yazihane_Oda")
	if yol == "":
		return sonuc
	var kok: Node = (load(yol) as PackedScene).instantiate()
	for mi in kok.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i) as StandardMaterial3D
			if m != null and not sonuc.has(m.resource_name):
				var k: StandardMaterial3D = m.duplicate()
				k.uv1_triplanar = true
				k.uv1_world_triplanar = true
				k.uv1_scale = Vector3.ONE * 0.6
				sonuc[m.resource_name] = k
	kok.free()
	return sonuc

# Katalogdan seçili mobilya (oyun içinde değiştirilebilir). poz: yuvanın taban konumu.
func _mob(yuva: String, ebv: Node3D, poz: Vector3 = Vector3.ZERO, ek_olcek: Vector3 = Vector3.ONE) -> Node3D:
	var s: Dictionary = OdaMobilya.secili(_ozet.get("mob", {}), yuva)
	var ol: Vector3 = s.get("olcek", Vector3.ONE)
	return _model(ebv, String(s["model"]), poz + (s.get("yer", Vector3.ZERO) as Vector3), float(s.get("rot", 0.0)), ol * ek_olcek)

func _grup(ebv: Node3D, poz: Vector3, rot_y: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = poz
	n.rotation_degrees.y = rot_y
	ebv.add_child(n)
	return n

# ---------- kurulum ----------
func kur(ozet: Dictionary, ozel: Dictionary = {}) -> void:
	_ozet = Oda.varsayilan()
	_ozet.merge(ozet, true)
	_ozel = ozel
	_rng.seed = 1920
	_cevre()
	_kabuk()
	_pencere()
	_perde_kur()
	_masa()
	_sandalye()
	_koltuk()
	_kitaplik()
	_dusman_panosu()
	_silah_dolabi()
	_harita()
	_saat()
	_sapkalik()
	_kasa()
	_isik()
	_kamera = Camera3D.new()
	_kamera.fov = 46.0
	add_child(_kamera)
	_kamera_yerlestir(0.0)

func _cevre() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.025, 0.05)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.30, 0.26, 0.28)
	e.ambient_light_energy = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.5
	e.glow_bloom = 0.1
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)

func _kamera_yerlestir(t: float) -> void:
	_kamera.position = Vector3(2.0 + sin(t * 0.25) * 0.05, 1.72 + sin(t * 0.17) * 0.02, 3.8)
	_kamera.look_at(Vector3(-0.35, 1.0, -1.2))

# ---------- oda kabuğu ----------
func _kabuk() -> void:
	var duvar := _mat(_ozel.get("duvar", Color(0.30, 0.22, 0.17)), 0.95)
	var lambri := _mat(Color(0.16, 0.10, 0.07), 0.6)
	var zemin := _mat(Color(0.22, 0.13, 0.08), 0.45)
	var doku := _oda_malzemeleri()
	if doku.has("v2_plaster") and not _ozel.has("duvar"):
		duvar = doku["v2_plaster"]
	lambri = doku.get("v2_walnut", lambri)
	zemin = doku.get("v2_floor1", zemin)
	_kutu(self, Vector3(6.4, 0.1, 5.4), Vector3(0, -0.05, 0.2), zemin)
	# arka duvar: pencere deliği (x 0.6..2.6, y 0.9..2.3)
	_kutu(self, Vector3(3.6, 3.0, 0.1), Vector3(-1.2, 1.5, -2.45), duvar)
	_kutu(self, Vector3(0.4, 3.0, 0.1), Vector3(2.8, 1.5, -2.45), duvar)
	_kutu(self, Vector3(2.0, 0.9, 0.1), Vector3(1.6, 0.45, -2.45), duvar)
	_kutu(self, Vector3(2.0, 0.7, 0.1), Vector3(1.6, 2.65, -2.45), duvar)
	_kutu(self, Vector3(0.1, 3.0, 5.2), Vector3(-3.05, 1.5, 0.1), duvar)
	# lambri ve süpürgelik
	_kutu(self, Vector3(6.0, 0.95, 0.04), Vector3(0, 0.48, -2.37), lambri)
	_kutu(self, Vector3(0.04, 0.95, 5.0), Vector3(-2.97, 0.48, 0.1), lambri)
	_kutu(self, Vector3(6.0, 0.06, 0.06), Vector3(0, 0.97, -2.35), _mat(Color(0.12, 0.07, 0.05), 0.5))
	# halı
	if _ozel.has("hali") or _mob("hali", self, Vector3(0.3, 0.0, -0.35)) == null:
		_kutu(self, Vector3(3.0, 0.02, 2.2), Vector3(0.3, 0.01, -0.35), _mat(_ozel.get("hali", Color(0.38, 0.09, 0.10)), 1.0))
		_kutu(self, Vector3(2.7, 0.025, 1.9), Vector3(0.3, 0.012, -0.35), _mat(Color(0.28, 0.06, 0.08), 1.0))

# ---------- pencere ve dış dünya ----------
func _pencere() -> void:
	var cerceve := _mat(Color(0.12, 0.08, 0.06), 0.5)
	for p in [[Vector3(2.0, 0.07, 0.12), Vector3(1.6, 0.9, -2.42)], [Vector3(2.0, 0.07, 0.12), Vector3(1.6, 2.3, -2.42)],
			[Vector3(0.07, 1.4, 0.12), Vector3(0.6, 1.6, -2.42)], [Vector3(0.07, 1.4, 0.12), Vector3(2.6, 1.6, -2.42)],
			[Vector3(0.05, 1.4, 0.08), Vector3(1.6, 1.6, -2.42)], [Vector3(2.0, 0.05, 0.08), Vector3(1.6, 1.6, -2.42)]]:
		_kutu(self, p[0], p[1], cerceve)
	_kutu(self, Vector3(2.3, 0.06, 0.28), Vector3(1.6, 0.9, -2.3), _mat(Color(0.2, 0.13, 0.09), 0.5))   # denizlik
	# ufuk silueti: koyu bloklar ve birkaç yanık pencere
	var sil := _mat(Color(0.035, 0.04, 0.07), 1.0)
	var x := -4.0
	while x < 9.0:
		var w := _rng.randf_range(0.8, 1.8)
		var h := _rng.randf_range(2.0, 6.5)
		_kutu(self, Vector3(w, h, 0.5), Vector3(x + w * 0.5, h * 0.5 - 0.6, -9.0), sil)
		for i in _rng.randi_range(0, 4):
			var pc := Color(1.0, 0.78, 0.42) if _rng.randf() < 0.8 else Color(0.8, 0.9, 1.0)
			_kutu(self, Vector3(0.12, 0.16, 0.05), Vector3(x + _rng.randf_range(0.1, w - 0.1), _rng.randf_range(0.0, h - 0.5) - 0.6, -8.72), _mat(pc, 1.0, 0.0, 1.6))
		x += w + _rng.randf_range(0.0, 0.3)
	# yağmur
	var y := CPUParticles3D.new()
	y.position = Vector3(1.6, 3.3, -3.3)
	y.amount = 160
	y.lifetime = 0.55
	y.preprocess = 1.0
	y.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	y.emission_box_extents = Vector3(1.4, 0.05, 0.6)
	y.direction = Vector3(-0.08, -1, 0)
	y.spread = 1.5
	y.gravity = Vector3.ZERO
	y.initial_velocity_min = 7.0
	y.initial_velocity_max = 8.5
	var ym := BoxMesh.new()
	ym.size = Vector3(0.006, 0.26, 0.006)
	ym.material = _mat(Color(0.7, 0.8, 1.0, 0.5), 1.0, 0.0, 1.2)
	(ym.material as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	y.mesh = ym
	add_child(y)
	# karakol aracı ışıkları: aranma yüksekse sokakta kırmızı-mavi yanıp söner
	_siren = OmniLight3D.new()
	_siren.position = Vector3(1.6, 1.4, -3.0)
	_siren.omni_range = 6.0
	_siren.light_energy = 0.0
	add_child(_siren)

func _perde_kur() -> void:
	var renk: Color = _ozel.get("perde", Color(0.42, 0.08, 0.10))
	var m := _mat(renk, 1.0)
	var m2 := _mat(renk.darkened(0.25), 1.0)
	for sol in [true, false]:
		var piv := Node3D.new()
		piv.position = Vector3(0.5 if sol else 2.7, 2.42, -2.2)
		add_child(piv)
		for k in 4:
			var x0 := (0.1 + 0.13 * k) * (1.0 if sol else -1.0)
			_kutu(piv, Vector3(0.12, 1.75, 0.06), Vector3(x0, -0.9, 0.03 * (k % 2)), m if k % 2 == 0 else m2)
		_perdeler.append(piv)
	_sil(self, 0.02, 2.5, Vector3(1.6, 2.45, -2.2), _mat(Color(0.5, 0.4, 0.2), 0.3, 0.8), Vector3(0, 0, 90))

# ---------- masa ve üstü ----------
func _masa() -> void:
	var ahsap := _mat(_ozel.get("masa", Color(0.25, 0.12, 0.07)), 0.4)
	var koyu := _mat(Color(0.15, 0.07, 0.04), 0.5)
	var m := _grup(self, Vector3(0.5, 0, -1.4))
	if _mob("masa", m) == null:
		_kutu(m, Vector3(1.8, 0.07, 0.85), Vector3(0, 0.78, 0), ahsap)
		for sx in [-0.72, 0.72]:
			_kutu(m, Vector3(0.5, 0.74, 0.75), Vector3(sx, 0.37, 0), koyu)
			for dy in [0.2, 0.5]:
				_kutu(m, Vector3(0.36, 0.02, 0.02), Vector3(sx, dy, 0.38), _mat(Color(0.7, 0.55, 0.25), 0.3, 0.8))
		_kutu(m, Vector3(0.95, 0.5, 0.05), Vector3(0, 0.5, -0.33), koyu)
	var y := 0.815
	# yeşil abajurlu masa lambası
	_sil(m, 0.07, 0.03, Vector3(-0.6, y + 0.015, -0.1), _mat(Color(0.65, 0.5, 0.2), 0.3, 0.8))
	_sil(m, 0.012, 0.3, Vector3(-0.6, y + 0.18, -0.1), _mat(Color(0.65, 0.5, 0.2), 0.3, 0.8))
	var abajur := _kutu(m, Vector3(0.3, 0.1, 0.14), Vector3(-0.6, y + 0.34, -0.1), _mat(Color(0.12, 0.42, 0.25), 0.4, 0.0, 0.6))
	abajur.rotation_degrees.z = 8
	# telefon
	_kutu(m, Vector3(0.2, 0.08, 0.17), Vector3(0.55, y + 0.04, -0.1), _mat(Color(0.03, 0.03, 0.03), 0.3, 0.3))
	_kutu(m, Vector3(0.22, 0.03, 0.04), Vector3(0.55, y + 0.1, -0.1), _mat(Color(0.03, 0.03, 0.03), 0.3, 0.3))
	# defter ve kalem
	_kutu(m, Vector3(0.34, 0.025, 0.24), Vector3(0.1, y + 0.012, 0.12), _mat(Color(0.5, 0.42, 0.3), 0.9))
	_kutu(m, Vector3(0.32, 0.01, 0.22), Vector3(0.1, y + 0.03, 0.12), _mat(Color(0.85, 0.82, 0.7), 1.0))
	_kutu(m, Vector3(0.13, 0.012, 0.012), Vector3(0.18, y + 0.04, 0.14), _mat(Color(0.05, 0.05, 0.06), 0.3, 0.4))
	# kül tablası + duman
	var kul := _grup(m, Vector3(-0.2, y, 0.1))
	_sil(kul, 0.07, 0.025, Vector3(0, 0.012, 0), _mat(Color(0.5, 0.52, 0.55), 0.2, 0.5))
	_sil(kul, 0.05, 0.02, Vector3(0, 0.02, 0), _mat(Color(0.12, 0.12, 0.13), 0.9))
	var izmarit := 3 + clampi(int(_ozet["stres"] / 12), 0, 7)
	for i in izmarit:
		var a := _rng.randf() * TAU
		_kutu(kul, Vector3(0.035, 0.008, 0.008), Vector3(cos(a) * 0.035, 0.032, sin(a) * 0.035), _mat(Color(0.85, 0.82, 0.75), 1.0)).rotation.y = a
	var sigara := _kutu(kul, Vector3(0.09, 0.008, 0.008), Vector3(0.0, 0.052, 0.0), _mat(Color(0.9, 0.86, 0.78), 1.0))
	sigara.rotation_degrees.z = 14
	_kutu(kul, Vector3(0.01, 0.01, 0.01), Vector3(0.04, 0.062, 0.0), _mat(Color(1.0, 0.35, 0.1), 1.0, 0.0, 3.0))
	kul.add_child(_duman(Vector3(0.04, 0.07, 0.0), 1.0 + float(_ozet["stres"]) / 80.0))
	# viski
	_sil(m, 0.03, 0.09, Vector3(0.78, y + 0.045, 0.15), _mat(Color(0.9, 0.7, 0.35, 0.8), 0.1, 0.0, 0.2))
	_sil(m, 0.035, 0.22, Vector3(0.7, y + 0.11, 0.0), _mat(Color(0.35, 0.18, 0.08), 0.1, 0.0, 0.1))
	# ilaç şişesi (hastaysan)
	if _ozet["hasta"]:
		_sil(m, 0.022, 0.07, Vector3(0.35, y + 0.035, 0.28), _mat(Color(0.6, 0.4, 0.15, 0.9), 0.2))
		_kutu(m, Vector3(0.05, 0.03, 0.004), Vector3(0.35, y + 0.04, 0.3), _mat(Color(0.95, 0.95, 0.9), 1.0))
	# dosya yığını (aranma)
	var dosya := 0 if _ozet["arama"] < 25 else 1 if _ozet["arama"] < 50 else 2 if _ozet["arama"] < 75 else 4
	for i in dosya:
		_kutu(m, Vector3(0.26, 0.03, 0.34), Vector3(-0.3 + 0.012 * i, y + 0.015 + 0.032 * i, 0.15), _mat(Color(0.7, 0.6, 0.4), 1.0)).rotation_degrees.y = 6 * i - 8
	# para: masada deste, kademeye göre
	_para_masa(m, y)
	# özel silah vitrini: imza/özel silah varsa ışıklı kaide üzerinde
	if int(_ozet["ozel"]) > 0:
		_kutu(m, Vector3(0.34, 0.04, 0.16), Vector3(-0.2, y + 0.02, -0.28), _mat(Color(0.7, 0.55, 0.2), 0.25, 0.8, 0.3))
		var s := _silah_modeli("kisa", true)
		s.position = Vector3(-0.2, y + 0.06, -0.28)
		s.scale = Vector3.ONE * 1.1
		m.add_child(s)

func _para_masa(m: Node3D, y: float) -> void:
	var k := Oda.para_kademe(int(_ozet["para"]))
	var yesil := _mat(Color(0.28, 0.45, 0.25), 0.9)
	var bant := _mat(Color(0.85, 0.8, 0.6), 0.9)
	var adet := mini(k, 5)
	for i in adet:
		var kat := 1 + i / 2
		var yy := y + 0.02 * kat
		var p := Vector3(0.38 + 0.0, 0, 0.3 - 0.1 * (i % 2))
		_kutu(m, Vector3(0.2, 0.04 * kat, 0.1), Vector3(p.x + 0.0, y + 0.02 * kat, p.z), yesil).rotation_degrees.y = 4 * i
		_kutu(m, Vector3(0.025, 0.041 * kat, 0.102), Vector3(p.x, y + 0.02 * kat, p.z), bant)

# yığın kademesi yüksekse yere kasa/para balyaları
func _kasa() -> void:
	var k := Oda.para_kademe(int(_ozet["para"]))
	var gov := _mat(Color(0.14, 0.15, 0.16), 0.4, 0.7)
	var ks := _grup(self, Vector3(-2.55, 0, -1.95))
	if _model(ks, "Kasa_Celik", Vector3(0, 0, 0.0), 0.0, Vector3.ONE * 0.78) == null:
		_kutu(ks, Vector3(0.65, 0.85, 0.6), Vector3(0, 0.425, 0), gov)
	_sil(ks, 0.09, 0.04, Vector3(0.0, 0.5, 0.31), _mat(Color(0.7, 0.55, 0.25), 0.3, 0.8), Vector3(90, 0, 0))
	if k >= 6:   # kasanın üstünde ve önünde balyalar
		var yesil := _mat(Color(0.28, 0.45, 0.25), 0.9)
		for i in clampi(k - 5, 1, 4):
			_kutu(ks, Vector3(0.22, 0.12, 0.14), Vector3(-0.1 + 0.12 * (i % 2), 0.91 + 0.12 * (i / 2), 0.0), yesil).rotation_degrees.y = 12 * i
	if k >= 8:
		var yesil2 := _mat(Color(0.28, 0.45, 0.25), 0.9)
		for i in 4:
			_kutu(ks, Vector3(0.26, 0.14, 0.18), Vector3(0.55 + 0.04 * (i % 2), 0.07 + 0.14 * (i / 2), 0.5), yesil2).rotation_degrees.y = 9 * i

# ---------- oturma ----------
func _sandalye() -> void:
	var deri := _mat(_ozel.get("koltuk", Color(0.22, 0.10, 0.06)), 0.55)
	var s := _grup(self, Vector3(0.5, 0, -2.0), 8.0)
	if _mob("sandalye", s) != null:
		return
	_kutu(s, Vector3(0.62, 0.12, 0.6), Vector3(0, 0.48, 0), deri)
	_kutu(s, Vector3(0.62, 0.75, 0.12), Vector3(0, 0.95, -0.3), deri)
	_sil(s, 0.04, 0.45, Vector3(0, 0.22, 0), _mat(Color(0.1, 0.1, 0.1), 0.4, 0.6))
	_sil(s, 0.3, 0.03, Vector3(0, 0.02, 0), _mat(Color(0.1, 0.1, 0.1), 0.4, 0.6))

func _koltuk() -> void:
	var deri := _mat(_ozel.get("koltuk", Color(0.22, 0.10, 0.06)), 0.55)
	var k := _grup(self, Vector3(-1.45, 0, 0.45), -38.0)
	if _mob("koltuk", k) == null:
		_kutu(k, Vector3(0.9, 0.3, 0.85), Vector3(0, 0.25, 0), deri)
		_kutu(k, Vector3(0.9, 0.7, 0.2), Vector3(0, 0.7, -0.35), deri)
		for sx in [-0.5, 0.5]:
			_kutu(k, Vector3(0.14, 0.45, 0.85), Vector3(sx, 0.38, 0), deri)
		_kutu(k, Vector3(0.66, 0.1, 0.62), Vector3(0, 0.45, 0.05), deri.duplicate())
	# yan sehpa ve gazete
	if _model(self, "Sehpa_Telefon", Vector3(-2.35, 0, 0.5), 0.0, Vector3(1.1, 0.77, 1.1)) == null:
		_sil(self, 0.3, 0.55, Vector3(-2.35, 0.28, 0.5), _mat(Color(0.18, 0.1, 0.06), 0.4))
	_model(self, "Gramofon", Vector3(-2.7, 0, 1.9), 135.0, Vector3.ONE * 0.8)
	_model(self, "Saksi_Palmiye", Vector3(2.7, 0, 1.6), 0.0, Vector3.ONE * 0.9)
	_kutu(self, Vector3(0.28, 0.015, 0.2), Vector3(-2.35, 0.57, 0.5), _mat(Color(0.8, 0.77, 0.68), 1.0)).rotation_degrees.y = 20

# ---------- raflar ----------
func _kitaplik() -> void:
	var ahsap := _mat(Color(0.17, 0.10, 0.06), 0.5)
	var k := _grup(self, Vector3(-2.78, 0, -0.1), 90.0)
	if _model(k, "Dolap_Kitaplik", Vector3(0, 0, -0.2), 0.0, Vector3(1.05, 1.05, 1.0)) != null:
		for i in clampi(int(_ozet["nesil"]), 1, 4):
			var f := _kutu(k, Vector3(0.14, 0.18, 0.02), Vector3(-0.6 + i * 0.25, 2.4, 0.0), _mat(Color(0.55, 0.45, 0.2), 0.3, 0.7))
			f.rotation_degrees.x = -8
		return
	_kutu(k, Vector3(0.04, 2.3, 0.3), Vector3(-0.9, 1.15, 0), ahsap)
	_kutu(k, Vector3(0.04, 2.3, 0.3), Vector3(0.9, 1.15, 0), ahsap)
	_kutu(k, Vector3(1.84, 2.3, 0.03), Vector3(0, 1.15, -0.14), ahsap)
	for i in 6:
		_kutu(k, Vector3(1.84, 0.035, 0.3), Vector3(0, 0.05 + i * 0.44, 0), ahsap)
	var renkler := [Color(0.35, 0.12, 0.10), Color(0.12, 0.22, 0.30), Color(0.25, 0.30, 0.15), Color(0.4, 0.3, 0.15), Color(0.2, 0.15, 0.12), Color(0.45, 0.4, 0.3)]
	for r in 5:
		var x := -0.85
		while x < 0.82:
			var w := _rng.randf_range(0.04, 0.09)
			var h := _rng.randf_range(0.24, 0.38)
			if _rng.randf() < 0.1:
				x += 0.1
				continue
			_kutu(k, Vector3(w, h, 0.2), Vector3(x + w * 0.5, 0.07 + r * 0.44 + h * 0.5, 0), _mat(renkler[_rng.randi() % renkler.size()], 0.8))
			x += w + 0.004
	# aile fotoğrafları (nesil sayısı kadar)
	for i in clampi(int(_ozet["nesil"]), 1, 4):
		var f := _kutu(k, Vector3(0.14, 0.18, 0.02), Vector3(-0.6 + i * 0.25, 2.4, 0.0), _mat(Color(0.55, 0.45, 0.2), 0.3, 0.7))
		f.rotation_degrees.x = -8
		_kutu(k, Vector3(0.11, 0.15, 0.01), Vector3(-0.6 + i * 0.25, 2.4, 0.012), _mat(Color(0.7, 0.66, 0.55), 1.0))

# Düşman panosu: Kara Defter'e yazılanların fotoğrafları (en ağır altı kayıt).
func _dusman_panosu() -> void:
	var tahta := _mat(Color(0.24, 0.15, 0.08), 1.0)
	var r := _grup(self, Vector3(-1.75, 1.7, -2.36))
	_kutu(r, Vector3(1.7, 1.15, 0.04), Vector3.ZERO, tahta)
	var kont := _mat(Color(0.35, 0.22, 0.1), 0.4, 0.5)
	for p in [[Vector3(1.78, 0.05, 0.06), Vector3(0, 0.58, 0.01)], [Vector3(1.78, 0.05, 0.06), Vector3(0, -0.58, 0.01)],
			[Vector3(0.05, 1.2, 0.06), Vector3(-0.87, 0, 0.01)], [Vector3(0.05, 1.2, 0.06), Vector3(0.87, 0, 0.01)]]:
		_kutu(r, p[0], p[1], kont)
	var dusmanlar: Array = _ozet["dusman"]
	var baslik := "KARA DEFTER"
	if dusmanlar.size() > 6:
		baslik += "  +%d" % (dusmanlar.size() - 6)
	_yazi(r, baslik, 0.075, Vector3(0, 0.505, 0.03), Color(0.86, 0.74, 0.5))
	if dusmanlar.is_empty():
		var bos := _kutu(r, Vector3(0.62, 0.4, 0.008), Vector3(0, -0.04, 0.025), _mat(Color(0.72, 0.67, 0.55), 1.0))
		bos.rotation_degrees.z = -3
		_yazi(r, "defter boş", 0.07, Vector3(0, -0.04, 0.035), Color(0.2, 0.13, 0.08))
		return
	for i in mini(dusmanlar.size(), 6):
		var k := _dusman_karti(dusmanlar[i])
		k.position = Vector3(-0.54 + (i % 3) * 0.54, 0.21 - (i / 3) * 0.49, 0.03)
		k.rotation_degrees.z = _rng.randf_range(-3.5, 3.5)
		r.add_child(k)

func _dusman_karti(d: Dictionary) -> Node3D:
	var n := Node3D.new()
	var aile := Color.html(str(d["renk"]))
	var murekkep := Color(0.1, 0.06, 0.04)
	_kutu(n, Vector3(0.49, 0.47, 0.008), Vector3.ZERO, _mat(Color(0.68, 0.63, 0.51), 1.0))
	# fotoğraf: sepya zemin üstünde fötr şapkalı silüet
	_kutu(n, Vector3(0.27, 0.22, 0.004), Vector3(0, 0.1, 0.006), _mat(Color(0.5, 0.4, 0.27), 1.0))
	var golge := _mat(Color(0.09, 0.06, 0.045), 1.0)
	_sil(n, 0.043, 0.004, Vector3(0, 0.105, 0.01), golge, Vector3(90, 0, 0))
	_kutu(n, Vector3(0.17, 0.065, 0.004), Vector3(0, 0.026, 0.01), golge)
	_kutu(n, Vector3(0.13, 0.016, 0.004), Vector3(0, 0.138, 0.012), golge)
	_kutu(n, Vector3(0.08, 0.045, 0.004), Vector3(0, 0.163, 0.012), golge)
	_kutu(n, Vector3(0.49, 0.025, 0.004), Vector3(0, -0.222, 0.006), _mat(aile, 0.9))
	_yazi(n, str(d["ad"]).replace(" ", "
"), 0.058, Vector3(0, -0.075, 0.012), murekkep)
	_yazi(n, str(d["neden"]).to_upper(), 0.06, Vector3(0, -0.173, 0.016), Color(0.55, 0.05, 0.03))
	# ağırlık kadar kırmızı raptiye; en ağır kayıtlar kırmızı kalemle daire içine alınır
	var agirlik: int = int(d["agirlik"])
	for i in agirlik:
		_sil(n, 0.016, 0.02, Vector3((i - (agirlik - 1) * 0.5) * 0.05, 0.222, 0.016), _mat(Color(0.85, 0.1, 0.08), 0.3, 0.0, 0.7), Vector3(90, 0, 0))
	if agirlik >= 3:
		var halka := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.125
		tm.outer_radius = 0.14
		halka.mesh = tm
		halka.material_override = _mat(Color(0.75, 0.05, 0.04), 1.0, 0.0, 0.5)
		halka.position = Vector3(0, 0.1, 0.018)
		halka.rotation_degrees = Vector3(90, 0, 0)
		halka.scale = Vector3(1.15, 0.15, 0.9)
		n.add_child(halka)
	return n

func _yazi(ebv: Node3D, metin: String, boy: float, poz: Vector3, renk: Color) -> Label3D:
	var l := Label3D.new()
	l.text = metin
	l.font_size = 48
	l.pixel_size = boy / 48.0
	l.line_spacing = -8.0
	l.outline_size = 0
	l.modulate = renk
	l.position = poz
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# uzun adlar kart dışına taşmasın
	var enu := 0
	for satir in metin.split("
"):
		enu = maxi(enu, satir.length())
	var tahmin := enu * boy * 0.6
	if tahmin > 0.46 and boy < 0.07:
		l.pixel_size *= 0.46 / tahmin
	ebv.add_child(l)
	return l

# Silah dolabı: panonun altında alçak büfe, üstünde geriye yatık kadife sehpada silahlar.
func _silah_dolabi() -> void:
	var ahsap := _mat(Color(0.2, 0.11, 0.065), 0.45)
	var pirinc := _mat(Color(0.7, 0.55, 0.25), 0.3, 0.8)
	var g := _grup(self, Vector3(-1.45, 0, -2.13))
	if _model(g, "Dolap_Sifonyer", Vector3(0, 0, -0.2), 0.0, Vector3(1.17, 0.73, 0.8)) == null:
		_kutu(g, Vector3(1.5, 0.68, 0.46), Vector3(0, 0.34, 0), ahsap)
		_kutu(g, Vector3(1.58, 0.04, 0.52), Vector3(0, 0.7, 0.01), ahsap)
		for sx in [-0.37, 0.37]:
			_kutu(g, Vector3(0.68, 0.54, 0.015), Vector3(sx, 0.34, 0.235), _mat(Color(0.15, 0.08, 0.045), 0.5))
			_sil(g, 0.018, 0.03, Vector3(sx - signf(sx) * 0.27, 0.36, 0.255), pirinc, Vector3(90, 0, 0))
	var silahlar: Array = _ozet["silah"]
	if silahlar.is_empty():
		return
	var sehpa := _grup(g, Vector3(0, 0.9, -0.05))
	sehpa.rotation_degrees.x = -32
	_kutu(sehpa, Vector3(1.48, 0.43, 0.025), Vector3.ZERO, _mat(Color(0.26, 0.055, 0.065), 1.0))
	for i in silahlar.size():
		var kat: String = silahlar[i]
		var s := _silah_modeli(kat, false)
		s.position = Vector3(-0.36 + (i % 2) * 0.72, 0.15 - (i / 2) * 0.1, 0.035)
		s.scale = Vector3.ONE * 0.76
		sehpa.add_child(s)

# Silah modeli (X ekseni boyunca). Kategori: kisa | uzun | yakin. ozel: altın süslü.
func _silah_modeli(kat: String, ozel: bool) -> Node3D:
	var n := Node3D.new()
	var celik := _mat(Color(0.12, 0.13, 0.14), 0.3, 0.8)
	var sap := _mat(Color(0.3, 0.16, 0.08), 0.5)
	var altin := _mat(Color(0.85, 0.65, 0.25), 0.2, 0.9, 0.2)
	match kat:
		"uzun":
			_kutu(n, Vector3(0.62, 0.03, 0.03), Vector3(0.1, 0.0, 0), celik)
			_kutu(n, Vector3(0.3, 0.045, 0.04), Vector3(-0.28, -0.01, 0), sap)
			_kutu(n, Vector3(0.18, 0.04, 0.05), Vector3(0.0, -0.01, 0), sap)
			_kutu(n, Vector3(0.02, 0.1, 0.03), Vector3(-0.06, -0.06, 0), celik)
		"kisa":
			_kutu(n, Vector3(0.2, 0.04, 0.03), Vector3(0.04, 0.02, 0), celik)
			var grip := _kutu(n, Vector3(0.05, 0.11, 0.035), Vector3(-0.06, -0.04, 0), sap)
			grip.rotation_degrees.z = 14
		_:
			_kutu(n, Vector3(0.42, 0.025, 0.025), Vector3(0.0, 0.0, 0), sap)
			_kutu(n, Vector3(0.18, 0.025, 0.012), Vector3(0.28, 0.0, 0), celik)
	if ozel:
		_kutu(n, Vector3(0.08, 0.05, 0.036), Vector3(0.0, 0.01, 0), altin)
	return n

func _harita() -> void:
	var h := _grup(self, Vector3(-0.1, 1.85, -2.37))
	if _model(h, "Harita_Sehir", Vector3.ZERO, 0.0, Vector3.ONE * 0.65) == null:
		_kutu(h, Vector3(1.0, 0.68, 0.03), Vector3.ZERO, _mat(Color(0.12, 0.08, 0.05), 0.5))
		_kutu(h, Vector3(0.92, 0.6, 0.02), Vector3(0, 0, 0.012), _mat(Color(0.5, 0.43, 0.3), 1.0))
		for i in 8:   # sokak çizgileri
			_kutu(h, Vector3(0.9, 0.006, 0.004), Vector3(0, -0.26 + i * 0.075, 0.025), _mat(Color(0.35, 0.28, 0.2), 1.0))
		for i in 6:
			_kutu(h, Vector3(0.006, 0.58, 0.004), Vector3(-0.38 + i * 0.15, 0, 0.026), _mat(Color(0.35, 0.28, 0.2), 1.0))
	var iglen := clampi(int(_ozet["mahalle"]), 0, 12)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in iglen:
		var ig := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.02
		sm.height = 0.04
		ig.mesh = sm
		ig.material_override = _mat(Color(0.85, 0.12, 0.1), 0.3, 0.0, 0.8)
		ig.position = Vector3(r.randf_range(-0.4, 0.4), r.randf_range(-0.25, 0.25), 0.04)
		h.add_child(ig)

func _saat() -> void:
	var s := _grup(self, Vector3(1.6, 2.72, -2.38))
	_sil(s, 0.19, 0.04, Vector3.ZERO, _mat(Color(0.55, 0.42, 0.2), 0.3, 0.8), Vector3(90, 0, 0))
	_sil(s, 0.17, 0.045, Vector3(0, 0, 0.001), _mat(Color(0.88, 0.85, 0.75), 0.9), Vector3(90, 0, 0))
	for i in 12:
		var a := TAU * i / 12.0
		_kutu(s, Vector3(0.012, 0.03, 0.01), Vector3(sin(a) * 0.145, cos(a) * 0.145, 0.03), _mat(Color(0.05, 0.05, 0.05), 1.0)).rotation.z = -a
	_dk = Node3D.new()
	_dk.position = Vector3(0, 0, 0.04)
	s.add_child(_dk)
	_kutu(_dk, Vector3(0.012, 0.15, 0.008), Vector3(0, 0.07, 0), _mat(Color(0.05, 0.05, 0.05), 0.5))
	_sa = Node3D.new()
	_sa.position = Vector3(0, 0, 0.045)
	s.add_child(_sa)
	_kutu(_sa, Vector3(0.018, 0.1, 0.008), Vector3(0, 0.05, 0), _mat(Color(0.05, 0.05, 0.05), 0.5))
	_saat_ayarla()

func _saat_ayarla() -> void:
	var sa: float = float(_ozet["saat"])
	_sa.rotation.z = -TAU * fmod(sa, 12.0) / 12.0
	_dk.rotation.z = -TAU * fmod(sa, 1.0)

# Şapkalık: adam sayısı kadar şapka asılı.
func _sapkalik() -> void:
	var s := _grup(self, Vector3(2.7, 0, -2.0))
	var metal := _mat(Color(0.1, 0.1, 0.1), 0.4, 0.6)
	_sil(s, 0.025, 1.9, Vector3(0, 0.95, 0), metal)
	_sil(s, 0.2, 0.04, Vector3(0, 0.02, 0), metal)
	var adet := clampi(int(_ozet["adam"]), 0, 8)
	var fes := _mat(Color(0.09, 0.09, 0.1), 0.8)
	var bant := _mat(Color(0.25, 0.05, 0.05), 0.8)
	for i in adet:
		var a := TAU * i / 4.0 + 0.4 * (i / 4)
		var y := 1.85 - 0.16 * (i / 4)
		var kol := _grup(s, Vector3(cos(a) * 0.12, y, sin(a) * 0.12), -rad_to_deg(a))
		_sil(kol, 0.075, 0.1, Vector3(0.11, 0.0, 0), fes)
		_sil(kol, 0.13, 0.012, Vector3(0.11, -0.05, 0), fes)
		_sil(kol, 0.077, 0.025, Vector3(0.11, -0.02, 0), bant)
	if adet == 0:   # boş askı: palto
		var palto := _kutu(s, Vector3(0.32, 0.8, 0.1), Vector3(0.0, 1.35, 0.12), _mat(Color(0.12, 0.12, 0.14), 1.0))
		palto.rotation_degrees.y = 12

# ---------- duman ve ışıklar ----------
func _duman(poz: Vector3, yogun: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = poz
	p.amount = int(24 * yogun)
	p.lifetime = 4.5
	p.preprocess = 4.5
	p.direction = Vector3(0.15, 1, 0)
	p.spread = 9.0
	p.gravity = Vector3(0.03, 0.02, 0.0)
	p.initial_velocity_min = 0.07
	p.initial_velocity_max = 0.14
	p.damping_min = 0.05
	p.damping_max = 0.1
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.5
	var eg := Curve.new()
	eg.add_point(Vector2(0, 0.5))
	eg.add_point(Vector2(1, 4.0))
	p.scale_amount_curve = eg
	var g := Gradient.new()
	g.set_color(0, Color(0.85, 0.85, 0.9, 0.0))
	g.set_color(1, Color(0.85, 0.85, 0.9, 0.0))
	g.add_point(0.15, Color(0.85, 0.85, 0.9, 0.3))
	p.color_ramp = g
	var sm := SphereMesh.new()
	sm.radius = 0.025
	sm.height = 0.05
	sm.radial_segments = 8
	sm.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.material = m
	p.mesh = sm
	return p

func _isik() -> void:
	_lamba = OmniLight3D.new()
	_lamba.position = Vector3(-0.1, 1.25, -1.5)
	_lamba.light_color = Color(1.0, 0.78, 0.45)
	_lamba.light_energy = 2.2
	_lamba.omni_range = 5.0
	_lamba.shadow_enabled = true
	add_child(_lamba)
	var ay := DirectionalLight3D.new()
	ay.rotation_degrees = Vector3(-28, 188, 0)
	ay.light_color = Color(0.45, 0.55, 0.9)
	ay.light_energy = 0.45
	ay.shadow_enabled = true
	add_child(ay)
	var raf := OmniLight3D.new()
	raf.position = Vector3(-1.7, 1.55, -1.35)
	raf.light_color = Color(1.0, 0.82, 0.55)
	raf.light_energy = 1.1
	raf.omni_range = 2.2
	add_child(raf)
	var dolgu := OmniLight3D.new()   # ön dolgu: odanın yüzü karanlıkta kalmasın
	dolgu.position = Vector3(1.0, 2.2, 2.0)
	dolgu.light_color = Color(1.0, 0.85, 0.65)
	dolgu.light_energy = 0.9
	dolgu.omni_range = 9.0
	add_child(dolgu)

func _process(d: float) -> void:
	_t += d
	_lamba.light_energy = 2.2 + 0.07 * sin(_t * 11.0) + 0.05 * sin(_t * 23.0 + 1.0)
	for i in _perdeler.size():
		(_perdeler[i] as Node3D).rotation.z = 0.015 * sin(_t * 0.8 + i * 1.7) + 0.01 * sin(_t * 1.9 + i)
		(_perdeler[i] as Node3D).rotation.x = 0.01 * sin(_t * 0.6 + i)
	var ar: int = int(_ozet["arama"])
	if ar >= 50:
		var f := fmod(_t * (1.2 if ar < 75 else 2.0), 1.0)
		_siren.light_color = Color(1.0, 0.1, 0.1) if f < 0.5 else Color(0.1, 0.25, 1.0)
		_siren.light_energy = (1.6 if ar < 75 else 2.8) * (1.0 - fmod(f, 0.5) * 1.4)
	_kamera_yerlestir(_t)
