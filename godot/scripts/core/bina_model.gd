extends Node3D
# Binaların 3D modelleri (assets/environment/buildings_v3). İki set:
#   • ozel/<Ad>.gltf: adı işletmeyle aynı olan simge yapı ("Hip Sing Tong" -> HipSingTong), parsel ölçüsüne göre üretildi.
#   • modeller/<mahalle>/*.gltf: o mahallenin sıradan binaları (süs binalar ve özel modeli olmayan işletmeler).
# Geniş parsele model yan yana birkaç kez dizilir (uzatılıp bozulmaz). Her model için tek MultiMesh çizilir;
# yalnızca karakterin yakınındaki ya da görülen binalar modelli çizilir, uzaktakiler kutu kalır.

const KLASOR := "res://assets/environment/buildings_v3/modeller/"
const OZEL_KLASOR := "res://assets/environment/buildings_v3/ozel/"
const PALET := "res://assets/environment/buildings_v3/textures/palet.png"
const PALET_ISIK := "res://assets/environment/buildings_v3/textures/palet_isik.png"
const R_YAKIN := 110.0    # bu yarıçapta her zaman model
const R_UZAK := 180.0     # görülen yer için üst sınır (sis kapalıyken de bu)
const YEDEK := {"southside": ["pilsen", "bridgeport", "littleitaly"],
	"wicker": ["pilsen", "eastside"], "gooseisland": ["stockyards", "flats"], "rivernorth": ["littleitaly", "docks"],
	"streeterville": ["downtown", "goldcoast"], "humboldt": ["pilsen", "eastside"], "bucktown": ["flats", "bridgeport"],
	"oldtown": ["pilsen", "eastside"], "lincolnpark": ["goldcoast", "hilltop"], "logansquare": ["hilltop", "eastside"],
	"ravenswood": ["eastside", "bridgeport"], "lakeview": ["eastside", "pilsen"], "uptown": ["downtown", "eastside"]}   # kendi seti olmayan mahalle
const SIMGE := ["church", "chapel", "temple", "observatory", "gasholder", "elevator", "mission", "hall", "union"]   # sıradan parselde seyrek
const IPUCU := {   # işletme adındaki sözcük -> model adında aranacaklar
	"bank": ["bank"], "trust": ["bank"], "cinema": ["theater"], "theater": ["theater"], "hotel": ["hotel"],
	"store": ["store"], "church": ["church", "chapel"], "bakery": ["bakery", "pekarna"], "bakeshop": ["bakery", "pekarna"],
	"barber": ["barber"], "diner": ["diner"], "market": ["market"], "produce": ["market"], "bar": ["saloon", "tavern"],
	"tavern": ["saloon", "tavern"], "grocer": ["grocery", "market"], "fire": ["fire"], "hall": ["hall", "union"],
	"union": ["union", "hall"], "tenement": ["tenement", "flat", "twoflat"], "boarding": ["boarding", "tenement"],
	"foundry": ["foundry"], "factory": ["factory"], "sweatshop": ["factory"], "warehouse": ["warehouse", "coldstore"],
	"cold storage": ["coldstore"], "fish": ["fish"], "grain": ["elevator"], "smith": ["foundry", "shack"],
	"drugstore": ["apteka", "apothecary"], "herbalist": ["apothecary"], "perfumery": ["apothecary", "apteka"],
	"soda": ["gelato"], "tea": ["tea"], "noodle": ["noodle"], "restaurant": ["trattoria", "noodle", "diner"],
	"meat": ["packing"], "butcher": ["packing", "market"], "mansion": ["mansion"], "club": ["club"], "soup": ["mission"],
	"exchange": ["exchange", "deco"], "courier": ["chicago", "deco"], "commerce": ["deco", "tower"],
}

var harita: Node3D
var _modeller: Array = []   # {ad, bolge, ozel, boy: Vector3, orta: Vector3 (xz merkez, y taban), parcalar: [{mesh, xf}]}
var _binalar: Array = []    # {n, p, kopya: [{model, xf}]}
var _mmler: Array = []      # model sırasına göre: o modelin parça MultiMesh'leri
var _ornek: Array = []      # model sırasına göre: o modeli kullanan [bina sırası, xf]
var _secim := PackedByteArray()
var _malzeme: StandardMaterial3D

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
		for c in _binalar[k]["kopya"]:
			_ornek[c["model"]].append([k, c["xf"]])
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

# Pencere ışıkları: gündüz sönük, gece yanar (0..1).
func gece_ayarla(gece: float) -> void:
	if _malzeme != null:
		_malzeme.emission_energy_multiplier = lerpf(0.04, 1.3, gece)

func _modelleri_oku() -> void:
	# bütün modeller aynı paleti kullanır: tek malzeme
	_malzeme = StandardMaterial3D.new()
	_malzeme.albedo_texture = load(PALET)
	_malzeme.emission_enabled = true
	_malzeme.emission = Color.BLACK
	_malzeme.emission_texture = load(PALET_ISIK)
	_malzeme.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_malzeme.roughness = 0.85
	_malzeme.cull_mode = BaseMaterial3D.CULL_DISABLED
	_klasoru_oku(OZEL_KLASOR, "", true)
	for d in ResourceLoader.list_directory(KLASOR):
		if d.ends_with("/"):
			_klasoru_oku(KLASOR + d, d.trim_suffix("/"), false)

