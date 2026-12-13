extends RefCounted
# Rakip ailelerin yaşayan simülasyonu: kasa, moral, kadro büyür/küçülür, savaşta adam kaybeder, kaptanlar terfi eder,
# sadakati düşenler afaroz edilir / ailesini satıp başka aileye geçer / Don'a darbe yapar, zayıf taraf barış ister.
# Aylık işler (oyun._ay -> ay()). Durum oyun.fk içinde (kayda girer). Üye alanları (tembel): sadakat, hirs.

const GUC := {"don": 4.0, "ikinci": 3.0, "danisman": 1.0, "kaptan": 2.0, "asker": 1.0}

var oyun: Node

func _init(o: Node) -> void:
	oyun = o

const SOKAK_GELIRI := 100.0

func fk(f: String) -> Dictionary:
	if not oyun.fk.has(f):
		oyun.fk[f] = {"kasa": 300.0, "moral": 50.0, "kayip": 0}
	return oyun.fk[f]

func _hazir(u: Dictionary) -> Dictionary:
	if not u.has("sadakat"):
		u["sadakat"] = 55.0 + oyun.rng.randf() * 20.0
		u["hirs"] = 20.0 + oyun.rng.randf() * 60.0
	return u

func uyeler(f: String, rutbe: String = "") -> Array:
	var r: Array = oyun.aile_uyeleri(f)
	if rutbe != "":
		r = r.filter(func(u): return u["rutbe"] == rutbe)
	for u in r:
		_hazir(u)
	return r

func kuvvet(f: String) -> float:
	var k := 0.0
	for u in oyun.aile_uyeleri(f):
		k += GUC[u["rutbe"]]
	return k

func bolge_say(f: String) -> int:
	var n := 0
	for id in oyun.bolge:
		if oyun.hakim_of(id) == f:
			n += 1
	return n

func _ad(f: String) -> String:
	return oyun.hakim_ad(f)

func _sec(a: Array) -> Dictionary:
	return a[oyun.rng.randi() % a.size()] if not a.is_empty() else {}

func _en_iyi(a: Array) -> Dictionary:
	var en: Dictionary = {}
	var puan := -1.0
	for u in a:
		_hazir(u)
		var p: float = u["sadakat"] * 0.4 + u["hirs"] * 0.6
		if p > puan:
			puan = p
			en = u
	return en

# ---------- denge: oyuncuya orantılı tempo, koalisyon, zayıfa nefes, karargâh dokunulmazlığı ----------
# Oyuncu büyüdükçe aileler de hızlanır; oyuncu yavaşsa onlar da ağır ilerler.
func tempo() -> float:
	var b := 0
	for id in oyun.bolge:
		if oyun.hakim_of(id) == "oyuncu":
			b += 1
	var isy_n := 0
	for i in oyun.isy:
		if oyun.isy[i]["sahip"] or oyun.isy[i]["haracli"]:
			isy_n += 1
	var skor: float = b * 1.0 + oyun.adamlar.size() / 4.0 + isy_n / 5.0 + int(oyun.t / (oyun.DAY * oyun.DAYS_PER_MONTH)) * 0.15
	return clampf(0.75 + skor * 0.07, 0.75, 1.8)

func _guc_carpan(f: String) -> float:
	return float(oyun.dunya.get("guc", {}).get(f, 1.0))

# Sabotaj vb. darbe: bir sonraki ay(lar) gelirden pay keser, zamanla söner.
func darbe(f: String, oran: float) -> void:
	var d: Dictionary = fk(f)
	d["darbe"] = clampf(float(d.get("darbe", 0.0)) + oran, 0.0, 0.7)

func lider() -> String:
	var en := ""
	for f in oyun.NPC:
		if en == "" or bolge_say(f) * 2.0 + kuvvet(f) / 6.0 > bolge_say(en) * 2.0 + kuvvet(en) / 6.0:
			en = f
	return en

