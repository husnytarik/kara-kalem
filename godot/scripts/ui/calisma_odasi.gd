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

# Seçili duvar kağıdı: yalnızca renk dokusu değişir; pürüz ve kabartma duvarınki kalır.
func _duvar_kagidi(taban: StandardMaterial3D, yol: String) -> StandardMaterial3D:
	var m: StandardMaterial3D = taban.duplicate()
	var img := (load(yol) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	if not img.has_mipmaps():   # elle atılan görsel mipmap'siz içe aktarılır, uzakta kumlanır
		img.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color.WHITE
	return m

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
	_masa()
	_oturma()
	_sol_duvar()
	_harita()
	_saat()
	_kasa()
	_isik()
	_kamera = Camera3D.new()
	_kamera.fov = 36.0
	add_child(_kamera)
	_kamera_yerlestir(0.0)

func _cevre() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.025, 0.05)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.30, 0.26, 0.28)
	e.ambient_light_energy = 1.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.5
	e.glow_bloom = 0.1
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)

func _kamera_yerlestir(t: float) -> void:
	_kamera.position = Vector3(0.25 + sin(t * 0.25) * 0.05, 2.9 + sin(t * 0.17) * 0.02, 7.3)
	_kamera.look_at(Vector3(0.0, 1.05, -0.4))

# ---------- oda kabuğu ----------
func _kabuk() -> void:
	var duvar := _mat(_ozel.get("duvar", Color(0.30, 0.22, 0.17)), 0.95)
	var lambri := _mat(Color(0.16, 0.10, 0.07), 0.6)
	var zemin := _mat(Color(0.22, 0.13, 0.08), 0.45)
	var doku := _oda_malzemeleri()
	if doku.has("v2_plaster") and not _ozel.has("duvar"):
		duvar = doku["v2_plaster"]
	var kagit := String(OdaMobilya.secili(_ozet.get("mob", {}), "duvar")["dosya"])
	if kagit != "":
		duvar = _duvar_kagidi(duvar, kagit)
		duvar.albedo_color = Color(0.62, 0.56, 0.52)   # desen eşyayı bastırmasın
	lambri = doku.get("v2_walnut", lambri)
	zemin = doku.get("v2_floor1", zemin)
	var koyu := _mat(Color(0.14, 0.08, 0.05), 0.5)
	_kutu(self, Vector3(7.2, 0.1, 7.0), Vector3(0, -0.05, 1.0), zemin)
	_kutu(self, Vector3(7.2, 3.2, 0.1), Vector3(0, 1.6, -2.45), duvar)
	for sx in [-3.55, 3.55]:
		_kutu(self, Vector3(0.1, 3.2, 6.9), Vector3(sx, 1.6, 1.0), duvar)
	# lambri, pano çıtaları ve kartonpiyer
	_kutu(self, Vector3(7.0, 1.0, 0.04), Vector3(0, 0.5, -2.39), lambri)
	_kutu(self, Vector3(7.0, 0.07, 0.07), Vector3(0, 1.02, -2.37), koyu)
	_kutu(self, Vector3(7.0, 0.14, 0.06), Vector3(0, 0.07, -2.37), koyu)
	_kutu(self, Vector3(7.0, 0.14, 0.12), Vector3(0, 3.16, -2.35), koyu)
	for i in 8:
		_kutu(self, Vector3(0.07, 0.8, 0.03), Vector3(-3.15 + i * 0.9, 0.55, -2.36), koyu)
	for sx in [-1.0, 1.0]:
		_kutu(self, Vector3(0.04, 1.0, 6.8), Vector3(sx * 3.49, 0.5, 1.0), lambri)
		_kutu(self, Vector3(0.07, 0.07, 6.8), Vector3(sx * 3.47, 1.02, 1.0), koyu)
		_kutu(self, Vector3(0.06, 0.14, 6.8), Vector3(sx * 3.47, 0.07, 1.0), koyu)
		_kutu(self, Vector3(0.12, 0.14, 6.8), Vector3(sx * 3.45, 3.16, 1.0), koyu)
		for i in 7:
			_kutu(self, Vector3(0.03, 0.8, 0.07), Vector3(sx * 3.46, 0.55, -2.0 + i * 0.9), koyu)
	# halı
	if _ozel.has("hali") or _mob("hali", self, Vector3(0.66, 0.0, 0.18)) == null:
		_kutu(self, Vector3(3.4, 0.02, 2.5), Vector3(0.66, 0.01, 0.18), _mat(_ozel.get("hali", Color(0.38, 0.09, 0.10)), 1.0))