func _klasoru_oku(klasor: String, bolge: String, ozel: bool) -> void:
	for f in ResourceLoader.list_directory(klasor):   # dışa aktarılan oyunda da asıl adları verir
		if not f.ends_with(".gltf"):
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
		_modeller.append({"ad": f.get_basename(), "bolge": bolge, "ozel": ozel, "boy": b.size,
			"orta": Vector3(b.get_center().x, b.position.y, b.get_center().z), "parcalar": parcalar})

func _topla(n: Node, xf: Transform3D, cikti: Array) -> void:
	if n is Node3D:
		xf = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, _malzeme)
		cikti.append({"mesh": mesh, "xf": xf})
	for c in n.get_children():
		_topla(c, xf, cikti)

# "St. Mary Church II" -> "stmarychurch"
func _sade(ad: String) -> String:
	return ad.trim_suffix(" III").trim_suffix(" II").trim_suffix(" I").replace(" ", "").replace(".", "").replace("'", "").to_lower()

func _ozel_model(ad: String) -> int:
	var sade := _sade(ad)
	if sade == "synagogue":   # üç ayrı sinagog modeli: ada göre
		sade = "synagogueiii" if ad.ends_with(" III") else ("synagogueii" if ad.ends_with(" II") else sade)
	for i in _modeller.size():
		if _modeller[i]["ozel"] and String(_modeller[i]["ad"]).to_lower() == sade:
			return i
	return -1

func _aday_sec(n: Node3D, bw: float, bd: float, bh: float, h: int) -> int:
	var bolge := String(n.bolge)
	var bolgeler: Array = YEDEK.get(bolge, [bolge])
	var an := "" if n.dolgu else String(n.ad).to_lower()
	var sozcukler := an.split(" ")
	var aday: Array = []   # [skor, model]
	for i in _modeller.size():
		var m: Dictionary = _modeller[i]
		if m["ozel"] or not bolgeler.has(m["bolge"]):
			continue
		var ad: String = m["ad"]
		if ad.ends_with("_gate"):   # kapı kemeri bina değil
			continue
		var boy: Vector3 = m["boy"]
		var adet := _adet(bw, boy.x)
		var skor := absf(log(bw / adet / boy.x)) + absf(log(bd / boy.z)) + 0.6 * absf(log(bh / boy.y))
		for kw in IPUCU:
			if (kw in sozcukler or (kw.contains(" ") and an.contains(kw))) and IPUCU[kw].any(func(x): return ad.contains(x)):
				skor -= 1.5
				break
		if SIMGE.any(func(x): return ad.contains(x)):
			skor += 0.8
		aday.append([skor, i])
	if aday.is_empty():
		return -1
	aday.sort_custom(func(a, b): return a[0] < b[0])
	var sinir: float = aday[0][0] + 0.45   # en iyiye yakın olanlar arasından, sokak tekdüze olmasın
	var say := 0
	while say < mini(5, aday.size()) and aday[say][0] <= sinir:
		say += 1
	return aday[h % say][1]

# geniş parsele yan yana kaç kopya
func _adet(bw: float, mw: float) -> int:
	return maxi(1, roundi(bw / mw))

func _yerlestir(n: Node3D) -> void:
	var bw: float = n.boyut.x
	var bd: float = n.boyut.z
	var bh: float = n.boyut.y
	var h: int = absi(hash(Vector2i(roundi(n.global_position.x * 3.0), roundi(n.global_position.z * 3.0))))
	var sec := -1 if n.dolgu else _ozel_model(String(n.ad))
	var ozel := sec >= 0
	if not ozel:
		sec = _aday_sec(n, bw, bd, bh, h)
	if sec < 0:
		return
	var m: Dictionary = _modeller[sec]
	var boy: Vector3 = m["boy"]
	var adet := 1 if ozel else _adet(bw, boy.x)
	var en := bw / adet
	# boy parselden değil modelden gelir: kapı, pencere, kat ölçüsü her binada aynı kalsın
	var ol := Vector3(en / boy.x, clampf(en / boy.x, 0.85, 1.1), bd / boy.z)
	var yuksek := boy.y * ol.y
	if n._kutu != null:   # uzaktaki kutu da aynı yükseklikte olsun
		var k: MeshInstance3D = n._kutu
		k.scale.y = yuksek / bh
		k.position.y = yuksek * 0.5
	if n._etiket != null:
		n._etiket.position.y = yuksek + 3.0
	var orta: Vector3 = m["orta"]
	var kopya: Array = []
	for i in adet:   # model asla döndürülmez: cephe (+Z) parselin yola bakan yüzünde kalır
		var kay := Vector3(-bw / 2.0 + en * (i + 0.5), 0, 0)
		var duz := Transform3D(Basis.from_scale(ol), kay) * Transform3D(Basis.IDENTITY, -orta)
		kopya.append({"model": sec, "xf": n.global_transform * duz})
	_binalar.append({"n": n, "p": n.global_position, "kopya": kopya})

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
			for c in _binalar[k]["kopya"]:
				degisen[c["model"]] = true
			var kutu = _binalar[k]["n"]._kutu   # kutuyu yalnızca değişenlerde aç/kapat
			if kutu != null:
				(kutu as MeshInstance3D).visible = yeni[k] == 0
	for model in degisen:
		var parcalar: Array = _modeller[model]["parcalar"]
		for pi in parcalar.size():
			var mm: MultiMesh = _mmler[model][pi]
			var parca: Transform3D = parcalar[pi]["xf"]
			var say := 0
			for o in _ornek[model]:
				if yeni[o[0]] == 1:
					mm.set_instance_transform(say, (o[1] as Transform3D) * parca)
					say += 1
			mm.visible_instance_count = say