# Biri çok büyürse diğerleri birleşip onu kemirir; en zayıfa yeraltından nefes gelir; karargâhı kimse NPC olarak alamaz.
func _denge() -> void:
	var toplam := 0
	for f in oyun.NPC:
		toplam += bolge_say(f)
	var l := lider()
	if l != "" and toplam > 0 and bolge_say(l) >= maxi(5, int(toplam * 0.35)):
		var ortak: Array = []
		for f in oyun.NPC:
			if f != l and _komsu_mu(f, l) and fk(f)["moral"] >= 25.0:
				ortak.append(f)
				oyun.gerginlik.ekle(f, l, 4.0, "%s çok büyüdü" % _ad(l))
		if not ortak.is_empty():
			var sinir: Array = oyun.bolge.keys().filter(func(id): return oyun.hakim_of(id) == l and id != oyun.hqb.get(l, ""))
			for k in mini(2, sinir.size()):
				var id: String = sinir[oyun.rng.randi() % sinir.size()]
				var f2: String = ortak[oyun.rng.randi() % ortak.size()]
				oyun.add_inf(oyun.bolge[id], l, -(4.0 + oyun.rng.randf() * 4.0))
				oyun.add_inf(oyun.bolge[id], f2, 3.0 + oyun.rng.randf() * 3.0)
			fk(l)["moral"] = maxf(0.0, fk(l)["moral"] - 4.0)
			if oyun.rng.randf() < 0.35:
				oyun.kayit("Yeraltında fısıltı: aileler %s'e karşı birleşiyor (%s)." % [_ad(l), ", ".join(ortak.map(func(x): return _ad(x)))], "info")
	# en zayıf aile: kasa/moral desteği, adam devşirme
	var z := ""
	for f in oyun.NPC:
		if z == "" or kuvvet(f) + bolge_say(f) * 3.0 < kuvvet(z) + bolge_say(z) * 3.0:
			z = f
	if z != "":
		var dz: Dictionary = fk(z)
		dz["kasa"] = maxf(dz["kasa"], 0.0) + 150.0 * _guc_carpan(z)
		dz["moral"] = minf(100.0, dz["moral"] + 6.0)
		if uyeler(z, "asker").size() < 5:
			oyun.uye_yarat(z, "asker")
	# karargâh mahallesi: oyuncu dışında kimse ele geçiremez
	for f in oyun.NPC:
		var hq: String = oyun.hqb.get(f, "")
		if hq == "" or not oyun.bolge.has(hq):
			continue
		var hk: String = oyun.hakim_of(hq)
		if hk != f and hk != "oyuncu":
			var b: Dictionary = oyun.bolge[hq]
			var en := 0.0
			for g in b["inf"]:
				if g != f:
					en = maxf(en, b["inf"][g])
			oyun.add_inf(b, f, en - b["inf"].get(f, 0.0) + 6.0)
		if uyeler(f, "don").is_empty() and uyeler(f, "ikinci").is_empty():
			oyun.uye_yarat(f, "don")

func ay() -> void:
	for f in oyun.NPC:
		_ekonomi(f)
	for i in oyun.NPC.size():
		for j in range(i + 1, oyun.NPC.size()):
			_catisma(oyun.NPC[i], oyun.NPC[j])
	for f in oyun.NPC:
		_genislet(f)
		_sokak_hayati(f)
		_baski(f)
		_ittifak_ay(f)
		_dogal(f)
		_sadakat(f)
		_ihanet(f)
		_afaroz_ay(f)
		_kadro(f)
		fk(f)["kayip"] = 0
	_baris_ve_savas()
	_geri_donus()
	_denge()

# ---------- ekonomi ----------
func _ekonomi(f: String) -> void:
	var d: Dictionary = fk(f)
	var gelir := SOKAK_GELIRI   # mahallesiz aile de sokak işinden kazanır, toparlanabilir
	var say := 0
	var paylar: Array = []
	for id in oyun.bolge:
		if oyun.hakim_of(id) == f:
			paylar.append(oyun.bolge[id]["servet"] * 90.0)
	paylar.sort()
	paylar.reverse()
	for pay in paylar:   # en zengin 3 mahalle tam verir; uzaktakilerden pay sızar
		gelir += pay if say < 3 else pay * 0.4
		say += 1
	var db: float = float(d.get("darbe", 0.0))
	gelir *= _guc_carpan(f) * (0.85 + tempo() * 0.2) * (1.0 - db)
	d["darbe"] = db * 0.5
	var gider: float = oyun.aile_uyeleri(f).size() * 12.0 + maxi(0, say - 3) * 60.0
	var kasa: float = d["kasa"] + gelir - gider
	if kasa > 2000.0:
		kasa -= (kasa - 2000.0) * 0.35   # zenginlik rüşvete ve gösterişe akar
	elif kasa < 0.0:
		kasa *= 0.8                      # alacaklılar borcun bir kısmını siler
	d["kasa"] = clampf(kasa, -600.0, 6000.0)
	var dm: float = 3.0 if gelir > gider else (-5.0 if d["kasa"] < 0.0 else -1.5)
	if say > 3:
		dm -= 3.0 * (say - 3)   # fazla büyüyen aile gevşer, iç çekişme artar
	dm -= d["kayip"] * 4.0
	d["moral"] = clampf(d["moral"] + dm + (50.0 - d["moral"]) * 0.1, 0.0, 100.0)

