extends Node3D
# Süs binalara gerçek 3D model (assets/environment/buildings_v2/modeller/*.gltf, ortak dokular ../textures). Kutuya en uygun model seçilir
# (oran + yükseklik), kutunun ölçüsüne ölçeklenir. Her modelin her parçası için tek MultiMesh çizilir;
# yalnızca karakterin yakınındaki ya da görülen binalar modelli çizilir, uzaktakiler kutu kalır.

const KLASOR := "res://assets/environment/buildings_v2/modeller/"
const R_YAKIN := 110.0    # bu yarıçapta her zaman model
const R_UZAK := 180.0     # görülen yer için üst sınır (sis kapalıyken de bu)
const BLOK := ["BrickBuilding_4F", "CornerBuilding_Rounded", "Skyscraper_ArtDeco"]
const OZEL := ["Church", "School", "CityHall", "FireStation", "PostOffice", "PublicLibrary", "TrainStation",
	"PowerStation", "Hospital", "RadioTelephoneTower", "Barn", "GrainElevator", "Speakeasy", "GasStation", "Theater", "Bank",
	"PoliceStation", "TelephoneExchange", "MasonicTemple", "Courthouse", "GothicTower", "StreetcarBarn", "WaterTower", "SavingsLoan", "OddFellowsLodge", "IceHouse"]

var harita: Node3D
var _modeller: Array = []   # {ad, boy: Vector3, orta: Vector3 (xz merkez, y taban), parcalar: [{mesh, xf}], blok, ozel}
var _binalar: Array = []    # {n, p, model, rot, xf: Transform3D (bina+ölçek+yerleşim)}
var _mmler: Array = []      # model sırasına göre: o modelin parça MultiMesh'leri
var _ornek: Array = []      # model sırasına göre: o modeli kullanan binaların sıraları
var _secim := PackedByteArray()

func kur(h: Node3D, liste: Array) -> void:
	harita = h
	_modelleri_oku()
	if _modeller.is_empty():
		return
	for n in liste:
		_yerlestir(n)
	_ornek.resize(_modeller.size())
	for i in _modeller.size():
		_ornek[i] = []
	for k in _binalar.size():
		_ornek[_binalar[k]["model"]].append(k)
	for mi_i in _modeller.size():
		var mmler: Array = []
		if not _ornek[mi_i].is_empty():
			for parca in _modeller[mi_i]["parcalar"]:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = parca["mesh"]
				mm.instance_count = _ornek[mi_i].size()   # yalnızca bu modeli kullanan bina kadar
				mm.visible_instance_count = 0
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				add_child(mi)
				mmler.append(mm)
		_mmler.append(mmler)
	_secim.resize(_binalar.size())

func _modelleri_oku() -> void:
	_klasoru_oku(KLASOR, "")
	for d in ResourceLoader.list_directory(KLASOR):   # modeller/<bolge_id>/*.gltf: o mahalleye özel bina seti
		if d.ends_with("/"):
			_klasoru_oku(KLASOR + d, d.trim_suffix("/"))

func _klasoru_oku(klasor: String, bolge: String) -> void:
	for f in ResourceLoader.list_directory(klasor):   # dışa aktarılan oyunda da asıl adları verir
		if not f.ends_with(".gltf") or f.begins_with("StreetProps"):
			continue
		var ps := load(klasor + f) as PackedScene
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
		_modeller.append({"ad": ad, "bolge": bolge, "boy": b.size, "orta": Vector3(b.get_center().x, b.position.y, b.get_center().z),
			"parcalar": parcalar, "blok": BLOK.has(ad), "ozel": OZEL.any(func(o): return kisa.contains(o))})

func _topla(n: Node, xf: Transform3D, cikti: Array) -> void:
	if n is Node3D:
		xf = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		cikti.append({"mesh": (n as MeshInstance3D).mesh, "xf": xf})
	for c in n.get_children():
		_topla(c, xf, cikti)

