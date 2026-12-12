extends Node3D
# Sokaktaki insan: oyuncunun low-poly karakteri, mahalleye göre giydirilmiş.
# Yapı: kök -> tutucu (child 0, şemsiye buraya takılır) -> model.
# Yürüme/durma animasyonunu kendi yer değiştirmesinden seçer; görünmeyen ya da uzaktaki kişinin animasyonu durur.
# Model +Z'ye bakar (yayalar ve gruplar da +Z'yi ileri sayar).

const Kiyafet := preload("res://scripts/core/kiyafet.gd")
# isimli sakinlerden kadın olanlar (unvan ya da ad)
const KADIN_ADLARI := ["Mrs.", "Miss", "Lady", "Mama", "Nonna", "Auntie", "Sister", "Madame", "Rosa", "Annie", "Sarah", "Dora", "Edie", "Lily", "Stella", "Olga", "Gertie", "Mary", "Colette", "Agnes", "Marta", "Zdenka", "Rose", "Ida", "Nell", "Grace", "Ruth", "Pearl", "Edna", "Lena", "Vera", "Nora", "Bridget", "Kathleen", "Eileen", "Lucia", "Carmela", "Gina", "Mei", "Lan", "Xiu", "Ying", "Anna", "Marie", "Zofia", "Hana"]
const YURU_HIZ := 1.3          # yürüme klibinin doğal yer hızı (m/s)
const ANIM_MESAFE := 140.0     # kameradan bundan uzaktakiler donar
const PARCALAR := ["Sapka_Fotr", "Sapka_Kasket", "Ceket", "Yelek", "Gomlek", "Pantolon", "Ayakkabi"]
const ORTER := {"Gomlek": ["Vucut_Govde", "Vucut_Kollar"], "Pantolon": ["Vucut_Kalca", "Vucut_Bacaklar"], "Ayakkabi": ["Vucut_Ayaklar"]}
const TENLER := ["c4957c", "d3a88c", "e0bca2", "b9866a", "c99d7e", "9c6c50", "6e4a36"]
const SACLAR := ["3c291d", "17130f", "5a3c22", "8a6238", "2a2422", "9a9690", "6e2f18"]

static var _lib := {}                # cins -> Idle/Walk kütüphanesi (aynı cinstekiler ortak kullanır)
static var _mat := {}               # "malzeme/renk" -> boyanmış kopya

var yone_don := false              # true: yürüdüğü yöne kendisi döner (yayalarda yönü yayalar.gd verir)
var cins := "e"                     # "e" | "k"
var _model: Node3D
var _mi := {}                       # mesh adı -> MeshInstance3D
var _ap: AnimationPlayer
var _klip := ""
var _onceki := Vector3.INF
var _hiz := 0.0

static func olustur(c: String = "e") -> Node3D:
	var n: Node3D = load("res://scripts/characters/sakin.gd").new()
	n.cins = c
	n._kur()
	return n

static func kadin_mi(ad: String) -> bool:
	return KADIN_ADLARI.has(ad.get_slice(" ", 0))

# Aynı kişi gövde değiştirir (yaya yeniden kullanılırken).
func cins_degistir(c: String) -> void:
	if c == cins:
		return
	cins = c
	var tut: Node3D = _model.get_parent()   # tutucu kalır (şemsiye ona takılı)
	tut.remove_child(_model)
	_model.queue_free()
	_mi.clear()
	_klip = ""
	_model_kur(tut)

func _kur() -> void:
	var tut := Node3D.new()
	add_child(tut)
	_model_kur(tut)

func _model_kur(tut: Node3D) -> void:
	_model = (load(Kiyafet.MODEL[cins]) as PackedScene).instantiate()
	tut.add_child(_model)
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		_mi[String(m.name)] = m
	var kafa: MeshInstance3D = _mi["Vucut_Kafa"]
	_model.scale = Vector3.ONE * (float(Kiyafet.BOY[cins]) / kafa.get_aabb().end.y)
	_ap = _model.find_children("*", "AnimationPlayer", true, false)[0]
	if not _lib.has(cins):
		_lib[cins] = _kutuphane(_ap.get_animation_library(""))
	_ap.remove_animation_library("")
	_ap.add_animation_library("", _lib[cins])

