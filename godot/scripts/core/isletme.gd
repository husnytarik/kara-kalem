extends RefCounted
# Satın alınan işletmelerin işleyişi: itibar, fiyat, personel, olaylar, sızma (ajan) ve muhbirlik.
# Durum oyun.isy[i] içinde tutulur (kayıtla birlikte saklanır):
#   itibar (0-100), fiyat (0 ucuz, 1 normal, 2 pahalı), personel [{pid, ad, rol, beceri, sadakat, supheli, ajan, fak_bilinen, sab}],
#   olay {tur, ad, bitis(gün), carpan}
# Muhbirlik: oyun.muhbir[aile] = 0..3 (bilgi kalitesi, aylık gider).

const ROL := {"esnaf": "Tezgâhtar", "eglence": "Aşçı / Barmen", "luks": "Şef", "atolye": "Usta", "depo": "Depo şefi", "konut": "Kapıcı"}
# Türe göre roller: [ad, etki]. Etki: kalite (ürün/hizmet), itibar (müşteri), guvenlik (kapı, baskın), hesap (kasa, kaçak)
const ROLLER := {
	"esnaf": [["Tezgâhtar", "kalite"], ["Kasiyer", "hesap"], ["Çırak", "kalite"]],
	"eglence": [["Barmen", "kalite"], ["Aşçı", "kalite"], ["Garson", "itibar"], ["Fedai", "guvenlik"], ["Piyanist", "itibar"]],
	"luks": [["Şef", "kalite"], ["Garson", "itibar"], ["Kapı görevlisi", "guvenlik"], ["Muhasebeci", "hesap"], ["Müzisyen", "itibar"]],
	"atolye": [["Usta", "kalite"], ["Kalfa", "kalite"], ["Çırak", "kalite"], ["Muhasebeci", "hesap"]],
	"depo": [["Depo şefi", "kalite"], ["Hamal", "kalite"], ["Gece bekçisi", "guvenlik"], ["Şoför", "hesap"]],
	"konut": [["Kapıcı", "guvenlik"], ["Temizlikçi", "itibar"]],
}
const ETKI_AD := {"kalite": "iş kalitesi", "itibar": "müşteri", "guvenlik": "güvenlik", "hesap": "kasa"}
const PMAX := {"esnaf": 2, "eglence": 4, "luks": 5, "atolye": 4, "depo": 3, "konut": 2}
const OZ := {
	"caliskan": {"ad": "Çalışkan", "ac": "Beceri +10", "iyi": true},
	"durust": {"ad": "Dürüst", "ac": "Kasaya el sürmez", "iyi": true},
	"guler": {"ad": "Güler yüzlü", "ac": "Müşteri sever", "iyi": true},
	"sert": {"ad": "Sert", "ac": "Kapıda iyi, kavgacı", "iyi": true},
	"sadik": {"ad": "Sadık", "ac": "Sadakati zor düşer", "iyi": true},
	"sessiz": {"ad": "Ağzı sıkı", "ac": "Gizli işe uygun", "iyi": true},
	"hirsli": {"ad": "Hırslı", "ac": "Zam ve terfi ister", "iyi": false},
	"eli_uzun": {"ad": "Eli uzun", "ac": "Fırsat buldukça çalar", "iyi": false},
	"ayyas": {"ad": "Ayyaş", "ac": "İşe sarhoş gelir", "iyi": false},
	"geveze": {"ad": "Geveze", "ac": "Ağzından laf kaçırır", "iyi": false},
	"tembel": {"ad": "Tembel", "ac": "Beceri −12", "iyi": false},
}
const AILE := ["bekâr", "evli", "evli, 2 çocuk", "evli, 4 çocuk", "dul, bir çocuk", "annesine bakıyor", "yeni gelmiş göçmen"]
const TALEP_SURE := 3            # gün; cevap verilmezse varsayılan (kötü) sonuç
const YEMEK := ["eglence", "luks", "esnaf"]
const FIYAT_AD := ["Ucuz", "Normal", "Pahalı"]
const FIYAT_CARPAN := [0.8, 1.0, 1.25]
const FIYAT_ITIBAR := [6.0, 0.0, -10.0]
const PERSONEL_MAX := 2       # eski kayıtlar ve test için taban
const MUHBIR_GIDER := 120
const MUHBIR_KURULUM := 200
const STOK_GUN := 7.0          # günlük mal tüketimi (100 dolu raf ~2 hafta)
const IHMAL_GUN := 7           # bu kadar gün uğramazsan personel gevşer, çalar
const USTA_SADAKAT := 65       # siparişi emanet edebileceğin personel

var o: Node
var rng: RandomNumberGenerator

func _init(oyun: Node) -> void:
	o = oyun
	rng = oyun.rng

# ---------- durum ----------
func baslat(i: int) -> void:
	var r: Dictionary = o.isy[i]
	r["itibar"] = 50.0
	r["fiyat"] = 1
	r["personel"] = []
	r["olay"] = {}
	r["stok"] = 100.0
	r["ugrama"] = _gun()
	r["oto_mal"] = false
	r["hafta_son"] = _gun()
	r["adaylar"] = []

# ---------- raf ve uğrama ----------
func ugra(i: int) -> void:
	var r: Dictionary = o.isy[i]
	if r["sahip"]:
		r["ugrama"] = _gun()

func ihmal_gun(r: Dictionary) -> int:
	return _gun() - int(r.get("ugrama", _gun()))

func mal_bedeli(i: int) -> int:
	return int(ceil(o.haftalik(i) * 0.8 * (100.0 - o.isy[i].get("stok", 100.0)) / 100.0 * (1.0 - o.tic_k.indirim(i))))

func mal_al(i: int, carp: float = 1.0) -> Dictionary:
	var r: Dictionary = o.isy[i]
	var b := int(ceil(mal_bedeli(i) * carp))
	if b <= 0:
		return o.hata("Raflar zaten dolu.")
	if not o.harcama(b, "temiz", "İşletme masrafı"):
		return o.hata("Mal için %s temiz para lazım." % o.para(b))
	r["stok"] = 100.0
	o.degisti.emit()
	return o.tamam("Raflar doldu (%s)." % o.para(b))

func usta(r: Dictionary) -> Dictionary:
	var m := mudur(r)
	if not m.is_empty() and int(m["sadakat"]) >= 50:
		return m
	for p in r["personel"]:
		if p["sadakat"] >= USTA_SADAKAT:
			return p
	return {}

func oto_mal_ayarla(i: int) -> Dictionary:
	var r: Dictionary = o.isy[i]
	if r.get("oto_mal", false):
		r["oto_mal"] = false
		o.degisti.emit()
		return o.tamam("Siparişi artık sen vereceksin.")
	var p := usta(r)
	if p.is_empty():
		return o.hata("Siparişi emanet edecek kadar sadık (%d+) personelin yok." % USTA_SADAKAT)
	r["oto_mal"] = true
	o.degisti.emit()
	return o.tamam("%s mal bitince sipariş verecek; %%25 pahalıya gelir." % p["ad"])