# ---------- aileler arası çatışma ----------
func _catisma(a: String, b: String) -> void:
	if not oyun.gerginlik.savasta(a, b):
		return
	var ka: float = kuvvet(a) * (0.7 + oyun.rng.randf() * 0.6)
	var kb: float = kuvvet(b) * (0.7 + oyun.rng.randf() * 0.6)
	var pa: float = ka / maxf(0.1, ka + kb)
	var la := _kayip(a, int(round((1.0 - pa) * 7.0 * oyun.rng.randf())), 1.0 - pa)
	var lb := _kayip(b, int(round(pa * 7.0 * oyun.rng.randf())), pa)
	if la + lb > 0:
		oyun.kayit("Savaş: %s %d, %s %d adam kaybetti." % [_ad(a), la, _ad(b), lb], "info")

# n asker kaybı + üst kadroya risk. Dönen: toplam kayıp (ölen üst kadro dahil).
func _kayip(f: String, n: int, risk: float) -> int:
	var say := 0
	for k in n:
		var ask: Array = uyeler(f, "asker")
		if ask.is_empty():
			break
		_sec(ask)["durum"] = "olu"
		say += 1
	for rutbe in [["kaptan", 0.09], ["ikinci", 0.04], ["don", 0.025], ["danisman", 0.03]]:
		var ad: Array = uyeler(f, rutbe[0])
		if not ad.is_empty() and oyun.rng.randf() < rutbe[1] * risk * 2.0:
			oyun.uye_oldu(_sec(ad)["uid"], "savaşta öldü")
			say += 1
	fk(f)["kayip"] += say
	return say

# ---------- doğal ölüm ----------
func _dogal(f: String) -> void:
	for u in uyeler(f):
		var p := 0.0
		match u["rutbe"]:
			"don": p = 0.006
			"ikinci", "danisman": p = 0.004
		if p > 0.0 and oyun.rng.randf() < p:
			oyun.uye_oldu(u["uid"], "hayata gözlerini yumdu")

# ---------- sadakat ----------
func _sadakat(f: String) -> void:
	var d: Dictionary = fk(f)
	var eksi: float = 6.0 if d["kasa"] < 0.0 else 0.0
	for u in uyeler(f):
		u["sadakat"] = clampf(u["sadakat"] + (d["moral"] - 50.0) / 12.0 - eksi + (oyun.rng.randf() - 0.5) * 7.0 + (55.0 - u["sadakat"]) * 0.05, 0.0, 100.0)

# ---------- ihanet: darbe / afaroz / firar / aileyi satma ----------
func _ihanet(f: String) -> void:
	for u in uyeler(f):
		if u["rutbe"] == "don" or u["sadakat"] >= 22.0 or oyun.rng.randf() > 0.3:
			continue
		var ad: String = oyun.uye_ad(u)
		var r: float = oyun.rng.randf()
		if u["rutbe"] == "ikinci" and u["hirs"] > 55.0 and r < 0.4:
			var don: Array = uyeler(f, "don")
			if don.is_empty():
				continue
			if oyun.rng.randf() < 0.45 + (u["hirs"] - 50.0) / 150.0:
				oyun.uye_oldu(don[0]["uid"], "%s tarafından devrildi" % u["ad"])
				u["sadakat"] = 70.0
			else:
				oyun.kayit("%s: %s darbe girişiminde yakalandı ve cezalandırıldı." % [_ad(f), ad], "warn")
				oyun.uye_oldu(u["uid"], "ihanetten idam edildi", true)
			continue
		if r < 0.35:
			_afaroz(f, u)
		else:
			_firar(f, u, r > 0.8)
		fk(f)["moral"] = maxf(0.0, fk(f)["moral"] - 4.0)

