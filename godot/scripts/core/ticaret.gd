extends RefCounted
# Ticaret: mahalleden mahalleye mal alım satımı, depo, kendi rafını doldurma ve dükkân zinciri.
# Ucuz olduğu yerden al, taşı, pahalı olduğu yerde sat ya da kendi dükkânına koy.
# Durum oyun.tic içinde (kayıtla saklanır):
#   yuk {mal: adet}, depo {mal: adet}, maliyet {mal: ortalama alış}, dalga {mal: günlük fiyat oynaması},
#   etki {"mahalle|mal": alım satımın fiyata etkisi}, gorulen {"mahalle|mal": [fiyat, gün]}, kar, sevkiyatci

const MALLAR := {
	"sebze": {"ad": "Sebze-meyve", "taban": 2.0, "bozulma": 0.12},
	"erzak": {"ad": "Erzak", "taban": 3.0, "bozulma": 0.0},
	"kahve": {"ad": "Kahve-şeker", "taban": 4.0, "bozulma": 0.0},
	"hirdavat": {"ad": "Hırdavat", "taban": 5.0, "bozulma": 0.0},
	"kumas": {"ad": "Kumaş", "taban": 6.0, "bozulma": 0.0},
	"tutun": {"ad": "Tütün", "taban": 7.0, "bozulma": 0.0},
}
# Mahalle çarpanları: 1'in altı malın geldiği yer (ucuz), üstü talebin olduğu yer (pahalı).
const YER := {
	"docks": {"kahve": 0.65, "tutun": 0.7, "sebze": 1.2},
	"stockyards": {"erzak": 0.65, "kumas": 1.2, "kahve": 1.2},
	"flats": {"hirdavat": 0.65, "sebze": 1.25, "tutun": 1.15},
	"bridgeport": {"sebze": 0.65, "hirdavat": 1.15},
	"pilsen": {"sebze": 0.75, "erzak": 0.8, "tutun": 1.2},
	"eastside": {"kumas": 0.65, "hirdavat": 1.25},
	"littleitaly": {"sebze": 0.8, "kumas": 0.85, "kahve": 1.25},
	"chinatown": {"kahve": 0.8, "erzak": 0.85, "hirdavat": 1.2},
	"southside": {"sebze": 1.15, "erzak": 1.15, "hirdavat": 1.1},
	"downtown": {"kahve": 1.4, "tutun": 1.35, "erzak": 1.25},
	"hilltop": {"tutun": 1.45, "kumas": 1.35, "kahve": 1.3},
	"goldcoast": {"tutun": 1.5, "kumas": 1.45, "sebze": 1.35},
}
const MAKAS := 0.92            # satarken fiyatın bu kadarı alınır
const ETKI_BIRIM := 0.025      # her birim alım/satım o mahallede fiyatı bu kadar oynatır
const EL_KAPASITE := 12
const ARABA_KAPASITE := {"ford": 40, "buick": 55, "packard": 70}
const EV_DEPO := 40
const DEPO_BINA := 100
const SEVK_UCRET := 10         # haftalık
# Zincir: aynı malı satan dükkân sayısı -> [en az dükkân, gelir çarpanı eki, hazır mal alımında indirim]
const ZINCIR := [[5, 0.25, 0.15], [3, 0.15, 0.10], [2, 0.08, 0.05]]

var o: Node
var rng: RandomNumberGenerator

func _init(oyun: Node) -> void:
	o = oyun
	rng = oyun.rng

static func yeni() -> Dictionary:
	return {"yuk": {}, "depo": {}, "maliyet": {}, "dalga": {}, "etki": {}, "gorulen": {}, "kar": 0.0, "sevkiyatci": false, "sevk_gun": 0}

func _d() -> Dictionary:
	return o.tic

func _gun() -> int:
	return o.t / o.DAY

# ---------- fiyat ----------
func carpan_yer(bolge: String, mal: String) -> float:
	return float(YER.get(bolge, {}).get(mal, 1.0))

func fiyat(bolge: String, mal: String) -> float:
	var T: Dictionary = _d()
	var f: float = MALLAR[mal]["taban"] * carpan_yer(bolge, mal) * float(T["dalga"].get(mal, 1.0))
	f *= clampf(1.0 + float(T["etki"].get(bolge + "|" + mal, 0.0)), 0.6, 1.6)
	return snappedf(f, 0.1)

func satis_fiyat(bolge: String, mal: String) -> float:
	return snappedf(fiyat(bolge, mal) * MAKAS, 0.1)

# Oyuncu bir mahallenin fiyatlarını gördüğünde deftere yazılır (başka yerdeyken eski fiyatı gösterir).
func gor(bolge: String) -> void:
	for m in MALLAR:
		_d()["gorulen"][bolge + "|" + m] = [fiyat(bolge, m), _gun()]

