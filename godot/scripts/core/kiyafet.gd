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

static func secili(giysi: Dictionary, yuva: String) -> Dictionary:
	var l: Array = KATALOG[yuva]
	var id: String = giysi.get(yuva, "")
	for s in l:
		if s["id"] == id:
			return s
	return l[0]

# model: yüklenmiş karakter sahnesi. Parçaları olmayan modellerde hiçbir şey yapmaz.
static func uygula(model: Node, giysi: Dictionary) -> void:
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