func _afaroz(f: String, u: Dictionary) -> void:
	u["durum"] = "afaroz"
	u["afaroz_t"] = oyun.t
	oyun.kayit("%s: %s afaroz edildi, aileden atıldı." % [_ad(f), oyun.uye_ad(u)], "info")

# sat=true: aileyi satar, gittiği aileye bu ailenin mahallelerinde nüfuz getirir.
func _firar(f: String, u: Dictionary, sat: bool) -> void:
	var adaylar: Array = oyun.NPC.filter(func(x): return x != f)
	var g := ""
	var en := -1.0
	for x in adaylar:
		var w: float = (kuvvet(x) + 1.0) * fk(x)["moral"] * (0.5 + oyun.rng.randf())
		if w > en:
			en = w
			g = x
	if g == "":
		return
	var eski: String = oyun.uye_ad(u)
	var r0: String = u["rutbe"]
	var yeni := "asker"
	if r0 in ["kaptan", "ikinci"] and uyeler(g, "kaptan").size() < 6:
		yeni = "kaptan"
	elif r0 == "danisman" and uyeler(g, "danisman").is_empty():
		yeni = "danisman"
	u["fak"] = g
	u["rutbe"] = yeni
	u["sadakat"] = 60.0
	u["eski"] = f
	var m := "%s, %s'i terk edip %s saflarına geçti (%s)." % [eski, _ad(f), _ad(g), oyun.uye_rutbe_ad(u)]
	if sat and r0 in ["kaptan", "ikinci", "danisman"]:
		var hedef: Array = oyun.bolge.keys().filter(func(id): return oyun.hakim_of(id) == f)
		if not hedef.is_empty():
			var id: String = hedef[oyun.rng.randi() % hedef.size()]
			oyun.add_inf(oyun.bolge[id], g, 9.0)
			m += " Üstelik %s'daki sırları satmış!" % oyun.harita.bolgeler[id]["ad"]
			oyun.gerginlik.ekle(g, f, 2.5, "ihanet")
	oyun.kayit(m, "warn")

func _afaroz_ay(f: String) -> void:
	for u in oyun.uyeler:
		if u["fak"] != f or u["durum"] != "afaroz" or oyun.rng.randf() > 0.25:
			continue
		if oyun.rng.randf() < 0.5:
			var adaylar: Array = oyun.NPC.filter(func(x): return x != f)
			var g: String = adaylar[oyun.rng.randi() % adaylar.size()]
			u["fak"] = g
			u["rutbe"] = "asker"
			u["durum"] = "aktif"
			u["sadakat"] = 55.0
			oyun.kayit("Afaroz edilen %s, %s'e sığındı." % [u["ad"], _ad(g)], "info")
		else:
			u["durum"] = "olu"   # sokaklarda kayboldu

# ---------- kadro: terfi, işe alım, işten çıkarma ----------
func _kadro(f: String) -> void:
	var d: Dictionary = fk(f)
	var say := bolge_say(f)
	var hedef_kap := clampi(2 + say, 2, 6)
	var hedef_ask := clampi(2 + 3 * say, 3, 14)
	if uyeler(f, "don").is_empty():
		var ik: Array = uyeler(f, "ikinci")
		if not ik.is_empty():
			ik[0]["rutbe"] = "don"
			oyun.kayit("%s: %s yeni %s oldu." % [_ad(f), ik[0]["ad"], oyun.RUTBE[f]["don"]], "warn")
		else:
			oyun.uye_yarat(f, "don")
	if uyeler(f, "ikinci").is_empty():
		var kap: Dictionary = _en_iyi(uyeler(f, "kaptan"))
		if not kap.is_empty():
			kap["rutbe"] = "ikinci"
			oyun.kayit("%s: %s %s oldu." % [_ad(f), kap["ad"], oyun.RUTBE[f]["ikinci"]], "info")
		else:
			oyun.uye_yarat(f, "ikinci")
	if uyeler(f, "danisman").is_empty():
		var ask0: Dictionary = _en_iyi(uyeler(f, "asker"))
		if not ask0.is_empty():
			ask0["rutbe"] = "danisman"
		else:
			oyun.uye_yarat(f, "danisman")
	if uyeler(f, "kaptan").size() < hedef_kap and d["kasa"] > 100.0:
		var ask: Dictionary = _en_iyi(uyeler(f, "asker"))
		if not ask.is_empty():
			ask["rutbe"] = "kaptan"
			oyun.kayit("%s: %s kaptanlığa terfi etti." % [_ad(f), ask["ad"]], "info")
	var yeni := 0
	while uyeler(f, "asker").size() < hedef_ask and d["kasa"] > 120.0 and yeni < 2:
		oyun.uye_yarat(f, "asker")
		d["kasa"] -= 60.0
		yeni += 1
	var asker: Array = uyeler(f, "asker")
	if asker.size() > hedef_ask + 2 and d["kasa"] < 0.0:
		_sec(asker)["durum"] = "ayrildi"

