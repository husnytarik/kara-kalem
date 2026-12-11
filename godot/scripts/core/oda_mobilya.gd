extends RefCounted
# Yazıhane mobilya kataloğu. Her yuva (masa, sandalye...) için seçenekler; oyuncu paraya göre değiştirir.
# Seçenek: id, ad, model (assets/environment/furniture/katalog_v2/modeller/<tür>/<model>.gltf), fiyat, rot (derece), olcek (Vector3), yer (konum kayması).
# Seçili olan oyun durumunda (oyun.oda_mob: yuva -> id) tutulur; ilk seçenek varsayılandır.

const YUVALAR := ["duvar", "masa", "sandalye", "koltuk", "hali"]
# Duvar kağıdı: klasöre atılan her seamless görsel bir seçenek olur (adı dosya adından). Yalnızca renk dokusu değişir.
const DUVAR_KLASOR := "res://assets/environment/furniture/duvar_kagidi/"
const YUVA_AD := {"duvar": "Duvar kağıdı", "masa": "Masa", "sandalye": "Sandalye", "koltuk": "Koltuk", "hali": "Halı"}

const KATALOG := {
	"masa": [
		{"id": "pedestal", "ad": "Çift kaideli masa", "model": "Masa_Pedestal", "fiyat": 0, "rot": 0.0, "olcek": Vector3.ONE},
		{"id": "artdeco", "ad": "Art Deco masa", "model": "Masa_ArtDeco", "fiyat": 0, "rot": 180.0, "olcek": Vector3(0.92, 1.0, 1.0)},
		{"id": "yazi", "ad": "Yazı masası", "model": "Masa_Yazi", "fiyat": 0, "rot": 180.0, "olcek": Vector3(1.15, 0.96, 1.15)},
		{"id": "uzun", "ad": "Uzun toplantı masası", "model": "Masa_Uzun", "fiyat": 0, "rot": 180.0, "olcek": Vector3(0.76, 1.01, 1.0)},
	],
	"sandalye": [
		{"id": "klasik", "ad": "Klasik patron koltuğu", "model": "Sandalye_PatronKlasik", "fiyat": 0, "rot": 0.0, "olcek": Vector3.ONE},
		{"id": "banker", "ad": "Banker koltuğu", "model": "Sandalye_Banker", "fiyat": 0, "rot": 0.0, "olcek": Vector3.ONE, "yer": Vector3(0, 0, 0.1)},
		{"id": "artdeco", "ad": "Art Deco sandalye", "model": "Sandalye_ArtDeco", "fiyat": 0, "rot": 0.0, "olcek": Vector3.ONE * 1.1, "yer": Vector3(0, 0, 0.1)},
		{"id": "patron", "ad": "Deri patron koltuğu", "model": "Koltuk_DeriPatron", "fiyat": 0, "rot": 0.0, "olcek": Vector3.ONE, "yer": Vector3(0, 0, 0.1)},
	],
	"koltuk": [
		{"id": "wingback", "ad": "Kanatlı koltuk", "model": "Koltuk_Wingback", "fiyat": 0, "rot": 0.0, "olcek": Vector3.ONE},
		{"id": "club", "ad": "Club koltuk", "model": "Koltuk_Club", "fiyat": 0, "rot": 0.0, "olcek": Vector3.ONE * 1.2},
		{"id": "chesterfield", "ad": "Chesterfield kanepe", "model": "Kanepe_Chesterfield", "fiyat": 0, "rot": 0.0, "olcek": Vector3.ONE * 0.85, "yer": Vector3(0, 0, -0.5)},
	],
	"hali": [
		{"id": "buhara", "ad": "Buhara halısı", "model": "Hali_Buhara", "fiyat": 0, "rot": 0.0, "olcek": Vector3.ONE},
		{"id": "kirmizi", "ad": "Kırmızı halı", "model": "Hali_Kirmizi", "fiyat": 0, "rot": 0.0, "olcek": Vector3(0.89, 1, 1.0)},
		{"id": "yesil", "ad": "Yeşil halı", "model": "Hali_Yesil", "fiyat": 0, "rot": 0.0, "olcek": Vector3(0.89, 1, 1.0)},
		{"id": "artdeco", "ad": "Art Deco halı", "model": "Hali_ArtDeco", "fiyat": 0, "rot": 0.0, "olcek": Vector3(1.0, 1, 1.0)},
		{"id": "yuvarlak", "ad": "Yuvarlak halı", "model": "Hali_Yuvarlak", "fiyat": 0, "rot": 0.0, "olcek": Vector3(1.0, 1, 1.0)},
	],
}

# Henüz seçim yapılmamışsa kullanılan seçenek (duvarda liste başı eski badanadır).
const VARSAYILAN := {"duvar": "bordo_yelpaze"}

static func secenekler(yuva: String) -> Array:
	if yuva != "duvar":
		return KATALOG[yuva]
	var l: Array = [{"id": "varsayilan", "ad": "Eski badana", "dosya": "", "fiyat": 0}]
	for f in ResourceLoader.list_directory(DUVAR_KLASOR):
		if f.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]:
			l.append({"id": f.get_basename(), "ad": f.get_basename().replace("_", " ").capitalize(), "dosya": DUVAR_KLASOR + f, "fiyat": 0})
	return l

static func secili(mob: Dictionary, yuva: String) -> Dictionary:
	var l: Array = secenekler(yuva)
	for s in l:
		if s["id"] == mob.get(yuva, VARSAYILAN.get(yuva, "")):
			return s
	return l[0]
