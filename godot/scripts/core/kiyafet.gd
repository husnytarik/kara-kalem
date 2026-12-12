extends RefCounted
# Gardırop: oyuncunun kıyafeti. Parçalar BaseCharacter.glb içindeki ayrı mesh'ler (D:\BlenderModels\bc_giysi.py);
# seçim parçayı gösterir/gizler ve kumaş rengini değiştirir. Seçim oyun.giysi'de (yuva -> id) durur; ilk seçenek varsayılan.

const YUVALAR := ["sapka", "dis", "gomlek", "kravat", "pantolon", "ayakkabi"]
const YUVA_AD := {"sapka": "Şapka", "dis": "Ceket / yelek", "gomlek": "Gömlek", "kravat": "Kravat", "pantolon": "Pantolon", "ayakkabi": "Ayakkabı"}
# yuvanın yönettiği mesh'ler (seçeneğin "parca"sı dışındakiler gizlenir)
const PARCALAR := {"sapka": ["BC_Hat", "BC_Cap"], "dis": ["BC_Jacket", "BC_Vest"], "gomlek": ["BC_Shirt"], "kravat": ["BC_Tie"], "pantolon": ["BC_Pants"], "ayakkabi": ["BC_Shoes"]}

const KATALOG := {
	"sapka": [
		{"id": "fotr_gri", "ad": "Gri fötr", "parca": "BC_Hat", "renk": Color(0.27, 0.25, 0.23), "fiyat": 0},
		{"id": "fotr_siyah", "ad": "Siyah fötr", "parca": "BC_Hat", "renk": Color(0.08, 0.08, 0.09), "fiyat": 0},
		{"id": "fotr_bej", "ad": "Bej fötr", "parca": "BC_Hat", "renk": Color(0.56, 0.46, 0.32), "fiyat": 0},
		{"id": "kasket", "ad": "Kasket", "parca": "BC_Cap", "renk": Color(0.29, 0.24, 0.19), "fiyat": 0},
		{"id": "yok", "ad": "Şapkasız", "parca": "", "fiyat": 0}],
	"dis": [
		{"id": "ceket_antrasit", "ad": "Antrasit ceket", "parca": "BC_Jacket", "renk": Color(0.18, 0.17, 0.19), "fiyat": 0},
		{"id": "ceket_lacivert", "ad": "Lacivert ceket", "parca": "BC_Jacket", "renk": Color(0.10, 0.15, 0.30), "fiyat": 0},
		{"id": "ceket_kahve", "ad": "Kahverengi ceket", "parca": "BC_Jacket", "renk": Color(0.34, 0.22, 0.13), "fiyat": 0},
		{"id": "ceket_krem", "ad": "Krem keten ceket", "parca": "BC_Jacket", "renk": Color(0.72, 0.65, 0.50), "fiyat": 0},
		{"id": "yelek_siyah", "ad": "Siyah yelek", "parca": "BC_Vest", "renk": Color(0.10, 0.09, 0.09), "fiyat": 0},
		{"id": "yelek_bordo", "ad": "Bordo yelek", "parca": "BC_Vest", "renk": Color(0.34, 0.08, 0.09), "fiyat": 0},
		{"id": "yok", "ad": "Gömlekle gez", "parca": "", "fiyat": 0}],
	"gomlek": [
		{"id": "beyaz", "ad": "Beyaz gömlek", "parca": "BC_Shirt", "renk": Color(0.84, 0.82, 0.76), "fiyat": 0},
		{"id": "mavi", "ad": "Mavi gömlek", "parca": "BC_Shirt", "renk": Color(0.42, 0.55, 0.72), "fiyat": 0},
		{"id": "haki", "ad": "Haki iş gömleği", "parca": "BC_Shirt", "renk": Color(0.45, 0.42, 0.28), "fiyat": 0}],
	"kravat": [
		{"id": "bordo", "ad": "Bordo kravat", "parca": "BC_Tie", "renk": Color(0.42, 0.05, 0.06), "fiyat": 0},
		{"id": "lacivert", "ad": "Lacivert kravat", "parca": "BC_Tie", "renk": Color(0.07, 0.10, 0.28), "fiyat": 0},
		{"id": "siyah", "ad": "Siyah kravat", "parca": "BC_Tie", "renk": Color(0.05, 0.05, 0.05), "fiyat": 0},
		{"id": "yok", "ad": "Kravatsız", "parca": "", "fiyat": 0}],
	"pantolon": [
		{"id": "antrasit", "ad": "Antrasit pantolon", "parca": "BC_Pants", "renk": Color(0.17, 0.16, 0.17), "fiyat": 0},
		{"id": "lacivert", "ad": "Lacivert pantolon", "parca": "BC_Pants", "renk": Color(0.10, 0.14, 0.27), "fiyat": 0},
		{"id": "kahve", "ad": "Kahverengi pantolon", "parca": "BC_Pants", "renk": Color(0.30, 0.20, 0.12), "fiyat": 0},
		{"id": "bej", "ad": "Bej pantolon", "parca": "BC_Pants", "renk": Color(0.60, 0.52, 0.37), "fiyat": 0}],
	"ayakkabi": [
		{"id": "kahve", "ad": "Kahverengi iskarpin", "parca": "BC_Shoes", "renk": Color(0.24, 0.13, 0.07), "fiyat": 0},
		{"id": "siyah", "ad": "Siyah rugan", "parca": "BC_Shoes", "renk": Color(0.04, 0.04, 0.045), "fiyat": 0},
		{"id": "taba", "ad": "Taba ayakkabı", "parca": "BC_Shoes", "renk": Color(0.52, 0.30, 0.13), "fiyat": 0}],
}