# ---------- barış & yeni savaşlar ----------
func _baris_ve_savas() -> void:
	for i in oyun.NPC.size():
		for j in range(i + 1, oyun.NPC.size()):
			var a: String = oyun.NPC[i]
			var b: String = oyun.NPC[j]
			if oyun.gerginlik.savasta(a, b):
				var zayif: String = a if kuvvet(a) < kuvvet(b) else b
				var dz: Dictionary = fk(zayif)
				var p := 0.1
				if dz["moral"] < 35.0 or dz["kasa"] < -100.0:
					p = 0.4
				if oyun.rng.randf() < p:
					oyun.gerginlik.baris(a, b)
	for f in oyun.NPC:
		var d: Dictionary = fk(f)
		var don: Array = uyeler(f, "don")
		if don.is_empty() or d["moral"] < 40.0 or d["kasa"] < 200.0 or don[0]["hirs"] < 40.0:
			continue
		var hedef := ""
		var en := 1e9
		for g in oyun.NPC:
			if g != f and not oyun.gerginlik.savasta(f, g) and kuvvet(g) < en and _komsu_mu(f, g):
				en = kuvvet(g)
				hedef = g
		if hedef != "" and oyun.rng.randf() < 0.2:
			oyun.gerginlik.ekle(f, hedef, 99.0, "%s'in genişleme hırsı" % _ad(f))

# ---------- oyuncu ile barış ----------
const BARIS_BEDEL := 250.0

func baris_teklif(f: String) -> Dictionary:
	if not oyun.gerginlik.savasta("oyuncu", f):
		return {"ok": false, "m": "%s ile savaşta değilsin." % _ad(f)}
	if not oyun.harcama(BARIS_BEDEL, "kirli", "Diplomasi"):
		return {"ok": false, "m": "Arabuluculuk hediyesi için $%d kirli para lazım." % int(BARIS_BEDEL)}
	var d: Dictionary = fk(f)
	var p: float = 0.35 + (0.25 if d["moral"] < 40.0 else 0.0) + (0.1 if d["kasa"] < 0.0 else 0.0) - oyun.ofke[f] / 200.0
	if oyun.rng.randf() < p:
		oyun.gerginlik.baris("oyuncu", f)
		oyun.ofke[f] *= 0.5
		return {"ok": true, "m": "%s barışa razı oldu. Savaş bitti." % _ad(f)}
	return {"ok": false, "m": "%s teklifi reddetti; hediyeni cebine koydu." % _ad(f)}

# ---------- diplomasi: ittifak, hediye ----------
const ITTIFAK_BEDEL := 400.0
const ITTIFAK_SURE := 60 * 1440
const HEDIYE_BEDEL := 120.0

func ittifak_var(f: String) -> bool:
	return oyun.ittifak.get(f, 0) > oyun.t

