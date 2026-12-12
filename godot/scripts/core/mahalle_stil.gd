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

# ---------- gardırop: mahallenin kılığı ----------
# fotr/kasket: şapka olasılığı (kalanı başı açık). ceket/yelek: dış giyim olasılığı (kalanı gömlekle).
const GARDIROP_VARSAYILAN := {
	"fotr": 0.25, "kasket": 0.4, "ceket": 0.5, "yelek": 0.25,
	"sapka_renk": ["443e38", "2a241e", "554d3c", "1c1c20"], "ceket_renk": ["2f2b30", "4a3a28", "1f2b45", "55524c"],
	"yelek_renk": ["1d1a19", "593c2c", "4a4440"], "gomlek": ["d6d0c0", "6b8cb8", "737047", "b8ad98"],
	"pantolon": ["2b2a2d", "4d331f", "1a2445", "6a6052"], "ayakkabi": ["3d2112", "0d0d0e", "5a3a20"],
}
const GARDIROP := {
	"hilltop": {"fotr": 0.65, "kasket": 0.05, "ceket": 0.8, "yelek": 0.15, "sapka_renk": ["6e665c", "141416", "8f7550"],
		"ceket_renk": ["2f3550", "5b4a63", "b5a98c", "3d4a45", "4a3426"], "gomlek": ["e8e4d8", "d8d0ba", "aebfd6"], "pantolon": ["2b2a2d", "6e6252", "202838"], "ayakkabi": ["0d0d0e", "3d2112", "85501f"]},
	"downtown": {"fotr": 0.75, "kasket": 0.08, "ceket": 0.85, "yelek": 0.12, "sapka_renk": ["46413c", "141416", "2c2c34"],
		"ceket_renk": ["22242c", "34363f", "4a4036", "1f2b3a", "5a5c66"], "gomlek": ["e8e4d8", "d6dce6", "cec8b8"], "pantolon": ["1c1d22", "34363f", "2b2a2d", "3a342c"], "ayakkabi": ["0d0d0e", "241309"]},
	"goldcoast": {"fotr": 0.8, "kasket": 0.0, "ceket": 0.9, "yelek": 0.1, "sapka_renk": ["0e0e10", "b3a587", "d8ccb0"],
		"ceket_renk": ["e6dcc4", "b9a77c", "6b2f45", "2f4a5a", "1d1d22"], "yelek_renk": ["6b2f45", "d8ccb0"], "gomlek": ["f0ede4", "e8e0cc"], "pantolon": ["d8ccb0", "1d1d22", "8a7c60"], "ayakkabi": ["0d0d0e", "d8ccb0", "85501f"]},
	"southside": {"fotr": 0.25, "kasket": 0.4, "ceket": 0.4, "yelek": 0.35,
		"ceket_renk": ["8a6a50", "7a5a68", "4a5a78", "6e3a30"], "yelek_renk": ["593c2c", "7a3a30", "3a4658"], "gomlek": ["d6d0c0", "c8b48a", "8aa0c0", "b0776a"]},
	"eastside": {"fotr": 0.05, "kasket": 0.75, "ceket": 0.35, "yelek": 0.4, "sapka_renk": ["3a4634", "554d3c", "2a241e"],
		"ceket_renk": ["55705a", "7a6248", "44444e", "6a4630"], "yelek_renk": ["33402e", "593c2c"], "gomlek": ["c8c2b0", "6a9a6a", "9a8a70"], "pantolon": ["3a342c", "4d331f", "44444e"]},
	"flats": {"fotr": 0.05, "kasket": 0.7, "ceket": 0.25, "yelek": 0.35, "sapka_renk": ["3c3c40", "2a241e", "4a4238"],
		"ceket_renk": ["5e5448", "4a5260", "3c3c40"], "gomlek": ["9a9484", "6c6258", "5a6878", "737047"], "pantolon": ["3c3c40", "5e5448", "4a3a2a"], "ayakkabi": ["2a1c12", "1a1612"]},
	"docks": {"fotr": 0.0, "kasket": 0.85, "ceket": 0.35, "yelek": 0.25, "sapka_renk": ["1e2a36", "2c3440", "4a4438"],
		"ceket_renk": ["2c3440", "3f5262", "5a4a38", "8a5a30"], "yelek_renk": ["6a4a28", "2c3440"], "gomlek": ["3f5262", "8a8470", "8a5a30", "b8ad98"], "pantolon": ["2c3440", "4a4030", "34302a"], "ayakkabi": ["2a1c12", "141210"]},
	"littleitaly": {"fotr": 0.5, "kasket": 0.2, "ceket": 0.45, "yelek": 0.4, "sapka_renk": ["141416", "3a2a20", "5a2a2a"],
		"ceket_renk": ["7a2e2e", "3d5a3a", "2b2b30", "8a744a"], "yelek_renk": ["1d1a19", "7a2e2e", "3d5a3a"], "gomlek": ["f0ede4", "e0d4b4", "c8a8a0"]},
	"stockyards": {"fotr": 0.0, "kasket": 0.8, "ceket": 0.2, "yelek": 0.3, "sapka_renk": ["3a2e26", "48403a", "55524a"],
		"ceket_renk": ["5a4438", "48403a"], "gomlek": ["8a7a68", "9a9488", "7a3a30", "6a5a4a"], "pantolon": ["48403a", "5a4438", "34302c"], "ayakkabi": ["2a1c12", "241a14"]},
	"chinatown": {"fotr": 0.2, "kasket": 0.2, "ceket": 0.6, "yelek": 0.25, "sapka_renk": ["101012", "2a241e"],
		"ceket_renk": ["8a2a28", "26364a", "1c1c22", "3a5a50", "26364a"], "yelek_renk": ["101012", "8a2a28"], "gomlek": ["d8d0ba", "26364a", "6a5a30"], "pantolon": ["141418", "26364a", "2e2e34"], "ayakkabi": ["0d0d0e"]},
	"pilsen": {"fotr": 0.15, "kasket": 0.55, "ceket": 0.35, "yelek": 0.45,
		"ceket_renk": ["6a4a6a", "4a6a8a", "9a6a3a", "5a6a4a"], "yelek_renk": ["7a3a3a", "5a6a4a", "593c2c"], "gomlek": ["e0d8c4", "a8b8d0", "c8a878"]},
	"bridgeport": {"fotr": 0.1, "kasket": 0.7, "ceket": 0.4, "yelek": 0.3,
		"ceket_renk": ["2f3d4f", "55483a", "3e4a3e", "4a3030"], "gomlek": ["b8ad98", "6a6a70", "6b8cb8"]},
}