func _raf(i: int, r: Dictionary) -> void:
	if not r.has("stok"):
		r["stok"] = 100.0
		r["ugrama"] = _gun()
	var once: float = r["stok"]
	r["stok"] = maxf(0.0, once - STOK_GUN)
	if r.get("oto_mal", false):
		if usta(r).is_empty():
			r["oto_mal"] = false
		elif r["stok"] < 25.0:
			mal_al(i, 1.25)
	if once >= 30.0 and r["stok"] < 30.0:
		o.kayit("%s: raflar boşalıyor. Uğrayıp mal almazsan kasa kurur." % _ad(i), "warn")
	var ih := ihmal_gun(r)
	var sinir := IHMAL_GUN * (3 if not mudur(r).is_empty() else 1)
	if ih == sinir + 1:
		o.kayit("%s: %s uğramadın; dükkân başsız kaldı." % [_ad(i), "bir haftadır" if sinir == IHMAL_GUN else "üç haftadır (müdür bile yoruldu)"], "warn")
	if ih <= sinir:
		return
	r["itibar"] = maxf(0.0, r["itibar"] - (0.4 if not r["personel"].is_empty() else 1.5))
	for p in r["personel"]:
		if rng.randf() < 0.09 * clampf(1.2 - p["sadakat"] / 100.0, 0.1, 1.0):
			var m := mini(int(o.temiz), int(o.haftalik(i) * rng.randf_range(0.3, 0.8)))
			if m > 0:
				o.kal("İşletme masrafı · " + _ad(i))
				o.temiz -= m
				p["supheli"] = mini(100, p["supheli"] + 20)
				o.kayit("%s: sen yokken kasadan $%d eksildi." % [_ad(i), m], "bad")

func _ad(i: int) -> String:
	return o.harita.yerler[i]["ad"]

func _gun() -> int:
	return o.t / o.DAY

func rol_ad(i: int) -> String:
	return ROL[o.isy[i]["tur"]]

func yemek_mi(i: int) -> bool:
	return YEMEK.has(o.isy[i]["tur"])

func kalite(r: Dictionary) -> float:
	var ks: Array = []
	var diger := 0.0
	var dn := 0
	for p in r["personel"]:
		_p_tamamla(p)
		if p["etki"] == "kalite":
			ks.append(efektif(p))
		else:
			diger += efektif(p)
			dn += 1
	if ks.is_empty():
		return 20.0 + (0.3 * diger / dn if dn > 0 else 0.0)
	ks.sort()
	ks.reverse()
	if ks.size() == 1:
		return ks[0]
	var geri := 0.0
	for k in range(1, ks.size()):
		geri += ks[k]
	return ks[0] * 0.6 + geri / (ks.size() - 1) * 0.4

func olay_var(r: Dictionary) -> bool:
	return not r["olay"].is_empty() and _gun() < r["olay"]["bitis"]

func carpan(i: int) -> float:
	var r: Dictionary = o.isy[i]
	if not r.has("itibar"):
		return 1.0
	var m: float = (0.35 + 0.0125 * r["itibar"]) * FIYAT_CARPAN[r["fiyat"]]
	if olay_var(r):
		m *= r["olay"]["carpan"]
	m *= clampf(0.15 + r.get("stok", 100.0) / 35.0, 0.15, 1.0)
	m *= 1.0 + rol_puan(i, "hesap") / 1000.0
	return m

func gelir_yazi(i: int) -> String:
	return "%.0f%%" % (carpan(i) * 100.0)

# ---------- oyuncu eylemleri ----------
func fiyat_ayarla(i: int, f: int) -> Dictionary:
	o.isy[i]["fiyat"] = clampi(f, 0, 2)
	o.degisti.emit()
	return o.tamam()

# Eski hızlı işe alma (test ve kısayol): çırak $80, usta $250 — aday beklemeden.
func tut(i: int, usta: bool) -> Dictionary:
	var r: Dictionary = o.isy[i]
	if not r["sahip"]:
		return o.hata("Yalnızca sahip olduğun işletmede personel tutabilirsin.")
	if r["personel"].size() >= personel_max(i):
		return o.hata("Bu işletmede en fazla %d personel çalışır." % personel_max(i))
	var ucret := 250 if usta else 80
	if not o.harcama(ucret, "temiz", "İşletme masrafı"):
		return o.hata("Temiz para yetmiyor ($%d)." % ucret)
	var p := _aday(i, 55 if usta else 25)
	return _ise_koy(i, p)

func _ise_koy(i: int, p: Dictionary) -> Dictionary:
	var r: Dictionary = o.isy[i]
	o._pid += 1
	p["pid"] = o._pid
	p["bas"] = _gun()
	p["maas"] = p["ister"]
	# Rakip aileler, öfkeleri yükseldikçe sızmaya çalışır.
	var en := ""
	var en_o := 0.0
	for f in o.NPC:
		if o.ofke[f] > en_o:
			en_o = o.ofke[f]
			en = f
	if en != "" and rng.randf() < clampf(0.03 + en_o / 300.0, 0.0, 0.25) and o.t >= o.ajan_sogutma.get(en, 0):
		p["ajan"] = en
	r["personel"].append(p)
	o.kayit("%s: %s işe alındı (%s, haftalık %s)." % [_ad(i), p["ad"], p["rol"], o.para(p["maas"])], "info")
	o.degisti.emit()
	return o.tamam("%s işe alındı. Beceri %d, haftalık %s." % [p["ad"], p["beceri"], o.para(p["maas"])])

func _bul(i: int, pid: int) -> Dictionary:
	for p in o.isy[i]["personel"]:
		if p["pid"] == pid:
			return p
	return {}

func kov(i: int, pid: int) -> Dictionary:
	var p := _bul(i, pid)
	if p.is_empty():
		return o.hata("Personel bulunamadı.")
	o.isy[i]["personel"].erase(p)
	o.kayit("%s: %s kovuldu." % [_ad(i), p["ad"]], "info")
	o.degisti.emit()
	if p["ajan"] != "":
		return o.tamam("%s kapıdan çıkarıldı. Kimin adamı olduğunu ya da başka bir işte karşına çıkıp çıkmayacağını bilmiyorsun." % p["ad"])
	return o.tamam("%s kapıdan çıkarıldı." % p["ad"])

func sorustur(i: int, pid: int) -> Dictionary:
	var p := _bul(i, pid)
	if p.is_empty():
		return o.hata("Personel bulunamadı.")
	if o.adamlar.is_empty():
		return o.hata("Soruşturmayı yürütecek bir adamın yok.")
	if not o.harcama(60, "kirli", "İşletme masrafı"):
		return o.hata("Soruşturma için $60 kirli para lazım.")
	var zeka := 0
	for a in o.adamlar:
		zeka = maxi(zeka, a["zeka"])
	var seviye: int = o.muhbir.values().max() if not o.muhbir.is_empty() else 0
	var sans := 0.5 + zeka / 250.0 + seviye * 0.08
	var g: Array = p.get("gizli_oz", [])
	if not g.is_empty() and rng.randf() < sans:
		o.kayit("Soruşturma: %s %s (%s)." % [p["ad"], OZ[g[0]]["ad"].to_lower(), OZ[g[0]]["ac"].to_lower()], "warn")
		g.remove_at(0)
	if p["ajan"] != "":
		if rng.randf() < sans:
			p["supheli"] = 100
			p["fak_bilinen"] = true
			o.kayit("%s: %s'in %s adına çalıştığı ortaya çıktı!" % [_ad(i), p["ad"], o.FAK[p["ajan"]]["ad"]], "bad")
			o.degisti.emit()
			return o.tamam("Soruşturma sonuçlandı: %s, %s tarafından yerleştirilmiş. Şimdi karar senin." % [p["ad"], o.FAK[p["ajan"]]["ad"]])
		p["supheli"] = mini(100, p["supheli"] + 10)
		o.degisti.emit()
		return o.tamam("Kesin bir şey bulunamadı. Adam ustaymış ya da iz bırakmamış.")
	if rng.randf() < sans:
		p["supheli"] = 0
		o.degisti.emit()
		return o.tamam("%s temiz çıktı: kimseyle gizli bağı yok." % p["ad"])
	if rng.randf() < 0.3:
		p["supheli"] = mini(100, p["supheli"] + 20)
		o.degisti.emit()
		return o.tamam("Bulgular karışık. Hâlâ biraz şüpheli duruyor.")
	o.degisti.emit()
	return o.tamam("Soruşturmadan net bir sonuç çıkmadı.")