func ittifak_teklif(f: String) -> Dictionary:
	if ittifak_var(f):
		return {"ok": false, "m": "%s ile zaten ittifaktasın." % _ad(f)}
	if oyun.gerginlik.savasta("oyuncu", f):
		return {"ok": false, "m": "Savaştayken ittifak olmaz; önce barış yap."}
	if oyun.ofke[f] >= 45.0:
		return {"ok": false, "m": "%s sana çok öfkeli; elçini içeri almadı. Önce hediye gönder." % _ad(f)}
	if not oyun.harcama(ITTIFAK_BEDEL, "kirli", "Diplomasi"):
		return {"ok": false, "m": "İttifak hediyesi için $%d kirli para lazım." % int(ITTIFAK_BEDEL)}
	var k: float = oyun.ozet.get("stat", {}).get("karizma", 5)
	var p: float = clampf(0.3 + k * 0.03 + (0.15 if oyun.gerginlik.gerginlik("oyuncu", f) < 3.0 else 0.0) - oyun.ofke[f] / 150.0, 0.1, 0.85)
	if oyun.rng.randf() < p:
		oyun.ittifak[f] = oyun.t + ITTIFAK_SURE
		oyun.ofke[f] *= 0.5
		oyun.kayit("İTTİFAK: %s ile 2 ay sürecek bir anlaşma yaptın. Seni sıkıştırmayacak; ama mahallesine girersen bozulur." % _ad(f), "good")
		return {"ok": true, "m": "%s ittifakı kabul etti (60 gün)." % _ad(f)}
	return {"ok": false, "m": "%s teklifi geri çevirdi; hediyeni cebine koydu." % _ad(f)}

func hediye(f: String) -> Dictionary:
	if not oyun.harcama(HEDIYE_BEDEL, "kirli", "Diplomasi"):
		return {"ok": false, "m": "Hediye için $%d kirli para lazım." % int(HEDIYE_BEDEL)}
	oyun.ofke[f] = maxf(0.0, oyun.ofke[f] - 12.0)
	return {"ok": true, "m": "%s hediyeni beğendi: öfke −12." % _ad(f)}

# Aylık: süre biter ya da müttefikin mahallesine girersen ittifak bozulur; müttefik ara sıra küçük pay gönderir.
func _ittifak_ay(f: String) -> void:
	if not oyun.ittifak.has(f):
		return
	if oyun.ittifak[f] <= oyun.t:
		oyun.ittifak.erase(f)
		oyun.kayit("%s ile ittifak süresi doldu." % _ad(f), "info")
		return
	for id in oyun.bolge:
		if oyun.hakim_of(id) == f and oyun.bolge[id]["inf"].get("oyuncu", 0.0) > 15.0:
			oyun.ittifak.erase(f)
			oyun.ofke[f] = minf(100.0, oyun.ofke[f] + 20.0)
			oyun.kayit("%s, mahallesine girdiğin için ittifakı bozdu!" % _ad(f), "bad")
			return
	if oyun.rng.randf() < 0.5:
		oyun.kal("İttifak hediyesi")
		oyun.kirli += 40.0
		oyun.kayit("%s müttefik payı olarak $40 gönderdi." % _ad(f), "good")

# Panel özeti
func ozet(f: String) -> String:
	var d: Dictionary = fk(f)
	var sv: Array = []
	for g in oyun.NPC + ["oyuncu"]:
		if g != f and oyun.gerginlik.savasta(f, g):
			sv.append(_ad(g) if g != "oyuncu" else "SEN")
	return "Adam %d · mahalle %d · kasa $%d · moral %d%s" % [oyun.aile_uyeleri(f).size(), bolge_say(f), int(d["kasa"]), int(d["moral"]), (" · SAVAŞTA: " + ", ".join(sv)) if not sv.is_empty() else " · barışta"]

# Mahallesi kalmayan / bir mahalleye sıkışan aile kasası ve morali yerindeyse güçlünün en zayıf mahallesine saldırıp geri dönmeyi dener.
func _geri_donus() -> void:
	var en := ""
	for f in oyun.NPC:
		if en == "" or bolge_say(f) > bolge_say(en):
			en = f
	if bolge_say(en) < 3:
		return
	for f in oyun.NPC:
		if f == en or bolge_say(f) > 1 or fk(f)["kasa"] < 300.0 or oyun.rng.randf() > 0.3:
			continue
		var h: Array = oyun.bolge.keys().filter(func(id): return oyun.hakim_of(id) == en)
		var id: String = h[0]
		for x in h:
			if oyun.bolge[x]["inf"].get(en, 0.0) < oyun.bolge[id]["inf"].get(en, 0.0):
				id = x
		oyun.add_inf(oyun.bolge[id], f, 10.0)
		fk(f)["kasa"] -= 200.0
		fk(f)["moral"] = minf(100.0, fk(f)["moral"] + 8.0)
		oyun.kayit("%s toparlanıyor: %s'daki adamlarını yeniden örgütledi." % [_ad(f), oyun.harita.bolgeler[id]["ad"]], "info")
		oyun.gerginlik.ekle(f, en, 3.0, "geri dönüş")