# ---------- pencere ----------
# Pencere modelinin camında yağmurlu şehir çizili; perdeler hafifçe salınır.
func _pencere() -> void:
	_model(self, "Pencere_Concept", Vector3(0.95, 1.77, -2.39))
	_model(self, "Kornis_Concept", Vector3(0.95, 0.04, -2.26))
	for sol in [true, false]:
		var piv := Node3D.new()
		piv.position = Vector3(-0.65 if sol else 2.55, 2.52, -2.27)
		add_child(piv)
		_model(piv, "Perde_Sol_Concept" if sol else "Perde_Sag_Concept", Vector3(0, -2.52, 0))
		_perdeler.append(piv)
	# karakol aracı ışıkları: aranma yüksekse pencereden kırmızı-mavi yanıp söner
	_siren = OmniLight3D.new()
	_siren.position = Vector3(0.95, 1.9, -1.9)
	_siren.omni_range = 4.0
	_siren.light_energy = 0.0
	add_child(_siren)

# ---------- masa ve üstü ----------
func _masa() -> void:
	var m := _grup(self, Vector3(0.75, 0, -0.06))
	if _mob("masa", m) == null:
		_kutu(m, Vector3(2.1, 0.78, 0.95), Vector3(0, 0.39, 0), _mat(Color(0.25, 0.12, 0.07), 0.4))
	var y := 0.785
	_model(m, "Lamba_Banker_Concept", Vector3(-0.8, y, 0.0), 12.0)
	_model(m, "Telefon_Concept", Vector3(-0.56, y, -0.22), 15.0)
	_model(m, "Defter_Concept", Vector3(0.0, y, -0.08))
	_model(m, "Kalemlik_Concept", Vector3(-0.2, y, -0.34))
	_model(m, "Kadeh_Concept", Vector3(0.52, y, -0.14))
	_model(m, "Surahi_Concept", Vector3(0.74, y, -0.1))
	# kül tablası: stres arttıkça izmarit birikir, duman yoğunlaşır
	var kul := _grup(m, Vector3(0.55, y, 0.18))
	_model(kul, "Kultablasi_Concept", Vector3.ZERO)
	for i in clampi(int(_ozet["stres"] / 12), 0, 7):
		var a := _rng.randf() * TAU
		_kutu(kul, Vector3(0.035, 0.008, 0.008), Vector3(cos(a) * 0.045, 0.028, sin(a) * 0.045), _mat(Color(0.85, 0.82, 0.75), 1.0)).rotation.y = a
	if int(_ozet["stres"]) >= 50:
		kul.add_child(_duman(Vector3(0.04, 0.07, 0.0), float(_ozet["stres"]) / 80.0))
	# ilaç şişesi (hastaysan)
	if _ozet["hasta"]:
		_sil(m, 0.022, 0.07, Vector3(0.32, y + 0.035, 0.3), _mat(Color(0.6, 0.4, 0.15, 0.9), 0.2))
		_kutu(m, Vector3(0.05, 0.03, 0.004), Vector3(0.32, y + 0.04, 0.323), _mat(Color(0.95, 0.95, 0.9), 1.0))
	# dosya yığını (aranma)
	var dosya := 0 if _ozet["arama"] < 25 else 1 if _ozet["arama"] < 50 else 2 if _ozet["arama"] < 75 else 4
	for i in dosya:
		_kutu(m, Vector3(0.26, 0.03, 0.34), Vector3(-0.35 + 0.012 * i, y + 0.015 + 0.032 * i, 0.22), _mat(Color(0.7, 0.6, 0.4), 1.0)).rotation_degrees.y = 6 * i - 8
	# para: masada deste, kademeye göre
	_para_masa(m, y)
	# özel silah: imza/özel silah varsa ışıklı kaide üzerinde
	if int(_ozet["ozel"]) > 0:
		_kutu(m, Vector3(0.34, 0.04, 0.16), Vector3(0.3, y + 0.02, -0.38), _mat(Color(0.7, 0.55, 0.2), 0.25, 0.8, 0.3))
		var s := _silah_modeli("kisa", true)
		s.position = Vector3(0.3, y + 0.06, -0.38)
		s.scale = Vector3.ONE * 1.1
		m.add_child(s)