# Mahallenin gardırobundan rastgele bir kılık (sakin.gd giydir sözlüğü).
static func kilik(id: String) -> Dictionary:
	var g: Dictionary = GARDIROP_VARSAYILAN.duplicate()
	if GARDIROP.has(id):
		g.merge(GARDIROP[id], true)
	var sec := func(l: Array) -> String: return l[randi() % l.size()]
	var s := randf()
	var d := randf()
	return {
		"sapka": "fotr" if s < float(g["fotr"]) else ("kasket" if s < float(g["fotr"]) + float(g["kasket"]) else ""),
		"sapka_renk": sec.call(g["sapka_renk"]),
		"ceket": sec.call(g["ceket_renk"]) if d < float(g["ceket"]) else "",
		"yelek": sec.call(g["yelek_renk"]) if d >= float(g["ceket"]) and d < float(g["ceket"]) + float(g["yelek"]) else "",
		"gomlek": sec.call(g["gomlek"]), "pantolon": sec.call(g["pantolon"]), "ayakkabi": sec.call(g["ayakkabi"]),
	}

# Kadın kılığı: mahallenin giysi renkleri; varlıklı semtte manto ve flapper, işçi mahallesinde bluz-etek ağır basar.
const KADIN_TIP := {   # [flapper, manto, gündüz] olasılığı; kalanı bluz-etek
	"goldcoast": [0.4, 0.35, 0.25], "hilltop": [0.12, 0.35, 0.45], "downtown": [0.18, 0.2, 0.42],
	"flats": [0.0, 0.05, 0.25], "docks": [0.0, 0.08, 0.2], "stockyards": [0.0, 0.05, 0.2], "bridgeport": [0.02, 0.08, 0.3], "pilsen": [0.02, 0.1, 0.35],
}
const KADIN_TIP_VARSAYILAN := [0.07, 0.12, 0.45]

static func kadin_kilik(id: String) -> Dictionary:
	var renkler: Array = al(id)["giysi"]
	var o: Array = KADIN_TIP.get(id, KADIN_TIP_VARSAYILAN)
	var zengin: bool = id in ["goldcoast", "hilltop", "downtown"]
	var sec := func(l: Array) -> String: return l[randi() % l.size()]
	var s := randf()
	var tip := "calisan"
	var manto := ""
	if s < float(o[0]):
		tip = "flapper"
	elif s < float(o[0]) + float(o[1]):
		manto = sec.call(renkler)
	elif s < float(o[0]) + float(o[1]) + float(o[2]):
		tip = "gunduz"
	var sapka := ""
	if tip == "flapper":
		sapka = "tuy" if randf() < 0.8 else ""
	elif randf() < (0.75 if zengin else 0.3):
		sapka = "cloche"
	var ana: String = sec.call(renkler)
	return {
		"tip": tip, "manto": manto, "sapka": sapka, "sapka_renk": sec.call(renkler),
		"renk": sec.call(["d6d0c0", "c9bfa6", "b8ad98", "a8b8d0"]) if tip == "calisan" else ana,
		"etek": sec.call(["3c291d", "2b2a2d", "202c4c", "4a4440", "55483a"]) if tip == "calisan" or manto == "" else sec.call(["2b2a2d", "3c291d"]),
		"sac": "topuz" if tip == "calisan" and randf() < 0.6 else "kut",
		"kolye": tip == "flapper" or (zengin and randf() < 0.2),
		"ayakkabi": sec.call(["151214", "3d2112", "5a3a20"]),
	}

static func al(id: String) -> Dictionary:
	var s: Dictionary = VARSAYILAN.duplicate()
	if STIL.has(id):
		s.merge(STIL[id], true)
	return s
