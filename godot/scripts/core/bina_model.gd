extends Node3D
# Süs binalara gerçek 3D model (assets/environment/buildings/*.glb). Kutuya en uygun model seçilir
# (oran + yükseklik), kutunun ölçüsüne ölçeklenir. Her modelin her parçası için tek MultiMesh çizilir;
# yalnızca karakterin yakınındaki ya da görülen binalar modelli çizilir, uzaktakiler kutu kalır.

const KLASOR := "res://assets/environment/buildings/"
const R_YAKIN := 110.0    # bu yarıçapta her zaman model
const R_UZAK := 180.0     # görülen yer için üst sınır (sis kapalıyken de bu)
const BLOK := ["BrickBuilding_4F", "CornerBuilding_Rounded", "Skyscraper_ArtDeco"]
const OZEL := ["Church", "School", "CityHall", "FireStation", "PostOffice", "PublicLibrary", "TrainStation",
	"PowerStation", "Hospital", "RadioTelephoneTower", "Barn", "GrainElevator", "Speakeasy", "GasStation", "Theater", "Bank"]

var harita: Node3D
var _modeller: Array = []   # {ad, boy: Vector3, orta: Vector3 (xz merkez, y taban), parcalar: [{mesh, xf}], blok, ozel}
var _binalar: Array = []    # {n, p, model, rot, xf: Transform3D (bina+ölçek+yerleşim)}
var _mmler: Array = []      # {mm, mi, model, parca}
var _secim := PackedByteArray()

func kur(h: Node3D, liste: Array) -> void:
	harita = h
	_modelleri_oku()
	if _modeller.is_empty():
		return
	for n in liste:
		_yerlestir(n)
	for mi_i in _modeller.size():
		var m: Dictionary = _modeller[mi_i]
		for pi in (m["parcalar"] as Array).size():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = m["parcalar"][pi]["mesh"]
			mm.instance_count = _binalar.size()   # üst sınır; visible_instance_count ile kırpılır
			mm.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			add_child(mi)
			_mmler.append({"mm": mm, "model": mi_i, "parca": pi})
	_secim.resize(_binalar.size())

func _modelleri_oku() -> void:
	for f in DirAccess.get_files_at(KLASOR):
		if not f.ends_with(".glb"):
			continue
		var ps := load(KLASOR + f) as PackedScene
		if ps == null:
			continue
		var kok: Node = ps.instantiate()
		var parcalar: Array = []
		var box: Variant = null
		_topla(kok, Transform3D.IDENTITY, parcalar)
		for p in parcalar:
			var a: AABB = (p["xf"] as Transform3D) * (p["mesh"] as Mesh).get_aabb()
			box = a if box == null else (box as AABB).merge(a)
		kok.free()
		if box == null:
			continue
		var b: AABB = box
		var ad := f.get_basename()
		var kisa := ad.substr(7) if ad.begins_with("Bld_") else ad
		_modeller.append({"ad": ad, "boy": b.size, "orta": Vector3(b.get_center().x, b.position.y, b.get_center().z),
			"parcalar": parcalar, "blok": BLOK.has(ad), "ozel": OZEL.any(func(o): return kisa.contains(o))})

func _topla(n: Node, xf: Transform3D, cikti: Array) -> void:
	if n is Node3D:
		xf = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		cikti.append({"mesh": (n as MeshInstance3D).mesh, "xf": xf})
	for c in n.get_children():
		_topla(c, xf, cikti)

func _yerlestir(n: Node3D) -> void:
	var bw: float = n.boyut.x
	var bd: float = n.boyut.z
	var bh: float = n.boyut.y
	var buyuk := bw > 60.0 and bd > 60.0
	var aday: Array = []   # [skor, model, rot]
	for i in _modeller.size():
		var m: Dictionary = _modeller[i]
		if m["blok"] != buyuk:
			continue
		var boy: Vector3 = m["boy"]
		for rot in 2:
			var mw := boy.z if rot == 1 else boy.x
			var md := boy.x if rot == 1 else boy.z
			var skor := absf(log(bw / mw)) + absf(log(bd / md)) + 0.8 * absf(log(bh / boy.y))
			if m["ozel"]:
				skor += 0.7
			aday.append([skor, i, rot])
	if aday.is_empty():
		return
	aday.sort_custom(func(a, b): return a[0] < b[0])
	var h: int = absi(hash(Vector2i(roundi(n.global_position.x * 3.0), roundi(n.global_position.z * 3.0))))
	var sec: Array = aday[h % mini(4, aday.size())]
	var m: Dictionary = _modeller[sec[1]]
	var boy: Vector3 = m["boy"]
	var rot: int = sec[2]
	var mw := boy.z if rot == 1 else boy.x
	var md := boy.x if rot == 1 else boy.z
	var ol := Vector3(bw / mw, clampf(bh / boy.y, 0.5, 2.2), bd / md)
	var yerel := Transform3D(Basis(Vector3.UP, PI * 0.5 if rot == 1 else 0.0), Vector3.ZERO)
	var orta: Vector3 = m["orta"]
	# modelin merkezi (xz) ve tabanı bina tabanının ortasına gelsin
	var duz := Transform3D(Basis.from_scale(ol), Vector3.ZERO) * yerel * Transform3D(Basis.IDENTITY, -orta)
	_binalar.append({"n": n, "p": n.global_position, "model": sec[1], "xf": n.global_transform * duz})

# gorur: Callable(Vector3, yakin_yaricap) -> bool (gorus.cizilir)
func guncelle(oyuncu: Vector3, gorur: Callable) -> void:
	if _binalar.is_empty():
		return
	var yeni := PackedByteArray()
	yeni.resize(_binalar.size())
	for k in _binalar.size():
		var p: Vector3 = _binalar[k]["p"]
		var d2 := Vector2(p.x - oyuncu.x, p.z - oyuncu.z).length_squared()
		yeni[k] = 1 if d2 < R_UZAK * R_UZAK and gorur.call(p, R_YAKIN) else 0
	if yeni == _secim:
		return
	var eski := _secim
	_secim = yeni
	for k in _binalar.size():   # kutuyu yalnızca değişenlerde aç/kapat
		if yeni[k] != eski[k]:
			var kutu = _binalar[k]["n"]._kutu
			if kutu != null:
				(kutu as MeshInstance3D).visible = yeni[k] == 0
	for e in _mmler:
		var mm: MultiMesh = e["mm"]
		var parca: Transform3D = _modeller[e["model"]]["parcalar"][e["parca"]]["xf"]
		var say := 0
		for k in _binalar.size():
			if yeni[k] == 1 and _binalar[k]["model"] == e["model"]:
				mm.set_instance_transform(say, (_binalar[k]["xf"] as Transform3D) * parca)
				say += 1
		mm.visible_instance_count = say