# Dolar modelleri: TekDolar, DolarDestesi, DolarYigini. Gerçek banknot ölçüsü odada
# seçilmediği için PARA_OLCEK kadar büyütülür.
const PARA_OLCEK := 1.6
func _para(ebv: Node3D, ad: String, poz: Vector3, rot_y: float = 0.0) -> void:
	var n: Node3D = (load("res://assets/environment/furniture/para/%s.gltf" % ad) as PackedScene).instantiate()
	n.position = poz
	n.rotation_degrees.y = rot_y
	n.scale = Vector3.ONE * PARA_OLCEK
	ebv.add_child(n)

func _para_masa(m: Node3D, y: float) -> void:
	var k := Oda.para_kademe(int(_ozet["para"]))
	if k >= 1:   # gevşek banknotlar
		_para(m, "TekDolar", Vector3(0.78, y, 0.24), 12.0)
		_para(m, "TekDolar", Vector3(0.86, y + 0.008, 0.2), -23.0)
	for i in mini(k - 1, 5):   # kademe arttıkça yan yana ve üst üste desteler
		_para(m, "DolarDestesi", Vector3(0.93 - 0.01 * (i % 2), y + 0.019 * (i / 2), -0.24 + 0.2 * (i % 2)), -6.0 + 5.0 * i)

# yığın kademesi yüksekse yere kasa/para balyaları
func _kasa() -> void:
	var k := Oda.para_kademe(int(_ozet["para"]))
	var ks := _grup(self, Vector3(-2.65, 0, -1.7), 35.0)
	if _model(ks, "Kasa_Concept", Vector3.ZERO) == null:
		_kutu(ks, Vector3(0.74, 1.02, 0.7), Vector3(0, 0.51, 0), _mat(Color(0.14, 0.15, 0.16), 0.4, 0.7))
	if k >= 6:   # kasanın üstünde desteler
		for i in (k - 5) * 3:
			_para(ks, "DolarDestesi", Vector3(-0.2 + 0.2 * (i % 3), 1.03 + 0.019 * (i / 3), 0.0), 90.0 + 7.0 * (i % 4) - 10.0)
	if k >= 8:   # kasanın önünde yerde yığın
		_para(ks, "DolarYigini", Vector3(0.6, 0.0, 0.45), 15.0)
	if k >= 9:
		_para(ks, "DolarYigini", Vector3(0.2, 0.0, 0.8), -70.0)

# ---------- oturma ve köşeler ----------
func _oturma() -> void:
	var deri := _mat(_ozel.get("koltuk", Color(0.22, 0.10, 0.06)), 0.55)
	var s := _grup(self, Vector3(0.75, 0, -1.05))
	if _mob("sandalye", s) == null:
		_kutu(s, Vector3(0.62, 0.9, 0.6), Vector3(0, 0.45, 0), deri)
	var k := _grup(self, Vector3(-1.5, 0, 1.4), 128.0)
	if _mob("koltuk", k) == null:
		_kutu(k, Vector3(0.9, 0.8, 0.85), Vector3(0, 0.4, 0), deri)
	_model(self, "Sehpa_Concept", Vector3(-0.5, 0, 1.85), 12.0)
	_model(self, "Saksi_Palmiye_Concept", Vector3(2.85, 0, 1.55))
	_model(self, "Portmanto_Concept", Vector3(2.95, 0, -1.8), -30.0)
	var g := _grup(self, Vector3(-2.95, 0, 2.3), 55.0)
	_model(g, "Dolap_Gramofon_Concept", Vector3.ZERO)
	_model(g, "Gramofon_Concept", Vector3(0, 0.70, 0))

# ---------- sol duvar ----------
# Sol duvar: kara defter panosu, altında silah dolabı, yanında kitaplık.
func _sol_duvar() -> void:
	_model(self, "Dolap_Silah_Concept", Vector3(-3.15, 0, -0.5), 90.0, Vector3.ONE * 0.92)
	_model(self, "Dolap_Kitaplik_Concept", Vector3(-3.17, 0, 1.15), 90.0)
	for i in clampi(int(_ozet["nesil"]) - 1, 0, 3):   # her yeni nesil için bir çerçeve
		var f := _kutu(self, Vector3(0.02, 0.18, 0.14), Vector3(-3.1, 2.45, 0.85 + i * 0.25), _mat(Color(0.55, 0.45, 0.2), 0.3, 0.7))
		f.rotation_degrees.z = 8
	_dusman_panosu()