# yeni low-poly karakterdeki karşılıkları (kravat mesh'i yok); BaseCharacter (dövüş) BC_ adlarını kullanır
const YENI := {"BC_Hat": "Sapka_Fotr", "BC_Cap": "Sapka_Kasket", "BC_Jacket": "Ceket", "BC_Vest": "Yelek", "BC_Shirt": "Gomlek", "BC_Pants": "Pantolon", "BC_Shoes": "Ayakkabi"}
# giysi görünürken altındaki gövde parçası gizlenir (içinden çıkmasın)
const ORTER := {"Gomlek": ["Vucut_Govde", "Vucut_Kollar"], "Pantolon": ["Vucut_Kalca", "Vucut_Bacaklar"], "Ayakkabi": ["Vucut_Ayaklar"]}

static var _mat := {}   # "mesh/yüzey/renk" -> malzeme

# ---------- cinsiyet ----------
const MODEL := {"e": "res://assets/characters/lowpoly/Karakter_LowPoly.glb", "k": "res://assets/characters/lowpoly/Kadin_LowPoly.glb"}
const BOY := {"e": 1.75, "k": 1.65}

# ---------- kadın gardırobu ----------
const KADIN_YUVALAR := ["k_elbise", "k_manto", "k_sapka", "k_sac", "k_kolye", "k_ayakkabi"]
const KADIN_AD := {"k_elbise": "Elbise", "k_manto": "Manto", "k_sapka": "Şapka", "k_sac": "Saç", "k_kolye": "Kolye", "k_ayakkabi": "Ayakkabı"}
const KADIN_KATALOG := {
	"k_elbise": [
		{"id": "gunduz_petrol", "ad": "Petrol gündüz elbisesi", "tip": "gunduz", "renk": "2f5560", "fiyat": 0},
		{"id": "gunduz_gul", "ad": "Gül kurusu gündüz elbisesi", "tip": "gunduz", "renk": "955252", "fiyat": 0},
		{"id": "gunduz_yesil", "ad": "Yeşil gündüz elbisesi", "tip": "gunduz", "renk": "3f5934", "fiyat": 0},
		{"id": "bluz_kahve", "ad": "Krem bluz, kahve etek", "tip": "calisan", "renk": "d3c9ab", "etek": "4a3022", "fiyat": 0},
		{"id": "bluz_lacivert", "ad": "Krem bluz, lacivert etek", "tip": "calisan", "renk": "d3c9ab", "etek": "202c4c", "fiyat": 0},
		{"id": "flapper_siyah", "ad": "Siyah flapper", "tip": "flapper", "renk": "17171c", "fiyat": 0},
		{"id": "flapper_bordo", "ad": "Bordo flapper", "tip": "flapper", "renk": "68181b", "fiyat": 0},
		{"id": "flapper_zumrut", "ad": "Zümrüt flapper", "tip": "flapper", "renk": "155040", "fiyat": 0}],
	"k_manto": [
		{"id": "yok", "ad": "Mantosuz", "renk": "", "fiyat": 0},
		{"id": "bordo", "ad": "Bordo manto", "renk": "531d20", "fiyat": 0},
		{"id": "lacivert", "ad": "Lacivert manto", "renk": "1e2e48", "fiyat": 0},
		{"id": "siyah", "ad": "Siyah manto", "renk": "1d1c1f", "fiyat": 0}],
	"k_sapka": [
		{"id": "cloche_kahve", "ad": "Kahve cloche", "tip": "cloche", "renk": "5a4c3a", "fiyat": 0},
		{"id": "cloche_bordo", "ad": "Bordo cloche", "tip": "cloche", "renk": "5e1e22", "fiyat": 0},
		{"id": "cloche_siyah", "ad": "Siyah cloche", "tip": "cloche", "renk": "1c1b1e", "fiyat": 0},
		{"id": "tuy", "ad": "Tüylü saç bandı", "tip": "tuy", "renk": "", "fiyat": 0},
		{"id": "yok", "ad": "Şapkasız", "tip": "", "renk": "", "fiyat": 0}],
	"k_sac": [
		{"id": "kut", "ad": "Küt saç", "fiyat": 0},
		{"id": "topuz", "ad": "Topuz", "fiyat": 0}],
	"k_kolye": [
		{"id": "yok", "ad": "Kolyesiz", "fiyat": 0},
		{"id": "inci", "ad": "İnci kolye", "fiyat": 0}],
	"k_ayakkabi": [
		{"id": "siyah", "ad": "Siyah bantlı ayakkabı", "renk": "151214", "fiyat": 0},
		{"id": "kahve", "ad": "Kahverengi ayakkabı", "renk": "3d2112", "fiyat": 0},
		{"id": "krem", "ad": "Krem ayakkabı", "renk": "b8a888", "fiyat": 0}],
}