func infaz(i: int, pid: int) -> Dictionary:
	var p := _bul(i, pid)
	if p.is_empty():
		return o.hata("Personel bulunamadı.")
	if o.adamlar.is_empty():
		return o.hata("İşi yapacak bir adamın yok.")
	var b: Dictionary = o.bolge[o.harita.yerler[i]["bolge"]]
	var r: Dictionary = o.isy[i]
	r["personel"].erase(p)
	o.arama = minf(100.0, o.arama + 15.0)
	if p["ajan"] != "":
		var f: String = p["ajan"]
		o.ofke[f] = minf(100.0, o.ofke[f] + 12.0)
		o.ajan_sogutma[f] = o.t + 60 * o.DAY   # ağı çöktü, 60 gün yeni sızma denemesi olmaz
		b["kor"] = minf(100.0, b["kor"] + 6.0)
		b["tan"] = minf(100.0, b["tan"] + 4.0)
		for q in r["personel"]:
			q["sadakat"] = mini(100, q["sadakat"] + 10)
		o.kayit("%s: %s adına çalışan %s infaz edildi. Mahalle sesini kesti." % [_ad(i), o.FAK[f]["ad"], p["ad"]], "warn")
		o.degisti.emit()
		return o.tamam("%s infaz edildi. %s bu sızma ağını yeniden kurmak için zaman isteyecek; ama öfkeleri arttı. Arama yükseldi." % [p["ad"], o.FAK[f]["ad"]])
	b["sev"] = maxf(0.0, b["sev"] - 10.0)
	b["huzur"] = maxf(0.0, b["huzur"] - 8.0)
	b["kor"] = minf(100.0, b["kor"] + 6.0)
	for q in r["personel"]:
		q["sadakat"] = maxi(0, q["sadakat"] - 25)
	if o.adamlar.size() > 0 and rng.randf() < 0.25:
		var a: Dictionary = o.adamlar[rng.randi() % o.adamlar.size()]
		if a["gorev"] == "":
			o.adamlar.erase(a)
			o.kayit("%s bu masum kanı kaldıramadı ve ekipten ayrıldı." % a["ad"], "bad")
	o.kayit("%s: masum bir çalışanı (%s) infaz ettin. Mahalle seni sevmiyor." % [_ad(i), p["ad"]], "bad")
	o.degisti.emit()
	return o.tamam("%s'in hiçbir suçu yokmuş. Mahallede sevgin ve huzur düştü, personel korkuyor, arama arttı." % p["ad"])

# ---------- personel: kişiler ----------
func personel_max(i: int) -> int:
	var r: Dictionary = o.isy[i]
	return int(PMAX.get(r["tur"], PERSONEL_MAX)) + int(r.get("seviye", 0))

func roller(i: int) -> Array:
	return ROLLER.get(o.isy[i]["tur"], [[rol_ad(i), "kalite"]])

# Eski kayıttaki personeli yeni alanlarla tamamlar.
func _p_tamamla(p: Dictionary) -> void:
	if p.has("moral"):
		return
	var h: int = absi(hash(str(p.get("pid", 0)) + String(p.get("ad", ""))))
	p["yas"] = 20 + h % 30
	p["etki"] = "kalite"
	p["moral"] = 60.0
	p["oz"] = []
	p["gizli_oz"] = []
	p["aile"] = AILE[h % AILE.size()]
	p["borc"] = 0.0
	p["bas"] = int(p.get("bas", 0))
	p["ister"] = maxi(3, int(round(2.0 + float(p["beceri"]) / 18.0)))
	p["maas"] = p["ister"]
	p["odenmedi"] = 0
	p["izin"] = 0
	p["mudur"] = false
	p["talep"] = {}
	p["uyari"] = 0

func efektif(p: Dictionary) -> float:
	_p_tamamla(p)
	if o.t < int(p.get("izin", 0)):
		return 0.0
	var b: float = float(p["beceri"])
	var oz: Array = p["oz"]
	if "caliskan" in oz:
		b += 10.0
	if "tembel" in oz:
		b -= 12.0
	if "ayyas" in oz:
		b -= 8.0
	if p.get("talep", {}).get("tur", "") == "hastalik":
		b -= 15.0
	return clampf(b * (0.6 + 0.4 * float(p["moral"]) / 100.0), 0.0, 100.0)

# İşletmede bir etkinin en iyi uygulayıcısı (0-100); kaçak işler ve olaylar kullanır.
func rol_puan(i: int, etki: String) -> float:
	var en := 0.0
	for p in o.isy[i].get("personel", []):
		_p_tamamla(p)
		var e := efektif(p)
		if etki == "guvenlik" and "sert" in p["oz"]:
			e += 10.0
		if etki == "itibar" and "guler" in p["oz"]:
			e += 10.0
		if p["etki"] == etki:
			en = maxf(en, e)
	return en

func mudur(r: Dictionary) -> Dictionary:
	for p in r.get("personel", []):
		if p.get("mudur", false):
			return p
	return {}

func kidem(p: Dictionary) -> int:
	return _gun() - int(p.get("bas", _gun()))

func oz_bilinen(p: Dictionary) -> Array:
	return p.get("oz", []).filter(func(x): return not (x in p.get("gizli_oz", [])))

func bordro(i: int) -> int:
	var s := 0
	for p in o.isy[i].get("personel", []):
		_p_tamamla(p)
		s += int(p["maas"])
	return s

# ---------- personel: adaylar ----------
func _aday(i: int, taban: int = -1) -> Dictionary:
	var r: Dictionary = o.isy[i]
	var bid: String = o.harita.yerler[i]["bolge"]
	var rl: Array = roller(i)
	# eksik rolü önce öner
	var var_olan: Array = []
	for p in r["personel"]:
		var_olan.append(p.get("rol", ""))
	var secim: Array = rl[rng.randi() % rl.size()]
	for x in rl:
		if not (x[0] in var_olan) and rng.randf() < 0.6:
			secim = x
			break
	var beceri: int = (taban + rng.randi() % 36) if taban >= 0 else (15 + rng.randi() % 75)
	var oz: Array = []
	var anahtar: Array = OZ.keys()
	var n := 1 + (1 if rng.randf() < 0.55 else 0)
	while oz.size() < n:
		var k: String = anahtar[rng.randi() % anahtar.size()]
		if not (k in oz) and not (k == "durust" and "eli_uzun" in oz) and not (k == "eli_uzun" and "durust" in oz) and not (k == "caliskan" and "tembel" in oz) and not (k == "tembel" and "caliskan" in oz):
			oz.append(k)
	# kötü huylar çoğu zaman saklıdır; referans ipucu verir
	var gizli: Array = []
	for k in oz:
		if not OZ[k]["iyi"] and rng.randf() < 0.55:
			gizli.append(k)
	var yas := 16 + rng.randi() % 45
	var ister := maxi(3, int(round(2.0 + beceri / 18.0 + (1.0 if yas > 40 else 0.0) + (1.0 if "hirsli" in oz else 0.0))))
	var p := {"ad": o.eml_k._isim(bid), "rol": secim[0], "etki": secim[1], "beceri": beceri, "sadakat": 35 + rng.randi() % 40,
		"supheli": 0, "ajan": "", "fak_bilinen": false, "sab": 0, "yas": yas, "aile": AILE[rng.randi() % AILE.size()],
		"oz": oz, "gizli_oz": gizli, "moral": 65.0, "borc": 0.0, "ister": ister, "maas": ister, "odenmedi": 0,
		"izin": 0, "mudur": false, "talep": {}, "uyari": 0}
	p["referans"] = _referans(p)
	return p