# Düşman panosu: Kara Defter'e yazılanların fotoğrafları (en ağır altı kayıt).
func _dusman_panosu() -> void:
	var dusmanlar: Array = _ozet["dusman"]
	if dusmanlar.is_empty():   # defter boşken eski fotoğraflı mantar pano
		_model(self, "Pano_Concept", Vector3(-3.48, 1.95, -1.0), 90.0, Vector3.ONE * 0.92)
		return
	var tahta := _mat(Color(0.24, 0.15, 0.08), 1.0)
	var r := _grup(self, Vector3(-3.46, 1.95, -1.0), 90.0)
	r.scale = Vector3.ONE * 0.92
	_kutu(r, Vector3(1.7, 1.15, 0.04), Vector3.ZERO, tahta)
	var kont := _mat(Color(0.35, 0.22, 0.1), 0.4, 0.5)
	for p in [[Vector3(1.78, 0.05, 0.06), Vector3(0, 0.58, 0.01)], [Vector3(1.78, 0.05, 0.06), Vector3(0, -0.58, 0.01)],
			[Vector3(0.05, 1.2, 0.06), Vector3(-0.87, 0, 0.01)], [Vector3(0.05, 1.2, 0.06), Vector3(0.87, 0, 0.01)]]:
		_kutu(r, p[0], p[1], kont)
	var baslik := "KARA DEFTER"
	if dusmanlar.size() > 6:
		baslik += "  +%d" % (dusmanlar.size() - 6)
	_yazi(r, baslik, 0.075, Vector3(0, 0.505, 0.03), Color(0.86, 0.74, 0.5))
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
	var h := _grup(self, Vector3(-1.9, 1.85, -2.37))
	if _model(h, "Harita_Concept", Vector3.ZERO) == null:
		_kutu(h, Vector3(1.55, 1.12, 0.04), Vector3.ZERO, _mat(Color(0.5, 0.43, 0.3), 1.0))
	# oyuncunun elindeki mahalleler: pirinç başlı büyük iğneler
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in clampi(int(_ozet["mahalle"]), 0, 12):
		var ig := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.03
		sm.height = 0.06
		ig.mesh = sm
		ig.material_override = _mat(Color(1.0, 0.75, 0.2), 0.3, 0.6, 0.7)
		ig.position = Vector3(r.randf_range(-0.55, 0.35), r.randf_range(-0.38, 0.32), 0.05)
		h.add_child(ig)

func _saat() -> void:
	var s := _grup(self, Vector3(0.95, 2.84, -2.37))
	_model(s, "Saat_Duvar_Concept", Vector3.ZERO)
	# modeldeki çizili akreple yelkovanın üstüne oyun saatini gösteren kadran
	_sil(s, 0.15, 0.005, Vector3(0, 0, 0.055), _mat(Color(0.86, 0.80, 0.62), 0.9), Vector3(90, 0, 0))
	var siyah := _mat(Color(0.05, 0.05, 0.05), 0.5)
	for i in 12:
		var a := TAU * i / 12.0
		_kutu(s, Vector3(0.01, 0.025, 0.004), Vector3(sin(a) * 0.125, cos(a) * 0.125, 0.06), siyah).rotation.z = -a
	_dk = _grup(s, Vector3(0, 0, 0.064))
	_kutu(_dk, Vector3(0.012, 0.13, 0.004), Vector3(0, 0.06, 0), siyah)
	_sa = _grup(s, Vector3(0, 0, 0.068))
	_kutu(_sa, Vector3(0.018, 0.085, 0.004), Vector3(0, 0.04, 0), siyah)
	_saat_ayarla()

func _saat_ayarla() -> void:
	var sa: float = float(_ozet["saat"])
	_sa.rotation.z = -TAU * fmod(sa, 12.0) / 12.0
	_dk.rotation.z = -TAU * fmod(sa, 1.0)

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
	_lamba.position = Vector3(0.0, 1.2, 0.05)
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
	raf.position = Vector3(-2.2, 2.3, 0.2)
	raf.light_color = Color(1.0, 0.82, 0.55)
	raf.light_energy = 1.5
	raf.omni_range = 3.0
	add_child(raf)
	var dolgu := OmniLight3D.new()   # ön dolgu: odanın yüzü karanlıkta kalmasın
	dolgu.position = Vector3(0.8, 2.8, 2.4)
	dolgu.light_color = Color(1.0, 0.85, 0.65)
	dolgu.light_energy = 1.5
	dolgu.omni_range = 10.0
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