# Kopya kütüphane: döngü açık, gövdeyi ileri kaydıran kök hareketi sabit.
static func _kutuphane(eski: AnimationLibrary) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	for ad in eski.get_animation_list():
		var a: Animation = eski.get_animation(ad).duplicate()
		a.loop_mode = Animation.LOOP_LINEAR
		for i in a.get_track_count():
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D and String(a.track_get_path(i)).ends_with("DEF-spine"):
				var k0: Vector3 = a.track_get_key_value(i, 0)
				for j in a.track_get_key_count(i):
					var v: Vector3 = a.track_get_key_value(i, j)
					a.track_set_key_value(i, j, Vector3(v.x, k0.y, v.z))
		lib.add_animation(ad, a)
	return lib

# g: {sapka: "fotr"|"kasket"|"", sapka_renk, ceket, yelek, gomlek, pantolon, ayakkabi, ten, sac, boy}
# Renkler hex; ceket/yelek boşsa o parça giyilmez.
func giydir(g: Dictionary) -> void:
	if cins == "k":
		Kiyafet.kadin_uygula(_model, g)
	else:
		_erkek_giydir(g)
	_ten_sac(g)

func _erkek_giydir(g: Dictionary) -> void:
	var renk := {
		"Sapka_Fotr": g.get("sapka_renk", "") if g.get("sapka", "") == "fotr" else "",
		"Sapka_Kasket": g.get("sapka_renk", "") if g.get("sapka", "") == "kasket" else "",
		"Ceket": g.get("ceket", ""), "Yelek": g.get("yelek", ""), "Gomlek": g.get("gomlek", "cec8b8"),
		"Pantolon": g.get("pantolon", "3c332c"), "Ayakkabi": g.get("ayakkabi", "211610"),
	}
	for ad in PARCALAR:
		var m: MeshInstance3D = _mi.get(ad)
		if m == null:
			continue
		m.visible = renk[ad] != ""
		if m.visible:
			_boya(m, 0, renk[ad])
	for ust in ORTER:
		for alt in ORTER[ust]:
			if _mi.has(alt):
				_mi[alt].visible = not (_mi.has(ust) and _mi[ust].visible)

func _ten_sac(g: Dictionary) -> void:
	var ten: String = g.get("ten", TENLER[randi() % TENLER.size()])
	var sac: String = g.get("sac_renk" if cins == "k" else "sac", SACLAR[randi() % SACLAR.size()])
	for ad in _mi:
		var m: MeshInstance3D = _mi[ad]
		for i in m.mesh.get_surface_count():
			var asil := m.mesh.surface_get_material(i)
			if asil == null:
				continue
			if asil.resource_name == "deri":
				_boya(m, i, ten)
			elif asil.resource_name == "sac":
				_boya(m, i, sac)
	_model.get_parent().scale = Vector3.ONE * float(g.get("boy", randf_range(0.93, 1.05)))

func _boya(m: MeshInstance3D, yuzey: int, renk: String) -> void:
	var asil := m.mesh.surface_get_material(yuzey) as StandardMaterial3D
	if asil == null:
		return
	var anahtar := "%d/%s" % [asil.get_instance_id(), renk]
	if not _mat.has(anahtar):
		var k := asil.duplicate() as StandardMaterial3D
		k.albedo_color = Color(renk)
		_mat[anahtar] = k
	m.set_surface_override_material(yuzey, _mat[anahtar])

func _process(delta: float) -> void:
	var kam := get_viewport().get_camera_3d()
	if not is_visible_in_tree() or (kam != null and kam.global_position.distance_squared_to(global_position) > ANIM_MESAFE * ANIM_MESAFE):
		if _ap.is_playing():
			_ap.pause()
		_onceki = Vector3.INF
		return
	var p := global_position
	if _onceki != Vector3.INF and delta > 0.0:
		var v := Vector2(p.x - _onceki.x, p.z - _onceki.z).length() / delta
		if v < 20.0:   # ışınlanma sayılmaz
			_hiz = lerpf(_hiz, v, minf(1.0, delta * 8.0))
			if yone_don and v > 0.3:
				rotation.y = lerp_angle(rotation.y, atan2(p.x - _onceki.x, p.z - _onceki.z), minf(1.0, delta * 10.0))
	_onceki = p
	var klip := "Walk" if _hiz > 0.15 else "Idle"
	if klip != _klip:
		_klip = klip
		_ap.play(klip, 0.2)
		_ap.seek(randf() * _ap.current_animation_length, false)   # herkes aynı adımda olmasın
	elif not _ap.is_playing():
		_ap.play(klip)
	_ap.speed_scale = clampf(_hiz / YURU_HIZ, 0.6, 2.2) if klip == "Walk" else 1.0