func _referans(p: Dictionary) -> String:
	var g: Array = p["gizli_oz"]
	if g.is_empty():
		var iyi: Array = p["oz"].filter(func(x): return OZ[x]["iyi"])
		if iyi.is_empty():
			return "Eski patronu: \"İşini yapar, fazlası yok.\""
		return "Eski patronu: \"%s biridir, gönül rahatlığıyla alın.\"" % OZ[iyi[0]]["ad"].to_lower()
	var ipucu := {"eli_uzun": "kasada arada açık çıkardı", "ayyas": "pazartesileri pek görünmezdi", "geveze": "çok konuşur, ağzında bakla ıslanmaz",
		"tembel": "acele etmeyi sevmez", "hirsli": "gözü hep yukarıda", "caliskan": "", "durust": "", "guler": "", "sert": "", "sadik": "", "sessiz": ""}
	if rng.randf() < 0.35:
		return "Referans vermedi; \"eski yerimden kendim ayrıldım\" diyor."
	return "Eski patronu: \"İyi çocuk ama %s.\"" % ipucu.get(g[0], "huysuz")

func adaylar(i: int) -> Array:
	var r: Dictionary = o.isy[i]
	var hafta: int = _gun() / 7
	if int(r.get("aday_h", -1)) != hafta or not r.has("adaylar"):
		var l: Array = []
		var n := 2 + rng.randi() % 3
		for k in n:
			l.append(_aday(i))
		r["adaylar"] = l
		r["aday_h"] = hafta
	return r["adaylar"]

func ise_al(i: int, idx: int) -> Dictionary:
	var r: Dictionary = o.isy[i]
	if not r["sahip"]:
		return o.hata("Yalnızca sahip olduğun işletmede personel tutabilirsin.")
	if r.has("kiraci"):
		return o.hata("Yer kirada; personeli kiracı tutar.")
	if r["personel"].size() >= personel_max(i):
		return o.hata("Kadro dolu (%d). Tadilatla kadro büyür." % personel_max(i))
	var l := adaylar(i)
	if idx < 0 or idx >= l.size():
		return o.hata("Aday bulunamadı.")
	var p: Dictionary = l[idx]
	var avans: int = int(p["ister"]) * 2
	if not o.harcama(avans, "temiz", "Personel maaşı"):
		return o.hata("İşe başlarken iki haftalık avans ister: %s temiz." % o.para(avans))
	l.remove_at(idx)
	p.erase("referans")
	return _ise_koy(i, p)

# ---------- personel: eylemler ----------
func zam(i: int, pid: int) -> Dictionary:
	var p := _bul(i, pid)
	if p.is_empty():
		return o.hata("Personel bulunamadı.")
	var eski: int = p["maas"]
	p["maas"] = int(ceil(eski * 1.2))
	p["moral"] = minf(100.0, float(p["moral"]) + 15.0)
	p["sadakat"] = mini(100, int(p["sadakat"]) + 5)
	if p.get("talep", {}).get("tur", "") in ["zam", "bebek", "teklif"]:
		p["talep"] = {}
	o.degisti.emit()
	return o.tamam("%s'in haftalığı %s → %s. Moral yükseldi." % [p["ad"], o.para(eski), o.para(p["maas"])])

func indir(i: int, pid: int) -> Dictionary:
	var p := _bul(i, pid)
	if p.is_empty():
		return o.hata("Personel bulunamadı.")
	var eski: int = p["maas"]
	p["maas"] = maxi(2, int(floor(eski * 0.85)))
	p["moral"] = maxf(0.0, float(p["moral"]) - 20.0)
	p["sadakat"] = maxi(0, int(p["sadakat"]) - 6)
	o.degisti.emit()
	return o.tamam("%s'in haftalığı %s → %s. Surat astı." % [p["ad"], o.para(eski), o.para(p["maas"])])

func prim(i: int, pid: int) -> Dictionary:
	var p := _bul(i, pid)
	if p.is_empty():
		return o.hata("Personel bulunamadı.")
	var x: int = int(p["maas"]) * 2
	if not o.harcama(x, "temiz", "Personel maaşı"):
		return o.hata("Prim için %s temiz para lazım." % o.para(x))
	p["moral"] = minf(100.0, float(p["moral"]) + 22.0)
	p["sadakat"] = mini(100, int(p["sadakat"]) + 4)
	o.degisti.emit()
	return o.tamam("%s'e %s prim verdin; şapkasını çıkardı." % [p["ad"], o.para(x)])

func uyar(i: int, pid: int) -> Dictionary:
	var p := _bul(i, pid)
	if p.is_empty():
		return o.hata("Personel bulunamadı.")
	p["uyari"] = int(p.get("uyari", 0)) + 1
	p["moral"] = maxf(0.0, float(p["moral"]) - 8.0)
	var oz: Array = p["oz"]
	var t: Dictionary = p.get("talep", {})
	if t.get("tur", "") == "icki":
		if rng.randf() < 0.6:
			p["talep"] = {}
			return o.tamam("%s başını önüne eğdi: \"Bir daha olmayacak patron.\"" % p["ad"])
		return o.tamam("%s söz verdi ama gözleri kan çanağı." % p["ad"])
	if "tembel" in oz and rng.randf() < 0.4:
		p["beceri"] = mini(100, int(p["beceri"]) + 4)
		o.degisti.emit()
		return o.tamam("%s biraz toparlandı (beceri +4)." % p["ad"])
	if "sert" in oz or "hirsli" in oz:
		p["sadakat"] = maxi(0, int(p["sadakat"]) - 6)
	o.degisti.emit()
	return o.tamam("%s uyarıldı. Moral −8." % p["ad"])

func mudur_yap(i: int, pid: int) -> Dictionary:
	var r: Dictionary = o.isy[i]
	var p := _bul(i, pid)
	if p.is_empty():
		return o.hata("Personel bulunamadı.")
	if p.get("mudur", false):
		p["mudur"] = false
		p["moral"] = maxf(0.0, float(p["moral"]) - 25.0)
		o.degisti.emit()
		return o.tamam("%s müdürlükten alındı; kırgın." % p["ad"])
	if int(p["sadakat"]) < 45:
		return o.hata("%s'e dükkânı emanet edemezsin (sadakat %d, en az 45)." % [p["ad"], p["sadakat"]])
	var eski := mudur(r)
	if not eski.is_empty():
		eski["mudur"] = false
		eski["moral"] = maxf(0.0, float(eski["moral"]) - 15.0)
	p["mudur"] = true
	p["maas"] = int(ceil(int(p["maas"]) * 1.4))
	p["moral"] = minf(100.0, float(p["moral"]) + 20.0)
	if p.get("talep", {}).get("tur", "") == "zam":
		p["talep"] = {}
	o.kayit("%s: %s müdür oldu (haftalık %s)." % [_ad(i), p["ad"], o.para(p["maas"])], "info")
	o.degisti.emit()
	return o.tamam("%s artık müdür: siparişi verir, sen yokken dükkânı üç hafta ayakta tutar." % p["ad"])

