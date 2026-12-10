extends RefCounted
# Çalışma odası özeti: oyun durumundan, menüdeki odayı dolduracak küçük bir sözlük üretir.
# Kayıt dosyasının meta bloğuna ("oda") yazılır; menü tüm kaydı yüklemeden odayı kurabilir.
#
# Alanlar: para (temiz+kirli), silah (["kisa"|"uzun"|"yakin"...], en çok 8), ozel (özel/parçalı silah sayısı),
#          adam, arama, mahalle, hasta, stres, nesil, saat (0..24),
#          dusman (Kara Defter: [{ad, neden, agirlik, renk}], en ağırı önde)

const Silahlik := preload("res://scripts/core/silahlik.gd")

static func varsayilan() -> Dictionary:
	return {"para": 350, "silah": [], "ozel": 0, "adam": 0, "arama": 0, "mahalle": 0, "hasta": false, "stres": 10, "nesil": 1, "saat": 23.0, "dusman": [], "mob": {}}

static func uret(o: Node) -> Dictionary:
	var silah: Array = []
	var ozel := 0
	for w in o.sil.get("liste", []):
		var tip: String = w["tip"]
		if tip == "yumruk" or not Silahlik.KATALOG.has(tip):
			continue
		var tur: String = Silahlik.KATALOG[tip]["tur"]
		silah.append("uzun" if tur in ["pompali", "otomatik", "tufek"] else "kisa" if tur == "tabanca" else "yakin")
		if str(w.get("ad", "")) != "" or not (w.get("mod", {}) as Dictionary).is_empty():
			ozel += 1
	var mahalle := 0
	for id in o.bolge:
		if o.hakim_of(id) == "oyuncu":
			mahalle += 1
	var kayitlar: Array = o.kara["liste"].duplicate()
	kayitlar.sort_custom(func(a, b): return a["agirlik"] * 100.0 + a["kin"] > b["agirlik"] * 100.0 + b["kin"])
	var dusman: Array = []
	for k in kayitlar:
		var u: Dictionary = o.uye(k["hedef"])
		if u.is_empty() or u["durum"] != "aktif":
			continue
		dusman.append({"ad": u["ad"], "neden": k["neden"], "agirlik": k["agirlik"], "renk": (o.FAK[u["fak"]]["renk"] as Color).to_html(false)})
	return {"dusman": dusman, "para": int(o.temiz + o.kirli), "silah": silah.slice(0, 8), "ozel": ozel, "adam": o.adamlar.size(), "arama": int(o.arama),
		"mahalle": mahalle, "hasta": o.kis_k.hasta_mi(), "stres": int(o.kis.get("stres", 0)), "nesil": int(o.aile.get("nesil", 1)),
		"saat": float(o.t % 1440) / 60.0, "mob": o.oda_mob.duplicate()}

# Para yığını kademesi (0..9): logaritmik, yani küçük paralar da görünür.
static func para_kademe(p: int) -> int:
	if p < 50:
		return 0
	return clampi(int(log(float(p) / 100.0 + 1.0) / log(2.2)), 1, 9)
