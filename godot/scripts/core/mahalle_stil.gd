extends RefCounted
# Mahalleye göre sokak görünümü: kıyafet, şapka, araç, kalabalık, isim ve söylenti.
# yayalar.gd bir yayayı/arabayı bir mahalleye yerleştirirken buradan okur. Yalnızca görsel; oyun dengesine etkisi yok.

const VARSAYILAN := {
	"giysi": ["8a6a50", "9a7a58", "5a7aa0", "6a9a6a", "55555e"], "sapka": "kasket", "sapka_oran": 0.4,
	"arac": ["sedan", "sedan", "kupe", "kamyonet"], "arac_renk": ["141416", "1c2c22", "2e2e34", "42161a"],
	"kalabalik": 0.8, "ad": [], "soy": [], "laf": [],
}

const STIL := {
	"hilltop": {"giysi": ["2f3550", "5b4a63", "c9bfa6", "3d4a45", "6e2f38"], "sapka": "fotr", "sapka_oran": 0.7,
		"arac": ["sedan", "kupe", "kupe"], "arac_renk": ["141416", "d8ccb0", "1a2436", "42161a"], "kalabalik": 0.55,
		"laf": ["Bahçıvanım yine gelmedi.", "Bu mahallede polis hemen gelir, merak etme.", "Akşam davetine geliyor musun?"]},
	"downtown": {"giysi": ["22242c", "34363f", "4a4036", "1f2b3a", "5a5c66"], "sapka": "fotr", "sapka_oran": 0.75,
		"arac": ["sedan", "taksi", "taksi", "kupe", "polis"], "arac_renk": ["141416", "1a2436", "2e2e34"], "kalabalik": 1.0,
		"laf": ["Borsa yine oynadı.", "Belediyede işini bilen birini tanıyor musun?", "Taksi! Taksi!"]},
	"goldcoast": {"giysi": ["e6dcc4", "b9a77c", "6b2f45", "2f4a5a", "1d1d22"], "sapka": "silindir", "sapka_oran": 0.45,
		"arac": ["kupe", "kupe", "sedan"], "arac_renk": ["d8ccb0", "6e1f24", "17402f", "141416"], "kalabalik": 0.45,
		"laf": ["Caz kulübü dün gece doluydu.", "Şampanyayı Kanada'dan getirtiyorlar.", "Fakir mahalleye şoförsüz gitmem."]},
	"southside": {"giysi": ["8a6a50", "7a5a68", "5a7aa0", "b04a40", "c8b48a"], "sapka": "kasket", "sapka_oran": 0.5, "kalabalik": 0.9,
		"laf": ["Herkes birbirini tanır burada.", "Annem sana börek göndermiş.", "Yardım eden unutulmaz bizde."]},
	"eastside": {"giysi": ["6a9a6a", "55705a", "7a6248", "44444e", "9a5a3a"], "sapka": "kasket", "sapka_oran": 0.65, "kalabalik": 1.0,
		"ad": ["Sean", "Paddy", "Mick", "Colin", "Nora", "Bridget", "Kathleen", "Eileen"], "soy": ["Murphy", "Doyle", "Kelly", "O'Hara", "Byrne", "Quinn"],
		"laf": ["O'Brien'lar yine kavga çıkarmış.", "Bir bira için neler vermezdim."]},
	"flats": {"giysi": ["5e5448", "6c6258", "4a5260", "7a5a40", "3c3c40"], "sapka": "kasket", "sapka_oran": 0.7,
		"arac": ["kamyonet", "kamyonet", "sedan"], "arac_renk": ["3a3128", "4a4a46", "141416", "5a3a22"], "kalabalik": 0.85,
		"laf": ["Vardiya on iki saat sürdü.", "Burada parayı gösteren konuşur."]},
	"docks": {"giysi": ["3f5262", "5a4a38", "6e6a5a", "2c3440", "8a5a30"], "sapka": "kasket", "sapka_oran": 0.85,
		"arac": ["kamyonet"], "arac_renk": ["3a3128", "4a4a46", "2c3a30", "5a3a22"], "kalabalik": 0.7,
		"laf": ["Gece gemisinden sandık indi, kimse sormasın.", "Sendika toplantısı bu akşam.", "Balık kokusu üstüme sinmiş."]},
	"littleitaly": {"giysi": ["7a2e2e", "3d5a3a", "2b2b30", "b89c6c", "5a3a52"], "sapka": "fotr", "sapka_oran": 0.55, "kalabalik": 1.0,
		"ad": ["Sal", "Vito", "Enzo", "Marco", "Rosa", "Lucia", "Carmela", "Gina"], "soy": ["Rossi", "Russo", "Greco", "Bruno", "Costa", "Ferrara"],
		"laf": ["Pazar yemeğine bekliyoruz.", "Aile her şeydir.", "Nonna'nın sosu gibisi yok."]},
	"stockyards": {"giysi": ["5a4438", "6a5a4a", "48403a", "7a3a30", "55524a"], "sapka": "kasket", "sapka_oran": 0.8,
		"arac": ["kamyonet", "kamyonet", "kamyonet", "sedan"], "arac_renk": ["3a3128", "4a3022", "33332e"], "kalabalik": 0.75,
		"laf": ["Mezbaha kokusu hiç geçmiyor.", "Ekmek yine zamlandı."]},
	"chinatown": {"giysi": ["8a2a28", "26364a", "2e2e34", "6a5a30", "3a5a50"], "sapka": "kasket", "sapka_oran": 0.3, "kalabalik": 0.95,
		"ad": ["Wei", "Jun", "Ming", "Hao", "Mei", "Lan", "Xiu", "Ying"], "soy": ["Chen", "Li", "Wong", "Zhang", "Liu", "Ng"],
		"laf": ["Çay hazır, otur biraz.", "Yabancı çok soru soruyor.", "Önce saygı, sonra iş."]},
	"pilsen": {"giysi": ["6a4a6a", "4a6a8a", "9a6a3a", "5a6a4a", "7a3a3a"], "sapka": "kasket", "sapka_oran": 0.55, "kalabalik": 1.0,
		"ad": ["Jan", "Pavel", "Josef", "Karel", "Anna", "Marie", "Zofia", "Hana"], "soy": ["Novak", "Svoboda", "Kowal", "Dvorak", "Wrona"],
		"laf": ["Komşu komşunun külüne muhtaç.", "Fırından taze ekmek çıktı."]},
	"bridgeport": {"giysi": ["2f3d4f", "55483a", "3e4a3e", "6a6a70", "4a3030"], "sapka": "kasket", "sapka_oran": 0.75,
		"arac": ["kamyonet", "sedan", "sedan"], "arac_renk": ["141416", "3a3128", "1a2436"], "kalabalik": 0.8,
		"laf": ["Demiryolunda grev konuşuluyor.", "Sendikaya aidatını yatırdın mı?"]},
}

static func al(id: String) -> Dictionary:
	var s: Dictionary = VARSAYILAN.duplicate()
	if STIL.has(id):
		s.merge(STIL[id], true)
	return s