# ---------- personel: kişisel durum ----------
const TALEP_METIN := {
	"hastalik": "%s hastalandı; öksürüğü geçmiyor. Doktora gidecek parası yok.",
	"borc": "%s tefeciye borçlu; adamlar dükkânın önünde bekliyor. Avans istiyor.",
	"bebek": "%s'in bir çocuğu oldu! Utana sıkıla zam lafı açtı.",
	"olum": "%s'in annesi öldü. Cenaze için izin ve biraz para istiyor.",
	"icki": "%s işe sarhoş geliyor; müşteriler fark etmeye başladı.",
	"teklif": "Karşı dükkân %s'e daha iyi bir haftalık teklif etmiş. Kararsız.",
	"sorgu": "%s karakolda sorguda. Ne kadar bildiği, ne kadar konuşacağı belli değil.",
	"evlilik": "%s evleniyor! Düğün masrafı belini büküyor.",
	"zam": "%s kendini kanıtladığını düşünüyor; zam ya da terfi bekliyor.",
	"kavga": "%s bir müşteriyle kavgaya tutuştu; adamın burnu kırık, polise gidebilir.",
}

func talep_metin(p: Dictionary) -> String:
	return TALEP_METIN.get(p["talep"].get("tur", ""), "%s seninle konuşmak istiyor.") % p["ad"]

# [id, yazı, pasif]
func talep_secenekleri(p: Dictionary) -> Array:
	var m: int = p["maas"]
	match p["talep"].get("tur", ""):
		"hastalik": return [["doktor", "Doktoru öde  ($15 temiz)", false], ["izin", "Ücretsiz izin ver  (5 gün)", false], ["yok", "Çalışmaya devam etsin", false]]
		"borc": return [["avans", "Avans ver  ($40, maaşından kesilir)", false], ["tefeci", "Tefeciyle ben konuşurum  ($15 kirli + adam)", o.adamlar.is_empty()], ["yok", "Reddet", false]]
		"bebek": return [["zam", "Zam yap  (+%%20 · $%d)" % int(ceil(m * 1.2)), false], ["hediye", "Hediye gönder  ($10)", false], ["yok", "Tebrik et, o kadar", false]]
		"olum": return [["cenaze", "Cenazeyi öde, izin ver  ($25)", false], ["izin", "İzin ver  (4 gün)", false], ["yok", "İzin yok, iş başına", false]]
		"icki": return [["uyar", "Uyar", false], ["kov", "Kapıya koy", false], ["yok", "Görmezden gel", false]]
		"teklif": return [["esitle", "Maaşı eşitle  (+%%30 · $%d)" % int(ceil(m * 1.3)), false], ["ikna", "İkna etmeye çalış", false], ["yok", "Giderse gitsin", false]]
		"sorgu": return [["avukat", "Avukat gönder  ($40 temiz)", false], ["tembih", "Ailesine zarf: sussun  ($25 kirli)", false], ["yok", "Kendi başının çaresine baksın", false]]
		"evlilik": return [["prim", "Düğün primi  ($15)", false], ["tebrik", "Tebrik et", false], ["yok", "Umursama", false]]
		"zam": return [["zam", "Zam yap  (+%%20 · $%d)" % int(ceil(m * 1.2)), false], ["mudur", "Müdür yap", int(p["sadakat"]) < 45], ["yok", "Reddet", false]]
		"kavga": return [["ode", "Adamın ağzını parayla kapa  ($30 kirli)", false], ["uyar", "Uyar ve ceza kes", false], ["yok", "Boş ver", false]]
	return [["yok", "Tamam", false]]

func _moral(p: Dictionary, x: float) -> void:
	p["moral"] = clampf(float(p["moral"]) + x, 0.0, 100.0)

func _sad(p: Dictionary, x: int) -> void:
	p["sadakat"] = clampi(int(p["sadakat"]) + x, 0, 100)