# Binanın kalıcı haraççısı: o mahalleye hâkim ailenin bir kaptanı/askeri. Ölür/ayrılırsa en az yüklü adam atanır.
func haracci(i: int) -> Dictionary:
	var r: Dictionary = oyun.isy.get(i, {})
	var f: String = oyun.kontrol(i)
	if r.is_empty() or f == "" or not oyun.FAK.has(f) or f == "oyuncu" or f == "sahip" or f == "haraci":
		return {}
	var u: Dictionary = oyun.uye(r.get("hc", -1))
	if not u.is_empty() and u["durum"] == "aktif" and u["fak"] == f and u["rutbe"] in ["kaptan", "asker"]:
		return u
	var aday: Array = uyeler(f, "kaptan")
	if aday.is_empty():
		aday = uyeler(f, "asker")
	if aday.is_empty():
		return {}
	var yuk := {}
	for k in oyun.isy:
		var hc: int = oyun.isy[k].get("hc", -1)
		yuk[hc] = yuk.get(hc, 0) + 1
	var en: Dictionary = aday[0]
	for x in aday:
		if yuk.get(x["uid"], 0) < yuk.get(en["uid"], 0):
			en = x
	r["hc"] = en["uid"]
	return en

# Haraççı binada kalıcı durmaz: haftada bir kendi günü, 10:00-12:00 arası uğrar.
const TUR_GUN := 7
const TUR_SAAT := [10.0, 12.0]

func _tur_gunu(i: int) -> int:
	return absi(hash(i * 31 + 7)) % TUR_GUN

func ziyarette(i: int) -> bool:
	var saat: float = (oyun.t % oyun.DAY) / 60.0
	return int(oyun.t / oyun.DAY) % TUR_GUN == _tur_gunu(i) and saat >= TUR_SAAT[0] and saat < TUR_SAAT[1]

# Sonraki uğrama kaç gün sonra (0 = bugün)
func sonraki_gun(i: int) -> int:
	var saat: float = (oyun.t % oyun.DAY) / 60.0
	var d: int = (_tur_gunu(i) - int(oyun.t / oyun.DAY)) % TUR_GUN
	if d < 0:
		d += TUR_GUN
	if d == 0 and saat >= TUR_SAAT[1]:
		d = TUR_GUN
	return d

# ---------- aktif ailer: genişleme, sokak hayatı, oyuncuya baskı ----------
func _komsu_mu(a: String, b: String) -> bool:
	for id in oyun.bolge:
		if oyun.hakim_of(id) == b:
			for n in oyun.KOMSU[id]:
				if oyun.hakim_of(n) == a:
					return true
	return false

# Güçlü, kasası dolu aile komşu mahallelerde sürekli nüfuz kazanır; zayıfın mahallesini kemirir.
func _genislet(f: String) -> void:
	var d: Dictionary = fk(f)
	if d["kasa"] < 150.0 or d["moral"] < 35.0 or uyeler(f, "don").is_empty():
		return
	var adaylar: Array = []
	for id in oyun.bolge:
		var hk: String = oyun.hakim_of(id)
		if hk == f:
			continue
		var komsu := false
		for n in oyun.KOMSU[id]:
			if oyun.hakim_of(n) == f:
				komsu = true
		if not komsu:
			continue
		var zayif: float = 1.0 + (3.0 if hk == "" else 3.0 / (1.0 + oyun.bolge[id]["inf"].get(hk, 0.0) / 25.0))
		if hk == "oyuncu":
			continue   # oyuncuya baskı ayrı (_baski)
		if hk != "" and oyun.hqb.get(hk, "") == id:
			continue   # başka ailenin karargâh mahallesi: NPC'ler birbirini yok edemez
		adaylar.append([id, zayif])
	if adaylar.is_empty() or oyun.rng.randf() > (0.55 * oyun.FAK[f]["saldirgan"] + 0.2) * tempo():
		return
	var top := 0.0
	for a in adaylar:
		top += a[1]
	var r: float = oyun.rng.randf() * top
	var id2: String = adaylar[0][0]
	for a in adaylar:
		r -= a[1]
		if r <= 0.0:
			id2 = a[0]
			break
	var hk2: String = oyun.hakim_of(id2)
	var kazan: float = 5.0 + oyun.rng.randf() * 7.0 + kuvvet(f) / 6.0
	oyun.add_inf(oyun.bolge[id2], f, kazan)
	d["kasa"] -= 40.0
	if hk2 != "" and oyun.FAK.has(hk2):
		oyun.gerginlik.ekle(f, hk2, 3.0 + kazan / 3.0, "%s'a göz dikti" % oyun.harita.bolgeler[id2]["ad"])
		# yıkma: hedef ailenin adamlarına saldırı
		if oyun.rng.randf() < 0.35:
			var l := _kayip(hk2, 1 + oyun.rng.randi() % 2, 0.6)
			if l > 0:
				oyun.kayit("%s, %s'in %d adamını sokakta devirdi." % [_ad(f), _ad(hk2), l], "info")