static func yuvalar(cins: String) -> Array:
	return KADIN_YUVALAR if cins == "k" else YUVALAR.filter(func(y): return y != "kravat")   # modelde kravat mesh'i yok

static func yuva_ad(yuva: String) -> String:
	return KADIN_AD.get(yuva, YUVA_AD.get(yuva, yuva))

static func katalog(yuva: String) -> Array:
	return KADIN_KATALOG[yuva] if KADIN_KATALOG.has(yuva) else KATALOG[yuva]

# Kadın modelini giydirir. g: {tip: "gunduz"|"calisan"|"flapper", renk, etek, manto (renk; "" yok),
# sapka: "cloche"|"tuy"|"", sapka_renk, sac: "kut"|"topuz", kolye: bool, ayakkabi}
static func kadin_uygula(model: Node, g: Dictionary) -> void:
	var tip: String = g.get("tip", "gunduz")
	var manto: String = g.get("manto", "")
	var sapka: String = g.get("sapka", "")
	var sac: String = "kut" if sapka != "" else String(g.get("sac", "kut"))   # şapka ve bant küt saça göre
	var goster := {   # mesh adı -> renk ("" = kendi rengi); listede olmayan giysi gizlenir
		"Corap": "", "Ayakkabi": g.get("ayakkabi", "151214"),
		"Sac_Kut" if sac == "kut" else "Sac_Topuz": "",
	}
	if manto != "":
		goster["Manto"] = manto
		goster["Etek"] = g.get("etek", g.get("renk", "3a2a20"))
	elif tip == "calisan":
		goster["Bluz"] = g.get("renk", "d3c9ab")
		goster["Etek"] = g.get("etek", "4a3022")
	elif tip == "flapper":
		goster["Elbise_Flapper"] = g.get("renk", "17171c")
	else:
		goster["Elbise_Gunduz"] = g.get("renk", "2f5560")
	if sapka == "cloche":
		goster["Sapka_Cloche"] = g.get("sapka_renk", "5a4c3a")
	elif sapka == "tuy":
		goster["Bant_Tuy"] = ""
	if g.get("kolye", false) and manto == "":
		goster["Kolye_Inci"] = ""
	var flapper := goster.has("Elbise_Flapper")
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var ad := String(m.name)
		if ad.begins_with("Vucut_"):   # giysinin altındaki gövde gizlenir (içinden çıkmasın)
			var gizli: Array = ["Vucut_Kalca", "Vucut_Ayaklar"] if flapper else ["Vucut_Govde", "Vucut_Kollar", "Vucut_Kalca", "Vucut_Uyluk", "Vucut_Ayaklar"]
			m.visible = not gizli.has(ad)
			continue
		m.visible = goster.has(ad)
		if m.visible and goster[ad] != "":
			_boya(m, ad, Color(goster[ad]))