func talep_cevap(i: int, pid: int, secim: String, otomatik: bool = false) -> Dictionary:
	var r: Dictionary = o.isy[i]
	var p := _bul(i, pid)
	if p.is_empty() or p.get("talep", {}).is_empty():
		return o.hata("Bekleyen bir mesele yok.")
	var tur: String = p["talep"]["tur"]
	var ad: String = p["ad"]
	var msg := ""
	var gitti := false
	match tur + ":" + secim:
		"hastalik:doktor":
			if not o.harcama(15, "temiz", "Personel maaşı"):
				return o.hata("$15 temiz para lazım.")
			_moral(p, 15); _sad(p, 10); p["izin"] = o.t + 2 * o.DAY
			msg = "%s ilaçlarını aldı, iki gün sonra işte. Sana minnettar." % ad
		"hastalik:izin":
			p["izin"] = o.t + 5 * o.DAY; _moral(p, -3)
			msg = "%s beş gün evde yatacak." % ad
		"hastalik:yok":
			_moral(p, -15); _sad(p, -6)
			if rng.randf() < 0.35:
				p["izin"] = o.t + 8 * o.DAY
				msg = "%s ayakta hastalığı ağırlaştırdı; sekiz gün yatakta." % ad
			else:
				msg = "%s öksüre tıksıra çalıştı; müşteriler uzak durdu." % ad
				r["itibar"] = maxf(0.0, r["itibar"] - 3.0)
		"borc:avans":
			if not o.harcama(40, "temiz", "Personel maaşı"):
				return o.hata("$40 temiz para lazım.")
			p["borc"] = float(p["borc"]) + 40.0; _moral(p, 10); _sad(p, 12)
			msg = "%s tefeciyi savdı; avans haftalığından kesilecek." % ad
		"borc:tefeci":
			if o.adamlar.is_empty() or not o.harcama(15, "kirli", "Ekip"):
				return o.hata("$15 kirli para ve bir adam lazım.")
			_moral(p, 15); _sad(p, 25)
			msg = "Adamın tefeciyle 'konuştu'. %s'in borcu silindi; artık sana borçlu." % ad
		"borc:yok":
			_moral(p, -15); _sad(p, -8)
			if "eli_uzun" in p["oz"] or rng.randf() < 0.3:
				var m := mini(int(o.temiz), 40 + rng.randi() % 60)
				if m > 0:
					o.kal("İşletme masrafı · " + _ad(i)); o.temiz -= m
					p["supheli"] = mini(100, int(p["supheli"]) + 25)
					msg = "Ertesi gün kasadan $%d eksik çıktı. %s'in borcu kapanmış görünüyor." % [m, ad]
			if msg == "":
				msg = "%s bir şey demedi; gözü kararmış." % ad
		"bebek:zam", "zam:zam":
			p["maas"] = int(ceil(int(p["maas"]) * 1.2)); _moral(p, 20); _sad(p, 8)
			msg = "%s'in haftalığı %s oldu." % [ad, o.para(p["maas"])]
		"bebek:hediye":
			if not o.harcama(10, "temiz", "Personel maaşı"):
				return o.hata("$10 temiz para lazım.")
			_moral(p, 10); _sad(p, 4)
			msg = "Bebek arabası gönderdin; %s'in karısı ağladı." % ad
		"bebek:yok", "zam:yok":
			_moral(p, -12)
			if "hirsli" in p["oz"] and rng.randf() < 0.5:
				p["talep"] = {"tur": "teklif", "bitis": o.t + TALEP_SURE * o.DAY}
				o.kayit("%s: %s başka yerlere kulak kabartıyor." % [_ad(i), ad], "warn")
				o.degisti.emit()
				return o.tamam("%s sesini çıkarmadı, ama başka kapılara bakıyor." % ad)
			msg = "%s sesini çıkarmadı." % ad
		"zam:mudur":
			p["talep"] = {}
			return mudur_yap(i, pid)
		"olum:cenaze":
			if not o.harcama(25, "temiz", "Personel maaşı"):
				return o.hata("$25 temiz para lazım.")
			p["izin"] = o.t + 4 * o.DAY; _moral(p, 10); _sad(p, 25)
			msg = "Cenaze masrafını sen karşıladın. %s bunu hiç unutmayacak." % ad
		"olum:izin":
			p["izin"] = o.t + 4 * o.DAY; _sad(p, 12)
			msg = "%s dört günlüğüne memlekete gitti." % ad
		"olum:yok":
			_moral(p, -25); _sad(p, -15)
			msg = "%s yas tutarken tezgâhın başında. İçinden sana bir şey dedi." % ad
		"icki:uyar":
			p["talep"] = {}
			return uyar(i, pid)
		"icki:kov", "kavga:kov":
			p["talep"] = {}
			return kov(i, pid)
		"icki:yok":
			r["itibar"] = maxf(0.0, r["itibar"] - 6.0)
			if rng.randf() < 0.5 and not ("ayyas" in p["oz"]):
				p["oz"].append("ayyas")
			msg = "%s içmeye devam ediyor; müşteriler söyleniyor (itibar −6)." % ad
		"teklif:esitle":
			p["maas"] = int(ceil(int(p["maas"]) * 1.3)); _moral(p, 10)
			msg = "%s kaldı; haftalığı %s." % [ad, o.para(p["maas"])]
		"teklif:ikna":
			if int(p["sadakat"]) >= 60 or rng.randf() < float(p["sadakat"]) / 120.0:
				_moral(p, 5); _sad(p, 5)
				msg = "%s: \"Haklısın patron, burası evim.\" Kaldı." % ad
			else:
				gitti = true
				msg = "%s ikna olmadı; önlüğünü bırakıp gitti." % ad
		"teklif:yok":
			gitti = true
			msg = "%s karşı dükkâna geçti." % ad
		"sorgu:avukat":
			if not o.harcama(40, "temiz", "Avukat"):
				return o.hata("$40 temiz para lazım.")
			_sad(p, 10)
			msg = "Avukat %s'i bir saatte çıkardı; ağzını açmadı." % ad
		"sorgu:tembih":
			if not o.harcama(25, "kirli", "Ekip"):
				return o.hata("$25 kirli para lazım.")
			if "geveze" in p["oz"] and rng.randf() < 0.5:
				o.polis.kanit(6.0, "%s sorguda gevezelik etti; zarf da susturamadı." % ad)
				msg = "Zarf geç kaldı: %s birkaç isim vermiş." % ad
			else:
				msg = "%s'in ailesi zarfı aldı; %s hiçbir şey bilmiyormuş." % [ad, ad]
		"sorgu:yok":
			if "geveze" in p["oz"] or int(p["sadakat"]) < 40:
				o.polis.kanit(10.0, "%s sorguda öttü: arka oda, kasa, isimler." % ad)
				if r.has("gizli"):
					r["gizli"]["iz"] = float(r["gizli"]["iz"]) + 50.0
				msg = "%s öttü. Dosyana kanıt girdi." % ad
			else:
				_sad(p, -10)
				msg = "%s ağzını açmadı ama yalnız bırakıldığını unutmayacak." % ad
		"evlilik:prim":
			if not o.harcama(15, "temiz", "Personel maaşı"):
				return o.hata("$15 temiz para lazım.")
			_moral(p, 20); _sad(p, 6)
			msg = "%s düğününde senin şerefine kadeh kaldırdı." % ad
		"evlilik:tebrik":
			_moral(p, 5)
			msg = "%s teşekkür etti." % ad
		"evlilik:yok":
			_moral(p, -8)
			msg = "%s düğüne patronundan tek kelime gelmediğini fark etti." % ad
		"kavga:ode":
			if not o.harcama(30, "kirli", "Ekip"):
				return o.hata("$30 kirli para lazım.")
			msg = "Burnu kırık adam şikâyetten vazgeçti."
		"kavga:uyar":
			_moral(p, -10); p["uyari"] = int(p.get("uyari", 0)) + 1
			if rng.randf() < 0.4:
				o.arama = minf(100.0, o.arama + 3.0)
				msg = "Adam yine de karakola gitti; dükkân deftere geçti (arama +3)."
			else:
				msg = "%s uyarıldı; adam şikâyet etmedi." % ad
		"kavga:yok":
			r["itibar"] = maxf(0.0, r["itibar"] - 5.0)
			o.arama = minf(100.0, o.arama + 4.0)
			msg = "Adam karakola gitti; mahallede dükkânın adı çıktı (itibar −5, arama +4)."
		_:
			msg = "%s ile konuştun." % ad
	p["talep"] = {}
	if gitti:
		p["mudur"] = false
		r["personel"].erase(p)
	if otomatik:
		o.kayit("%s: (cevapsız kaldı) %s" % [_ad(i), msg], "warn")
	o.degisti.emit()
	return o.tamam(msg)

const TALEP_VARSAYILAN := {"hastalik": "yok", "borc": "yok", "bebek": "yok", "olum": "yok", "icki": "yok", "teklif": "yok", "sorgu": "yok", "evlilik": "yok", "zam": "yok", "kavga": "yok"}

func _talep_dogur(i: int, r: Dictionary, p: Dictionary) -> void:
	var oz: Array = p["oz"]
	var havuz: Array = [["hastalik", 2.0 + (1.5 if int(p["yas"]) > 45 else 0.0)], ["borc", 1.5 + (1.5 if "eli_uzun" in oz else 0.0)],
		["bebek", 1.0 if str(p["aile"]).begins_with("evli") else 0.2], ["olum", 0.8], ["evlilik", 1.0 if p["aile"] == "bekâr" else 0.0],
		["icki", 3.0 if "ayyas" in oz else 0.3], ["teklif", 0.6 + (1.0 if float(p["beceri"]) > 65.0 else 0.0)],
		["zam", (2.0 if "hirsli" in oz else 0.4) if kidem(p) > 20 else 0.0], ["kavga", 1.5 if "sert" in oz else 0.2],
		["sorgu", 1.5 if r.has("gizli") else 0.0]]
	var top := 0.0
	for h in havuz:
		top += float(h[1])
	var x := rng.randf() * top
	var tur: String = havuz[0][0]
	for h in havuz:
		x -= float(h[1])
		if x <= 0.0:
			tur = h[0]
			break
	p["talep"] = {"tur": tur, "bitis": o.t + TALEP_SURE * o.DAY}
	o.kayit("%s: %s" % [_ad(i), talep_metin(p)], "warn")