# Defterdeki en iyi satış yeri: [mahalle, fiyat, kaç gün önce]; yoksa boş.
func en_iyi_satis(mal: String) -> Array:
	var en: Array = []
	for k in _d()["gorulen"]:
		var p: PackedStringArray = String(k).split("|")
		if p[1] != mal:
			continue
		var g: Array = _d()["gorulen"][k]
		var s: float = snappedf(float(g[0]) * MAKAS, 0.1)
		if en.is_empty() or s > en[1]:
			en = [p[0], s, _gun() - int(g[1])]
	return en

# ---------- yük ve depo ----------
func adet(yer: String, mal: String) -> int:
	return int(_d()[yer].get(mal, 0))

func toplam(yer: String) -> int:
	var n := 0
	for m in _d()[yer]:
		n += int(_d()[yer][m])
	return n

func kapasite() -> int:
	var tip: String = o.arac.get("tip", "")
	if tip != "" and o.arac_k.surulur():
		return int(ARABA_KAPASITE.get(tip, 40))
	return EL_KAPASITE

func depo_kapasite() -> int:
	var n := EV_DEPO
	for i in o.isy:
		if o.isy[i]["sahip"] and o.isy[i]["tur"] == "depo":
			n += DEPO_BINA
	return n

# Depoya evden ya da kendi depo binandan ulaşılır.
func depo_basinda() -> bool:
	var i: int = o.ic_mekan
	if i < 0:
		return false
	return i == o._ev or (o.isy.has(i) and o.isy[i]["sahip"] and o.isy[i]["tur"] == "depo")

func _koy(yer: String, mal: String, n: int) -> void:
	var s: int = adet(yer, mal) + n
	if s <= 0:
		_d()[yer].erase(mal)
	else:
		_d()[yer][mal] = s

func al(bolge: String, mal: String, n: int) -> Dictionary:
	n = mini(n, kapasite() - toplam("yuk"))
	if n <= 0:
		return o.hata("Daha fazla taşıyamazsın (%d/%d)." % [toplam("yuk"), kapasite()])
	var birim := fiyat(bolge, mal)
	var bedel := ceilf(birim * n)
	if not o.harcama(bedel, "temiz", "Mal alımı"):
		return o.hata("Temiz para yetmiyor (%s)." % o.para(bedel))
	var eldeki: int = adet("yuk", mal) + adet("depo", mal)
	var T: Dictionary = _d()
	T["maliyet"][mal] = (float(T["maliyet"].get(mal, 0.0)) * eldeki + bedel) / float(eldeki + n)
	_koy("yuk", mal, n)
	_oynat(bolge, mal, n)
	gor(bolge)
	o.degisti.emit()
	return o.tamam("%d %s aldın (%s)." % [n, MALLAR[mal]["ad"], o.para(bedel)])

func sat(bolge: String, mal: String, n: int) -> Dictionary:
	n = mini(n, adet("yuk", mal))
	if n <= 0:
		return o.hata("Üstünde bu maldan yok.")
	var gelir := floorf(satis_fiyat(bolge, mal) * n)
	var kar: float = gelir - float(_d()["maliyet"].get(mal, 0.0)) * n
	_koy("yuk", mal, -n)
	o.kal("Mal satışı")
	o.temiz += gelir
	o.akl["yasal"] += maxf(0.0, kar)   # yalnızca kâr yasal kazanç sayılır (al-sat döngüsüyle şişmesin)
	_d()["kar"] = float(_d()["kar"]) + kar
	_oynat(bolge, mal, -n)
	gor(bolge)
	o.degisti.emit()
	return o.tamam("%d %s sattın: %s (%s %s)." % [n, MALLAR[mal]["ad"], o.para(gelir), "kâr" if kar >= 0.0 else "zarar", o.para(absf(kar))])

func _oynat(bolge: String, mal: String, n: int) -> void:
	var k := bolge + "|" + mal
	_d()["etki"][k] = float(_d()["etki"].get(k, 0.0)) + ETKI_BIRIM * n

func aktar(mal: String, n: int, depoya: bool) -> Dictionary:
	if not depo_basinda():
		return o.hata("Depona ulaşmak için evde ya da depo binanda olmalısın.")
	var kaynak := "yuk" if depoya else "depo"
	var hedef := "depo" if depoya else "yuk"
	var bos: int = (depo_kapasite() if depoya else kapasite()) - toplam(hedef)
	n = mini(mini(n, adet(kaynak, mal)), bos)
	if n <= 0:
		return o.hata("Taşınacak mal ya da boş yer yok.")
	_koy(kaynak, mal, -n)
	_koy(hedef, mal, n)
	o.degisti.emit()
	return o.tamam()