static func _kadin_secim(giysi: Dictionary) -> Dictionary:
	var el := secili(giysi, "k_elbise")
	var sp := secili(giysi, "k_sapka")
	return {"tip": el["tip"], "renk": el["renk"], "etek": el.get("etek", el["renk"]), "manto": secili(giysi, "k_manto")["renk"],
		"sapka": sp["tip"], "sapka_renk": sp["renk"], "sac": secili(giysi, "k_sac")["id"],
		"kolye": secili(giysi, "k_kolye")["id"] == "inci", "ayakkabi": secili(giysi, "k_ayakkabi")["renk"]}

static func secili(giysi: Dictionary, yuva: String) -> Dictionary:
	var l: Array = katalog(yuva)
	var id: String = giysi.get(yuva, "")
	for s in l:
		if s["id"] == id:
			return s
	return l[0]

# model: yüklenmiş karakter sahnesi. Parçaları olmayan modellerde hiçbir şey yapmaz.
static func uygula(model: Node, giysi: Dictionary) -> void:
	if model.find_child("Elbise_Flapper", true, false) != null:
		kadin_uygula(model, _kadin_secim(giysi))
		return
	for yuva in YUVALAR:
		var sec := secili(giysi, yuva)
		for ad in PARCALAR[yuva]:
			var mi := model.find_child(ad, true, false) as MeshInstance3D
			if mi == null and YENI.has(ad):
				mi = model.find_child(YENI[ad], true, false) as MeshInstance3D
			if mi == null:
				continue
			mi.visible = ad == sec["parca"]
			if mi.visible:
				_boya(mi, ad, sec["renk"])
	for giysi_ad in ORTER:
		var g := model.find_child(giysi_ad, true, false) as MeshInstance3D
		if g == null:
			continue
		for alt in ORTER[giysi_ad]:
			var v := model.find_child(alt, true, false) as MeshInstance3D
			if v != null:
				v.visible = not g.visible

static func _boya(mi: MeshInstance3D, ad: String, renk: Color) -> void:
	for i in mi.mesh.get_surface_count():
		var asil := mi.mesh.surface_get_material(i) as StandardMaterial3D
		if asil == null:
			continue
		var c := renk
		if i > 0:   # yaka klapası biraz koyu; kemer, taban, şapka şeridi olduğu gibi kalır
			if ad != "BC_Jacket" and ad != "BC_Vest":
				continue
			c = renk.darkened(0.35)
		var anahtar := "%d/%d/%s" % [mi.mesh.get_instance_id(), i, c.to_html()]
		if not _mat.has(anahtar):
			var m := asil.duplicate() as StandardMaterial3D
			m.albedo_color = c
			_mat[anahtar] = m
		mi.set_surface_override_material(i, _mat[anahtar])