# Haftalık: maaş, moral, sadakat, huyların ortaya çıkması, el uzatma, ayrılma, kişisel meseleler.
func _hafta(i: int, r: Dictionary) -> void:
	var ad := _ad(i)
	var ihmal := ihmal_gun(r) > IHMAL_GUN
	var md := mudur(r)
	for p in r["personel"].duplicate():
		_p_tamamla(p)
		var oz: Array = p["oz"]
		# maaş
		var kes: float = minf(float(p["borc"]), float(p["maas"]) * 0.3)
		var ode: float = float(p["maas"]) - kes
		if o.harcama(ode, "temiz", "Personel maaşı · " + ad):
			p["borc"] = float(p["borc"]) - kes
			p["odenmedi"] = 0
		else:
			p["odenmedi"] = int(p["odenmedi"]) + 1
			_moral(p, -20)
			if int(p["odenmedi"]) >= 2:
				r["personel"].erase(p)
				o.kayit("%s: %s iki haftadır maaş alamadı, önlüğünü bırakıp gitti." % [ad, p["ad"]], "bad")
				continue
			o.kayit("%s: %s'in haftalığı ödenemedi (%s)." % [ad, p["ad"], o.para(ode)], "bad")
		# moral
		var hedef: float = 55.0 + (float(p["maas"]) / maxf(1.0, float(p["ister"])) - 1.0) * 80.0
		if ihmal:
			hedef -= 10.0
		if not md.is_empty() and md != p:
			hedef += 5.0
		if "guler" in oz:
			hedef += 5.0
		if "hirsli" in oz and kidem(p) > 30 and not p.get("mudur", false):
			hedef -= 8.0
		_moral(p, (hedef - float(p["moral"])) * 0.3)
		# sadakat
		if float(p["moral"]) > 65.0:
			_sad(p, 1)
		elif float(p["moral"]) < 35.0:
			_sad(p, -1 if "sadik" in oz else -3)
		# saklı huy ortaya çıkar
		var g: Array = p["gizli_oz"]
		if not g.is_empty() and kidem(p) >= 10 and rng.randf() < 0.35:
			var k: String = g[rng.randi() % g.size()]
			g.erase(k)
			o.kayit("%s: %s'in bir huyu ortaya çıktı — %s (%s)." % [ad, p["ad"], OZ[k]["ad"].to_lower(), OZ[k]["ac"].to_lower()], "warn")
		# el uzatma
		if "eli_uzun" in oz and not ("durust" in oz):
			var hp: float = 0.25 * (1.0 - rol_puan(i, "hesap") / 150.0) * clampf(1.3 - float(p["sadakat"]) / 100.0, 0.2, 1.2)
			if rng.randf() < hp:
				var m := mini(int(o.temiz), int(o.haftalik(i) * rng.randf_range(0.15, 0.45)) + 5)
				if m > 0:
					o.kal("İşletme masrafı · " + ad)
					o.temiz -= m
					p["supheli"] = mini(100, int(p["supheli"]) + 12)
					o.kayit("%s: hesap tutmuyor, kasada $%d açık." % [ad, m], "warn")
		# ayrılma
		if float(p["moral"]) < 25.0 and rng.randf() < 0.18:
			r["personel"].erase(p)
			o.kayit("%s: %s bu işe dayanamadı ve ayrıldı (moral %d)." % [ad, p["ad"], int(p["moral"])], "bad")
			continue
		# kişisel mesele
		if p["talep"].is_empty() and rng.randf() < 0.08:
			_talep_dogur(i, r, p)

func _talepler_gun(i: int, r: Dictionary) -> void:
	for p in r["personel"].duplicate():
		var t: Dictionary = p.get("talep", {})
		if t.is_empty() or o.t < int(t.get("bitis", 0)):
			continue
		talep_cevap(i, int(p["pid"]), TALEP_VARSAYILAN.get(t["tur"], "yok"), true)

# ---------- muhbirlik ----------
func muhbir_ayarla(f: String, seviye: int) -> Dictionary:
	var mevcut: int = o.muhbir[f]
	seviye = clampi(seviye, 0, 3)
	if seviye == mevcut:
		return o.tamam()
	if seviye > mevcut:
		var bedel := MUHBIR_KURULUM * (seviye - mevcut)
		if not o.harcama(bedel, "kirli", "İşletme masrafı"):
			return o.hata("Muhbir ağı için $%d kirli para lazım." % bedel)
	o.muhbir[f] = seviye
	o.kayit("%s içinde muhbir ağın: seviye %d." % [o.FAK[f]["ad"], seviye], "info")
	o.degisti.emit()
	return o.tamam()

func muhbir_goruyor(f: String, gereken: int) -> bool:
	return o.muhbir.get(f, 0) >= gereken

# ---------- günlük döngü ----------
func gunluk() -> void:
	var bugun_olay := false
	for i in o.isy:
		var r: Dictionary = o.isy[i]
		if not r["sahip"] or not r.has("itibar") or r.get("yazihane", false):
			continue
		var bid: String = o.harita.yerler[i]["bolge"]
		if r.has("kiraci"):
			continue
		var hedef: float = 20.0 + 0.6 * kalite(r) + FIYAT_ITIBAR[r["fiyat"]] + (o.bolge[bid]["huzur"] - 50.0) * 0.1
		hedef += maxf(0.0, rol_puan(i, "itibar") - 30.0) * 0.15 + 3.0 * float(r.get("seviye", 0)) - maxf(0.0, 40.0 - float(r.get("bakim", 85.0))) * 0.3
		r["itibar"] = clampf(r["itibar"] + (hedef - r["itibar"]) * 0.04, 0.0, 100.0)
		if not r["olay"].is_empty() and _gun() >= r["olay"]["bitis"]:
			r["olay"] = {}
		_raf(i, r)
		_talepler_gun(i, r)
		if _gun() - int(r.get("hafta_son", _gun())) >= 7:
			r["hafta_son"] = _gun()
			_hafta(i, r)
		elif not r.has("hafta_son"):
			r["hafta_son"] = _gun()
		for p in r["personel"]:
			p["supheli"] = maxi(0, p["supheli"] - 1) if p["ajan"] == "" else p["supheli"]
			if p["ajan"] != "" and rng.randf() < 0.035:
				_sabotaj(i, p)
		if not bugun_olay and not olay_var(r) and rng.randf() < 0.012:
			bugun_olay = _rastgele(i)
	_ipucu_dene()