# Her ay sokakta kan akar: kimi ölür, kimi kaçar, yenisi gelir; aileler hiç aynı kalmaz.
func _sokak_hayati(f: String) -> void:
	for u in uyeler(f):
		if u["rutbe"] == "don":
			continue
		var p := 0.05 if u["rutbe"] == "asker" else (0.025 if u["rutbe"] == "kaptan" else 0.012)
		if oyun.rng.randf() >= p:
			continue
		var r: float = oyun.rng.randf()
		if r < 0.55:
			if u["rutbe"] == "asker":
				u["durum"] = "olu"
			else:
				oyun.uye_oldu(u["uid"], "sokakta vurularak öldürüldü")
			fk(f)["kayip"] += 1
		elif r < 0.8:
			u["durum"] = "ayrildi"
		elif u["rutbe"] != "asker":
			_firar(f, u, true)
	# kadro çok daralınca aile devşirir (yeni yüzler)
	var say := uyeler(f, "asker").size()
	if say < 3 and fk(f)["kasa"] > 60.0:
		for k in 2:
			oyun.uye_yarat(f, "asker")
		fk(f)["kasa"] -= 80.0

# Oyuncu bir yerde nüfuz kuruyorsa, saldırgan aileler onu sıkıştırır: nüfuz kemirir, gerginlik yükseltir, savaş açar.
func _baski(f: String) -> void:
	if ittifak_var(f) or oyun.koz_k.kalkan_var(f) or oyun.ilgi_k.sakin():
		return
	var d: Dictionary = fk(f)
	if d["kasa"] < 100.0 or d["moral"] < 30.0:
		return
	var hedefler: Array = []
	for id in oyun.bolge:
		if oyun.bolge[id]["inf"].get("oyuncu", 0.0) > 5.0 and oyun.hakim_of(id) != f:
			var komsu: bool = oyun.bolge[id]["inf"].get(f, 0.0) > 0.0
			for n in oyun.KOMSU[id]:
				if oyun.hakim_of(n) == f:
					komsu = true
			if komsu:
				hedefler.append(id)
	if hedefler.is_empty():
		return
	var p: float = clampf(0.25 * oyun.FAK[f]["saldirgan"] * (1.0 + oyun.ofke[f] / 40.0) * tempo(), 0.05, 0.85)
	if oyun.rng.randf() >= p:
		return
	var id: String = hedefler[oyun.rng.randi() % hedefler.size()]
	var b: Dictionary = oyun.bolge[id]
	var kazan: float = maxf(2.0, 6.0 + oyun.rng.randf() * 5.0 - 1.8 * b["garnizon"])
	oyun.add_inf(b, f, kazan)
	b["huzur"] = maxf(0.0, b["huzur"] - 6.0)
	oyun.ofke[f] = minf(100.0, oyun.ofke[f] + 6.0)
	d["kasa"] -= 30.0
	oyun.gerginlik.ekle(f, "oyuncu", 4.0, "%s'daki adamlarını sıkıştırdı" % oyun.harita.bolgeler[id]["ad"])
	oyun.kayit("%s seni sıkıştırıyor: %s'da adamların baskı altında." % [_ad(f), oyun.harita.bolgeler[id]["ad"]], "bad")
