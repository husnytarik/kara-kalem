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
const MAKAS := 0.92            # defterdeki tahmini satış çarpanı (gerçek fiyat alıcıya ve güvene bağlı)
const IKRAM := 25              # bir dükkânla tanışmanın bedeli
const GUVEN_MAX := 100.0
const HAT_MIN_GUVEN := 25.0    # tedarikçiyle hat kurmak için gereken güven
const KAMYONET_FIYAT := 1200
const KAMYONET_KAP := 70
const HAT_MAX := 3
const HAT_MAAS := 8            # günlük şoför/adam masrafı
const HAT_YAKIT := 5           # günlük yakıt (mesafeyle artar)
const ADAM_YUK := 6            # yanındaki her boştaki adam taşıma kapasitesini bu kadar artırır (en çok 3 adam)
# Hangi dükkân türü hangi malı alır (kendi sattığı malı almaz).
const TALEP := {
	"esnaf": ["erzak", "sebze", "kahve", "hirdavat", "tutun"],
	"eglence": ["kahve", "tutun", "erzak", "sebze"],
	"luks": ["tutun", "kumas", "kahve", "erzak"],
	"atolye": ["hirdavat", "kumas", "erzak"],
}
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
	return {"yuk": {}, "depo": {}, "maliyet": {}, "dalga": {}, "etki": {}, "gorulen": {}, "kar": 0.0, "sevkiyatci": false, "sevk_gun": 0,
		"tanis": {}, "gunluk": {}, "hatlar": []}

func _d() -> Dictionary:
	var T: Dictionary = o.tic
	for k in ["tanis", "gunluk"]:   # eski kayıtlar
		if not T.has(k):
			T[k] = {}
	if not T.has("hatlar"):
		T["hatlar"] = []
	return T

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
	var taban := EL_KAPASITE
	if tip != "" and o.arac_k.surulur():
		taban = int(ARABA_KAPASITE.get(tip, 40))
	return taban + ADAM_YUK * mini(3, o.bos_adamlar().size())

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

# ---------- tanışma, tedarikçi ve alıcı dükkânlar ----------
# Mal artık yalnızca dükkânlarda alınır/satılır: önce içeri girip tanışmak gerekir.
func _bolge(i: int) -> String:
	return String(o.harita.yerler[i]["bolge"])

func ticaret_dukkani(i: int) -> bool:
	return o.isy.has(i) and not o.isy[i].get("bos", false) and not o.isy[i]["sahip"] and mal_turu(i) != ""

func tanis_var(i: int) -> bool:
	return _d()["tanis"].has(str(i))

func guven(i: int) -> float:
	return float(_d()["tanis"].get(str(i), {}).get("guven", 0.0))

func _guven_ekle(i: int, d: float) -> void:
	var k := str(i)
	if _d()["tanis"].has(k):
		_d()["tanis"][k]["guven"] = clampf(guven(i) + d, 0.0, GUVEN_MAX)
		_d()["tanis"][k]["son"] = _gun()

func tanis_ol(i: int) -> Dictionary:
	if not ticaret_dukkani(i):
		return o.hata("Burayla ticaret yapılmaz.")
	if tanis_var(i):
		return o.hata("Zaten tanışıyorsunuz.")
	if not o.harcama(IKRAM, "temiz", "Tanışma ikramı"):
		return o.hata("İkram için %s lazım." % o.para(IKRAM))
	_d()["tanis"][str(i)] = {"guven": 10.0, "son": _gun()}
	o.degisti.emit()
	return o.tamam("%s sahibiyle tanıştın. Güveni kazandıkça daha çok mal ve daha iyi fiyat verir." % o.harita.yerler[i]["ad"])

# Dükkânın o günkü stok/talep kotası (gün değişince yenilenir).
func _gunluk(i: int) -> Dictionary:
	var G: Dictionary = _d()["gunluk"]
	var k := str(i)
	if not G.has(k) or int(G[k]["g"]) != _gun():
		var gv := guven(i)
		var tur: String = o.isy[i]["tur"]
		G[k] = {"g": _gun(), "stok": mini(40, 8 + int(gv / 4.0)), "talep": mini(16, 4 + int(gv / 8.0) + (3 if tur == "luks" else 0)), "satilan": 0}
	return G[k]

func stok(i: int) -> int:
	return int(_gunluk(i)["stok"])

func talep_kalan(i: int) -> int:
	return int(_gunluk(i)["talep"]) - int(_gunluk(i)["satilan"])

func alici_mi(i: int, mal: String) -> bool:
	if not ticaret_dukkani(i) or mal_turu(i) == mal:
		return false
	return mal in TALEP.get(o.isy[i]["tur"], [])