func _rastgele(i: int) -> bool:
	var r: Dictionary = o.isy[i]
	var ad := _ad(i)
	var bid: String = o.harita.yerler[i]["bolge"]
	var b: Dictionary = o.bolge[bid]
	var kal := kalite(r)
	var gun := _gun()
	var havuz: Array = []   # [ad, ağırlık]
	if yemek_mi(i):
		havuz.append(["curuk", 3.0 * (1.8 if kal < 40.0 else (0.5 if kal > 70.0 else 1.0))])
	havuz.append(["denetim", 1.5 if r["itibar"] < 45.0 else 0.6])
	var guv := rol_puan(i, "guvenlik")
	havuz.append(["hirsiz", 1.5 * (1.0 - guv / 150.0)])
	havuz.append(["ovgu", 2.0 if r["itibar"] > 60.0 else 0.4])
	havuz.append(["yangin", 0.5])
	havuz.append(["akin", 1.0])
	var en_ofke := 0.0
	var rakip := ""
	var hk: String = o.hakim_of(bid)
	if hk != "" and hk != "oyuncu":
		rakip = hk
		en_ofke = o.ofke[hk]
	if rakip != "" and en_ofke >= 10.0:
		havuz.append(["tahrip", en_ofke / 15.0 * (1.0 - guv / 200.0)])
	var top := 0.0
	for h in havuz:
		top += h[1]
	var x := rng.randf() * top
	var tur: String = havuz[0][0]
	for h in havuz:
		x -= h[1]
		if x <= 0.0:
			tur = h[0]
			break
	match tur:
		"curuk":
			r["itibar"] = maxf(0.0, r["itibar"] - 14.0)
			r["olay"] = {"tur": tur, "ad": "Bozuk mal skandalı", "bitis": gun + 6, "carpan": 0.6}
			if not r["personel"].is_empty():
				r["personel"][0]["supheli"] = mini(100, r["personel"][0]["supheli"] + 15)
			o.kayit("%s: bozuk yiyecek çıktı, müşteriler yüzünü buruşturdu (itibar düştü)." % ad, "bad")
		"denetim":
			var ceza := mini(int(o.temiz), 60 + rng.randi() % 80)
			o.kal("İşletme masrafı")
			o.temiz -= ceza
			r["itibar"] = maxf(0.0, r["itibar"] - 3.0)
			o.kayit("%s: belediye denetçisi eksik buldu, $%d ceza kesti." % [ad, ceza], "warn")
		"hirsiz":
			var m := mini(int(o.temiz), 40 + rng.randi() % 120)
			o.kal("İşletme masrafı")
			o.temiz -= m
			o.kayit("%s: kasadan $%d eksik çıktı." % [ad, m], "warn")
		"ovgu":
			r["itibar"] = minf(100.0, r["itibar"] + 10.0)
			r["olay"] = {"tur": tur, "ad": "Gazete övgüsü", "bitis": gun + 5, "carpan": 1.2}
			o.kayit("%s: gazetede iyi bir yazı çıktı, müşteri akını başladı." % ad, "good")
		"yangin":
			var h := mini(int(o.temiz), 150 + rng.randi() % 200)
			o.kal("İşletme masrafı")
			o.temiz -= h
			r["olay"] = {"tur": tur, "ad": "Küçük yangın", "bitis": gun + 4, "carpan": 0.0}
			o.kayit("%s: küçük bir yangın çıktı, 4 gün kapalı (tamirat $%d)." % [ad, h], "bad")
		"akin":
			r["olay"] = {"tur": tur, "ad": "Mahalle şenliği", "bitis": gun + 3, "carpan": 1.3}
			o.kayit("%s: mahalle şenliği, kapıda kuyruk var." % ad, "good")
		"tahrip":
			r["itibar"] = maxf(0.0, r["itibar"] - 8.0)
			b["huzur"] = maxf(0.0, b["huzur"] - 3.0)
			o.kayit("%s: %s adamları camları kırıp müşteriyi korkuttu." % [ad, o.hakim_ad(rakip)], "bad")
	return true

func _sabotaj(i: int, p: Dictionary) -> void:
	var r: Dictionary = o.isy[i]
	var ad := _ad(i)
	var f: String = p["ajan"]
	var gun := _gun()
	var bid: String = o.harita.yerler[i]["bolge"]
	var b: Dictionary = o.bolge[bid]
	p["sab"] += 1
	p["supheli"] = mini(100, p["supheli"] + 25)
	for q in r["personel"]:
		if q != p and q["ajan"] == "":
			q["supheli"] = mini(100, q["supheli"] + 8)
	if yemek_mi(i) and rng.randf() < 0.6:
		var hasta := 2 + rng.randi() % 6
		var ol := 0
		if rng.randf() < 0.45:
			ol = 1 + rng.randi() % 2
		r["itibar"] = maxf(0.0, r["itibar"] - 35.0)
		r["olay"] = {"tur": "zehir", "ad": "Zehirlenme skandalı", "bitis": gun + 10, "carpan": 0.35}
		b["huzur"] = maxf(0.0, b["huzur"] - 5.0)
		b["sev"] = maxf(0.0, b["sev"] - 3.0)
		o.arama = minf(100.0, o.arama + (14.0 if ol > 0 else 6.0))
		o.kayit("%s: yemekten %d kişi zehirlendi%s! Mutfakta birileri oyun oynuyor olabilir." % [ad, hasta, ", %d kişi öldü" % ol if ol > 0 else ""], "bad")
	elif rng.randf() < 0.5:
		var m := mini(int(o.temiz), 250 + rng.randi() % 250)
		o.kal("İşletme masrafı")
		o.temiz -= m
		o.kayit("%s: kasadan büyük bir miktar ($%d) kayboldu." % [ad, m], "bad")
	else:
		o.arama = minf(100.0, o.arama + 12.0)
		r["itibar"] = maxf(0.0, r["itibar"] - 8.0)
		o.kayit("%s: polise isimsiz ihbar gitti, arama arttı." % ad, "bad")
	if p["sab"] >= 3 and rng.randf() < 0.5:   # iş bitince sızan çekilir
		r["personel"].erase(p)
		o.kayit("%s: %s bir sabah ortadan kayboldu." % [ad, p["ad"]], "warn")

# Muhbir ağı sayesinde önceden ipucu: seviye 1 belirsiz, 2 işletmeyi/kişiyi gösterir, 3 aileyi de söyler.
func _ipucu_dene() -> void:
	for i in o.isy:
		var r: Dictionary = o.isy[i]
		if not r["sahip"] or not r.has("personel"):
			continue
		for p in r["personel"]:
			if p["ajan"] == "":
				continue
			var s: int = o.muhbir[p["ajan"]]
			var seviye := 0
			for f in o.muhbir:
				seviye = maxi(seviye, o.muhbir[f])
			seviye = maxi(seviye, s)
			if seviye <= 0 or rng.randf() > 0.05 * (1.0 + 1.5 * seviye):
				continue
			if seviye == 1:
				o.kayit("Muhbirin fısıldadı: işletmelerinden birine bir sızma var.", "warn")
			elif seviye == 2:
				p["supheli"] = mini(100, p["supheli"] + 35)
				o.kayit("Muhbirin: %s'daki %s hakkında kuşkulu şeyler duyuluyor." % [_ad(i), p["ad"]], "warn")
			else:
				p["supheli"] = mini(100, p["supheli"] + 60)
				p["fak_bilinen"] = true
				o.kayit("Muhbirin kesin konuştu: %s'daki %s, %s'in adamı!" % [_ad(i), p["ad"], o.FAK[p["ajan"]]["ad"]], "bad")

func ay() -> void:
	for f in o.NPC:
		var s: int = o.muhbir[f]
		if s <= 0:
			continue
		var gider := MUHBIR_GIDER * s
		if not o.harcama(gider, "kirli", "İşletme masrafı"):
			o.muhbir[f] = s - 1
			o.kayit("%s içindeki muhbirlere ödeme yapamadın, ağın zayıfladı." % o.FAK[f]["ad"], "bad")
			continue
		if rng.randf() < 0.03 * s:
			o.muhbir[f] = s - 1
			o.ofke[f] = minf(100.0, o.ofke[f] + 8.0)
			o.kayit("%s içindeki bir muhbirin yakalandı! Ağın zayıfladı, %s öfkeli." % [o.FAK[f]["ad"], o.FAK[f]["ad"]], "bad")