# ---------- dükkân ----------
# Bu işyeri hangi malı satar; boş dize: mal tüccarlığına konu değil.
func mal_turu(i: int) -> String:
	if not o.isy.has(i):
		return ""
	var ad: String = String(o.harita.yerler[i]["ad"]).to_lower()
	for kv in [["produce", "sebze"], ["pushcart", "sebze"], ["tailor", "kumas"], ["dry goods", "kumas"], ["cobbler", "kumas"], ["shoe", "kumas"],
			["hardware", "hirdavat"], ["smith", "hirdavat"], ["tobacco", "tutun"], ["cigar", "tutun"], ["coffee", "kahve"], ["bake", "erzak"], ["grocer", "erzak"], ["butcher", "erzak"]]:
		if ad.contains(kv[0]):
			return kv[1]
	return {"esnaf": "erzak", "eglence": "kahve", "luks": "tutun", "atolye": "hirdavat"}.get(o.isy[i]["tur"], "")

# Boş rafı (0..100) doldurmak için gereken birim. Hazır toptancıdan almanın bedeliyle aynı ölçekte.
func raf_birim(i: int) -> int:
	var m := mal_turu(i)
	if m == "":
		return 0
	return maxi(2, int(ceil(o.haftalik(i) * 0.8 / float(MALLAR[m]["taban"]))))

func rafa_koy(i: int, yer: String = "yuk") -> Dictionary:
	var m := mal_turu(i)
	if m == "" or not o.isy[i]["sahip"]:
		return o.hata("Bu işyerine mal koyamazsın.")
	var tam := raf_birim(i)
	var stok: float = o.isy[i].get("stok", 100.0)
	var gerek := int(ceil(tam * (100.0 - stok) / 100.0))
	var n := mini(gerek, adet(yer, m))
	if gerek <= 0:
		return o.hata("Raflar zaten dolu.")
	if n <= 0:
		return o.hata("%s kalmadı." % MALLAR[m]["ad"])
	_koy(yer, m, -n)
	o.isy[i]["stok"] = minf(100.0, stok + 100.0 * n / tam)
	o.degisti.emit()
	return o.tamam("%d %s rafa kondu." % [n, MALLAR[m]["ad"]])

# ---------- zincir ----------
func zincir_sayi(mal: String) -> int:
	if mal == "":
		return 0
	var n := 0
	for i in o.isy:
		if o.isy[i]["sahip"] and mal_turu(i) == mal:
			n += 1
	return n

func _kademe(i: int) -> Array:
	var n := zincir_sayi(mal_turu(i))
	for z in ZINCIR:
		if n >= z[0]:
			return z
	return [0, 0.0, 0.0]

func gelir_carpan(i: int) -> float:
	return 1.0 + float(_kademe(i)[1])

func indirim(i: int) -> float:
	return float(_kademe(i)[2])

func dukkan_sayi() -> int:
	var n := 0
	for i in o.isy:
		if o.isy[i]["sahip"] and mal_turu(i) != "":
			n += 1
	return n

# ---------- sevkiyatçı: depodan dükkânlara kendisi taşır ----------
func sevkiyatci_ayarla() -> Dictionary:
	var T: Dictionary = _d()
	if T["sevkiyatci"]:
		T["sevkiyatci"] = false
		o.degisti.emit()
		return o.tamam("Sevkiyatçıyı yolladın.")
	if dukkan_sayi() < 2:
		return o.hata("Sevkiyatçı en az iki dükkânı olana yarar.")
	if not o.harcama(SEVK_UCRET, "temiz", "Sevkiyatçı"):
		return o.hata("İlk haftalık %s lazım." % o.para(SEVK_UCRET))
	T["sevkiyatci"] = true
	T["sevk_gun"] = _gun()
	o.degisti.emit()
	return o.tamam("Sevkiyatçı tutuldu: depondaki malı boşalan raflara taşıyacak.")

# ---------- günlük ----------
func gun() -> void:
	var T: Dictionary = _d()
	for m in MALLAR:   # fiyat yavaşça oynar, ortalamaya döner
		var v: float = T["dalga"].get(m, 1.0)
		T["dalga"][m] = clampf(v + (1.0 - v) * 0.15 + rng.randf_range(-0.07, 0.07), 0.75, 1.3)
	for k in T["etki"].keys():
		T["etki"][k] = float(T["etki"][k]) * 0.75
		if absf(T["etki"][k]) < 0.01:
			T["etki"].erase(k)
	for yer in ["yuk", "depo"]:
		for m in T[yer].keys():
			var b: float = MALLAR[m]["bozulma"]
			if b > 0.0:
				var n := int(ceil(int(T[yer][m]) * b))
				_koy(yer, m, -n)
				o.kayit("%d %s %s çürüdü." % [n, MALLAR[m]["ad"], "üstünde" if yer == "yuk" else "depoda"], "warn")
	if not T["sevkiyatci"]:
		return
	if _gun() - int(T["sevk_gun"]) >= 7:
		T["sevk_gun"] = _gun()
		if not o.harcama(SEVK_UCRET, "temiz", "Sevkiyatçı"):
			T["sevkiyatci"] = false
			o.kayit("Sevkiyatçının parasını veremedin; gitti.", "bad")
			return
	for i in o.isy:
		if o.isy[i]["sahip"] and float(o.isy[i].get("stok", 100.0)) < 50.0 and adet("depo", mal_turu(i)) > 0:
			rafa_koy(i, "depo")