# Tedarikçiden alış: mahalle fiyatı artı aracı payı, güvenle düşer.
func alis_fiyat(i: int) -> float:
	var m := mal_turu(i)
	return snappedf(fiyat(_bolge(i), m) * (1.08 - guven(i) * 0.0012), 0.1)

# Alıcının ödeyeceği: mahalle fiyatı, güvene göre %85..100, o gün çok satıldıkça düşer.
func alici_fiyat(i: int, mal: String) -> float:
	var doy: float = 1.0 - 0.03 * float(_gunluk(i)["satilan"])
	return snappedf(fiyat(_bolge(i), mal) * (0.85 + minf(0.15, guven(i) * 0.0015)) * maxf(0.7, doy), 0.1)

func dukkandan_al(i: int, n: int) -> Dictionary:
	if not ticaret_dukkani(i) or not tanis_var(i):
		return o.hata("Önce bu dükkânla tanışmalısın.")
	var mal := mal_turu(i)
	var gv := guven(i)
	n = mini(n, mini(stok(i), kapasite() - toplam("yuk")))
	if gv < 20.0:
		n = mini(n, 6)   # yabancıya az mal verilir
	if n <= 0:
		if stok(i) <= 0:
			return o.hata("Bugünlük mal bitti, yarın gel.")
		return o.hata("Daha fazla taşıyamazsın (%d/%d). Araç ya da adam gerek." % [toplam("yuk"), kapasite()])
	var bedel := ceilf(alis_fiyat(i) * n)
	if not o.harcama(bedel, "temiz", "Mal alımı"):
		return o.hata("Temiz para yetmiyor (%s)." % o.para(bedel))
	var eldeki: int = adet("yuk", mal) + adet("depo", mal)
	var T: Dictionary = _d()
	T["maliyet"][mal] = (float(T["maliyet"].get(mal, 0.0)) * eldeki + bedel) / float(eldeki + n)
	_koy("yuk", mal, n)
	_gunluk(i)["stok"] = stok(i) - n
	_guven_ekle(i, 1.5)
	o.degisti.emit()
	return o.tamam("%d %s aldın (%s)." % [n, MALLAR[mal]["ad"], o.para(bedel)])

func dukkana_sat(i: int, mal: String, n: int) -> Dictionary:
	if not alici_mi(i, mal) or not tanis_var(i):
		return o.hata("Bu dükkân senden bunu almaz ya da tanışmadınız.")
	n = mini(n, mini(adet("yuk", mal), talep_kalan(i)))
	if n <= 0:
		if adet("yuk", mal) <= 0:
			return o.hata("Üstünde bu maldan yok.")
		return o.hata("Bugünlük ihtiyaçları doldu. Başka dükkâna ya da yarına.")
	var gelir := 0.0
	var G := _gunluk(i)
	for _k in n:
		gelir += alici_fiyat(i, mal)
		G["satilan"] = int(G["satilan"]) + 1
	gelir = floorf(gelir)
	var kar: float = gelir - float(_d()["maliyet"].get(mal, 0.0)) * n
	_koy("yuk", mal, -n)
	o.kal("Mal satışı")
	o.temiz += gelir
	o.akl["yasal"] += maxf(0.0, kar)   # yalnızca kâr yasal kazanç sayılır
	_d()["kar"] = float(_d()["kar"]) + kar
	_guven_ekle(i, 1.5)
	o.degisti.emit()
	return o.tamam("%d %s sattın: %s (%s %s)." % [n, MALLAR[mal]["ad"], o.para(gelir), "kâr" if kar >= 0.0 else "zarar", o.para(absf(kar))])

# Tanıdığın alıcılar: [[dükkân, fiyat, kalan talep]] fiyata göre sıralı.
func alicilar(mal: String, bolge: String = "") -> Array:
	var r: Array = []
	for i in o.isy:
		if alici_mi(i, mal) and tanis_var(i) and (bolge == "" or _bolge(i) == bolge):
			r.append([i, alici_fiyat(i, mal), talep_kalan(i)])
	r.sort_custom(func(a, b): return a[1] > b[1])
	return r