const TUR_BOLGE := {
	1: ["flats", "southside", "pilsen", "bridgeport", "littleitaly", "chinatown", "stockyards"],   # 61-70 yoksul
	2: ["downtown", "goldcoast", "hilltop"],                                                        # 71-80 büyük şehir
	3: ["docks", "stockyards", "bridgeport", "eastside"],                                           # 81-90 endüstri
}


func _tur_no(ad: String) -> int:
	var no := ad.substr(4, 2).to_int()
	return 1 if no >= 61 and no <= 70 else (2 if no >= 71 and no <= 80 else (3 if no >= 81 and no <= 90 else 0))


func _tur_uygun(ad: String, bolge: String) -> bool:
	var tur := _tur_no(ad)
	return tur == 0 or bolge in TUR_BOLGE[tur]


func _yerlestir(n: Node3D) -> void:
	var bw: float = n.boyut.x
	var bd: float = n.boyut.z
	var bh: float = n.boyut.y
	var buyuk := bw > 60.0 and bd > 60.0
	var aday: Array = []   # [skor, model, rot]
	var bolge_var := _modeller.any(func(q): return q["bolge"] == String(n.bolge))   # mahallenin kendi seti varsa yalnız o
	for i in _modeller.size():
		var m: Dictionary = _modeller[i]
		if String(m["bolge"]) != (String(n.bolge) if bolge_var else ""):
			continue
		if m["blok"] != buyuk:
			continue
		if not _tur_uygun(String(m["ad"]), String(n.bolge)):
			continue
		var boy: Vector3 = m["boy"]
		var kisa: String = String(m["ad"]).substr(7).to_lower()
		var ipucu := false
		if not n.dolgu:   # işletme/özel bina: adı modelin türüne uyuyorsa tercih et
			var an: String = String(n.ad).to_lower()
			for kw in ["bank", "theater", "theatre", "church", "school", "hospital", "diner", "bakery", "drugstore", "hotel", "library", "post", "fire", "police", "speakeasy", "pool", "hardware", "general", "hall", "station", "factory", "warehouse", "garage", "market", "funeral", "ballroom", "court"]:
				if an.contains(kw) and kisa.contains(kw):
					ipucu = true
		for rot in 1:   # model asla döndürülmez: cephe (+Z) parselin yola bakan yüzünde kalır
			var mw := boy.z if rot == 1 else boy.x
			var md := boy.x if rot == 1 else boy.z
			var skor := absf(log(bw / mw)) + absf(log(bd / md)) + 0.8 * absf(log(bh / boy.y))
			if m["ozel"] and not ipucu:
				skor += 0.7
			if ipucu:
				skor -= 1.5
			if _tur_no(String(m["ad"])) > 0:   # mahalleye özgü set: ortak havuza baskın
				skor -= 2.5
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
func guncelle(odak: Vector3, gorur: Callable, uzak: float = R_UZAK) -> void:
	if _binalar.is_empty():
		return
	var yeni := PackedByteArray()
	yeni.resize(_binalar.size())
	for k in _binalar.size():
		var p: Vector3 = _binalar[k]["p"]
		var d2 := Vector2(p.x - odak.x, p.z - odak.z).length_squared()
		yeni[k] = 1 if d2 < uzak * uzak and gorur.call(p, R_YAKIN) else 0
	if yeni == _secim:
		return
	var eski := _secim
	_secim = yeni
	var degisen := {}   # yalnızca görünürlüğü değişen binaların modelleri yeniden yazılır
	for k in _binalar.size():
		if yeni[k] != eski[k]:
			degisen[_binalar[k]["model"]] = true
			var kutu = _binalar[k]["n"]._kutu   # kutuyu yalnızca değişenlerde aç/kapat
			if kutu != null:
				(kutu as MeshInstance3D).visible = yeni[k] == 0
	for model in degisen:
		var parcalar: Array = _modeller[model]["parcalar"]
		for pi in parcalar.size():
			var mm: MultiMesh = _mmler[model][pi]
			var parca: Transform3D = parcalar[pi]["xf"]
			var say := 0
			for k in _ornek[model]:
				if yeni[k] == 1:
					mm.set_instance_transform(say, (_binalar[k]["xf"] as Transform3D) * parca)
					say += 1
			mm.visible_instance_count = say