# ---------- dağıtım hattı: kamyonet + adam, tedarikçiden hedef mahalledeki alıcılara ----------
func hat_kur(kaynak: int, hedef: String) -> Dictionary:
	var T: Dictionary = _d()
	if not ticaret_dukkani(kaynak) or not tanis_var(kaynak) or guven(kaynak) < HAT_MIN_GUVEN:
		return o.hata("Hat için tedarikçinin güveni (%d) lazım." % int(HAT_MIN_GUVEN))
	if T["hatlar"].size() >= HAT_MAX:
		return o.hata("En çok %d hat işletebilirsin." % HAT_MAX)
	if alicilar_hedef(mal_turu(kaynak), hedef).is_empty():
		return o.hata("O mahallede bu malı alan tanıdığın dükkân yok.")
	var bos: Array = o.bos_adamlar()
	if bos.is_empty():
		return o.hata("Hatta bir adam lazım ve boşta adamın yok.")
	if not o.harcama(KAMYONET_FIYAT, "temiz", "Kamyonet"):
		return o.hata("Kamyonet için %s lazım." % o.para(KAMYONET_FIYAT))
	var a: Dictionary = bos[0]
	for x in bos:
		if o.beceri(x) < o.beceri(a):
			a = x   # en az işe yarayan adamı şoför yap
	a["gorev"] = "ticaret"
	T["hatlar"].append({"kaynak": kaynak, "hedef": hedef, "adam": a["id"], "toplam": 0.0, "son": "Henüz sefer yok."})
	o.degisti.emit()
	return o.tamam("Hat kuruldu: %s → %s (şoför %s)." % [o.harita.yerler[kaynak]["ad"], o.harita.bolgeler[hedef]["ad"], a["ad"]])

func alicilar_hedef(mal: String, bolge: String) -> Array:
	return alicilar(mal, bolge)

func hat_kapat(n: int) -> Dictionary:
	var H: Array = _d()["hatlar"]
	if n < 0 or n >= H.size():
		return o.hata("Hat yok.")
	var a: Dictionary = o.adam_bul(int(H[n]["adam"]))
	if not a.is_empty():
		a["gorev"] = ""
	H.remove_at(n)
	o.temiz += KAMYONET_FIYAT * 0.5
	o.degisti.emit()
	return o.tamam("Hat kapatıldı; kamyonet satıldı (%s)." % o.para(KAMYONET_FIYAT * 0.5))

func _hat_gun() -> void:
	var H: Array = _d()["hatlar"]
	for n in range(H.size() - 1, -1, -1):
		var h: Dictionary = H[n]
		var src := int(h["kaynak"])
		var mal := mal_turu(src)
		var ad: String = o.harita.yerler[src]["ad"]
		if o.adam_bul(int(h["adam"])).is_empty() or not ticaret_dukkani(src):
			h["son"] = "Hat çalışmıyor (adam ya da dükkân yok)."
			if o.adam_bul(int(h["adam"])).is_empty():
				H.remove_at(n)
			continue
		var masraf: float = (HAT_MAAS + HAT_YAKIT * (1.0 + o.harita.merkez(_bolge(src)).distance_to(o.harita.merkez(h["hedef"])) / 1500.0)) * (1.0 - o.buro_k.hat_indirim())
		if not o.harcama(masraf, "temiz", "Dağıtım hattı masrafı"):
			h["son"] = "Masraf için para yok, sefer yapılamadı."
			continue
		var yuk: int = mini(KAMYONET_KAP, stok(src))
		var cep: float = o.temiz
		while yuk > 0 and ceilf(alis_fiyat(src) * yuk) > cep:
			yuk -= 1
		if yuk <= 0:
			h["son"] = "Tedarikçide mal ya da paran yok."
			continue
		var bedel := ceilf(alis_fiyat(src) * yuk)
		o.harcama(bedel, "temiz", "Hat mal alımı")
		_gunluk(src)["stok"] = stok(src) - yuk
		var kayip := 0
		if rng.randf() < 0.06:
			kayip = int(yuk * 0.2)
			yuk -= kayip
		var gelir := 0.0
		var kalan := yuk
		for al_ in alicilar(mal, h["hedef"]):
			var b: int = mini(kalan, int(al_[2]))
			var G := _gunluk(int(al_[0]))
			for _k in b:
				gelir += alici_fiyat(int(al_[0]), mal)
				G["satilan"] = int(G["satilan"]) + 1
			kalan -= b
			if b > 0:
				_guven_ekle(int(al_[0]), 0.5)
		gelir = floorf(gelir)
		var elde := yuk - kalan
		if kalan > 0:
			gelir += floorf(alis_fiyat(src) * 0.5 * kalan)   # satılmayanı ucuza elden çıkarır
		o.temiz += gelir
		var kar: float = gelir - bedel - masraf
		o.akl["yasal"] += maxf(0.0, kar)
		_d()["kar"] = float(_d()["kar"]) + kar
		h["toplam"] = float(h["toplam"]) + kar
		_guven_ekle(src, 1.0)
		h["son"] = "%d %s taşıdı, %d'i satıldı: %s %s%s" % [yuk + kayip, MALLAR[mal]["ad"], elde, "kâr" if kar >= 0.0 else "zarar", o.para(absf(kar)), (" · %d birim yolda kayboldu" % kayip) if kayip > 0 else ""]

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
	for k in T["tanis"]:   # uzun süre uğramazsan güven yavaşça eriyor
		if _gun() - int(T["tanis"][k]["son"]) > 10:
			T["tanis"][k]["guven"] = maxf(0.0, float(T["tanis"][k]["guven"]) - 0.5)
	_hat_gun()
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
