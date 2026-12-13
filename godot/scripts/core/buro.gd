extends RefCounted
# Yazıhane ve uzman kadro. Ev yazıhane değildir: sahip olduğun (ya da kiraladığın) bir dükkânı parayla yazıhaneye
# çevirirsin. Adamlarına görev vermek, uzman tutmak ve mobilya düzenlemek yazıhaneden yürür.
# Uzmanlar: muhasebeci (işletme kasalarını toplar, gelire bonus), avukat (dosya, tutukluluk, aklama),
# ticaretçi (mal alımı, raf, depo satışı, hat masrafı). Yetenekli olan nadir ve pahalıdır; bazıları bir ailenin köstebeğidir.
#
# Durum oyun.buro: {yzh, uz {rol: kişi}, aday {rol: [kişi]}, aday_t, kb {isy: birikmiş kasa}}
# Kişi: {ad, yet, dur (dürüstlük), sad, agiz, maas, ajan ("" | aile), ref (referans bakıldı), not, t}

const YZH_UCRET := 400
const REF_UCRET := 40
const KASA_ERIME := 0.015      # toplanmayan dükkân kasası günde bu kadar erir (kayıp, el altından alınan)
const KASA_MAX_GUN := 20       # dükkân kasası en çok bu kadar günlük geliri biriktirir
const ROL := {
	"muhasebeci": {"ad": "Muhasebeci", "ac": "İşletmelerinin kasasını her gün kendisi toplar, defteri düzenler: gelire bonus. Dürüst değilse biraz çalar."},
	"avukat": {"ad": "Avukat", "ac": "Dosyanı inceltir (polis araması daha hızlı düşer), tutuklu adamlarını erken çıkarır, aklamanın kesintisini düşürür."},
	"ticaretci": {"ad": "Ticaret müdürü", "ac": "Mal alımını, rafları, depodaki malın satışını ve hat masraflarını üstlenir. Sen uğraşmazsın."},
}
const ADLAR := ["Abe", "Morris", "Leo", "Irving", "Sol", "Herman", "Walter", "Edgar", "Clarence", "Otto", "Vincent", "Louis", "Harold", "Felix", "Ruth", "Esther"]
const SOYLAR := ["Weiss", "Goldberg", "Kaplan", "Fitzgerald", "Lombardi", "Brennan", "Novak", "Sutter", "Hale", "Mancuso", "Pryor", "Lindqvist", "Adler", "Corbett"]
const NOTLAR := {
	"muhasebeci": ["Eskiden bir bankada veznedardı.", "Rakamları ezbere bilir, kimseye güvenmez.", "Bir şirketin defterlerini 'düzelttiği' söylenir.", "Vergi dairesinden emekli."],
	"avukat": ["Hâkimlerle briç oynar.", "Baroya kaydı askıda ama işini bilir.", "Bir zamanlar savcılık yaptı.", "Adliyenin arka kapısını tanır."],
	"ticaretci": ["Toptancı halinde büyüdü.", "Demiryolu yük bürosunda çalıştı.", "Her dükkâncının adını bilir.", "İskelede mal kantarcısıydı."],
}

var o: Node

func _init(oyun: Node) -> void:
	o = oyun

func yeni() -> Dictionary:
	return {"yzh": -1, "uz": {}, "aday": {}, "aday_t": 0, "kb": {}}

func _d() -> Dictionary:
	if o.buro.is_empty():
		o.buro = yeni()
	return o.buro

# ---------- yazıhane ----------
func yazihane() -> int:
	var y: int = int(_d()["yzh"])
	if y >= 0 and (not o.isy.has(y) or not o.isy[y]["sahip"]):
		_d()["yzh"] = -1   # elden çıktı
		return -1
	return y

func yazihane_var() -> bool:
	return yazihane() >= 0

func cevrilebilir(i: int) -> bool:
	if not o.isy.has(i) or i == o._ev:
		return false
	var r: Dictionary = o.isy[i]
	return not r.get("bos", false) and r["sahip"] and not r.has("kiraci") and r["tur"] != "konut"

func yazihane_kur(i: int) -> Dictionary:
	if not cevrilebilir(i):
		return o.hata("Yazıhane için kendi işlettiğin bir dükkân lazım (satın al ya da kirala).")
	if yazihane() == i:
		return o.hata("Burası zaten yazıhanen.")
	if not o.harcama(YZH_UCRET, "temiz", "Yazıhane tadilatı"):
		return o.hata("Tadilat için %s temiz para lazım." % o.para(YZH_UCRET))
	var eski := yazihane()
	if eski >= 0:
		o.isy[eski].erase("yazihane")
	_d()["yzh"] = i
	o.isy[i]["yazihane"] = true
	o.degisti.emit()
	return o.tamam("%s artık yazıhanen: dükkân kapandı, arka oda masan oldu. Adamlarına buradan görev verir, uzman tutarsın." % o.harita.yerler[i]["ad"])

# ---------- dükkân kasaları (muhasebeci yoksa sen toplarsın) ----------
# oyun._gun sahip olunan işyerinin günlük gelirini buraya bırakır.
func gelir_birak(i: int, x: float, et: String) -> void:
	var m := uzman("muhasebeci")
	if not m.is_empty():
		var calar: float = (100.0 - m["dur"]) / 100.0 * 0.10
		var bonus: float = 1.0 + m["yet"] * 0.0015
		o.yasal(x * bonus * (1.0 - calar), et)
		m["calinan"] = float(m.get("calinan", 0.0)) + x * calar
		return
	var kb: Dictionary = _d()["kb"]
	var k := str(i)
	kb[k] = minf(float(kb.get(k, 0.0)) + x, x * KASA_MAX_GUN)

func kasa(i: int) -> float:
	return float(_d()["kb"].get(str(i), 0.0))

func kasa_topla(i: int) -> Dictionary:
	var x := kasa(i)
	if x < 1.0:
		return o.hata("Kasada toplanacak para yok.")
	_d()["kb"].erase(str(i))
	o.yasal(x, "İşletme kasası · " + str(o.harita.yerler[i]["ad"]))
	o.degisti.emit()
	return o.tamam("%s kasasından %s aldın." % [o.harita.yerler[i]["ad"], o.para(x)])

func kasa_toplam() -> float:
	var s := 0.0
	for k in _d()["kb"]:
		s += float(_d()["kb"][k])
	return s

# ---------- uzmanlar ----------
func uzman(rol: String) -> Dictionary:
	return _d()["uz"].get(rol, {})

func _kisi(rol: String) -> Dictionary:
	var r: RandomNumberGenerator = o.rng
	var yet: int = clampi(int(18.0 + pow(r.randf(), 1.7) * 80.0), 10, 98)   # iyisi nadir
	var dur: int = clampi(20 + r.randi() % 76, 10, 98)
	var p := {
		"rol": rol, "ad": "%s %s" % [ADLAR[r.randi() % ADLAR.size()], SOYLAR[r.randi() % SOYLAR.size()]],
		"yet": yet, "dur": dur, "sad": 45 + r.randi() % 40, "agiz": 25 + r.randi() % 70,
		"ajan": "", "ref": false, "not": NOTLAR[rol][r.randi() % NOTLAR[rol].size()], "t": o.t,
	}
	p["maas"] = int(round((50.0 + pow(yet, 1.45) * 0.55) / 5.0) * 5.0)
	if r.randf() < 0.14:
		p["ajan"] = o.NPC[r.randi() % o.NPC.size()]
	return p

func adaylar(rol: String) -> Array:
	if _d()["aday"].is_empty():
		_adaylari_yenile()   # ilk bakış
	return _d()["aday"].get(rol, [])

func _adaylari_yenile() -> void:
	var d := _d()
	d["aday_t"] = o.t
	for rol in ROL:
		var l: Array = []
		var n: int = [0, 1, 1, 2, 2, 3][o.rng.randi() % 6]   # bazen kimse yok
		for k in n:
			l.append(_kisi(rol))
		d["aday"][rol] = l

# Aday hakkında söylenen: referans bakılmadıysa dürüstlük kabaca bilinir.
func dur_yazi(p: Dictionary) -> String:
	if p["ref"]:
		return str(p["dur"])
	var v: int = p["dur"]
	return "dürüst görünüyor" if v >= 65 else ("bilinmiyor" if v >= 40 else "gözleri kaçamak")

func referans(rol: String, n: int) -> Dictionary:
	var l := adaylar(rol)
	if n < 0 or n >= l.size():
		return o.hata("Aday yok.")
	var p: Dictionary = l[n]
	if p["ref"]:
		return o.hata("Referanslarına zaten baktırdın.")
	if not o.harcama(REF_UCRET, "kirli", "Referans araştırması"):
		return o.hata("Araştırma için %s kirli para lazım." % o.para(REF_UCRET))
	p["ref"] = true
	var m := "%s araştırıldı: dürüstlük %d." % [p["ad"], p["dur"]]
	if p["ajan"] != "":
		if o.rng.randf() < 0.75:
			p["ajan_bilinen"] = true
			m += " DİKKAT: %s ile bağlantısı var — köstebek olabilir!" % o.hakim_ad(p["ajan"])
		else:
			m += " Temiz görünüyor."
	else:
		m += " Kimseyle bağlantısı yok."
	o.degisti.emit()
	return o.tamam(m)

func ise_al(rol: String, n: int) -> Dictionary:
	if not yazihane_var():
		return o.hata("Uzman tutmak için önce bir yazıhanen olmalı.")
	var l := adaylar(rol)
	if n < 0 or n >= l.size():
		return o.hata("Aday yok.")
	var p: Dictionary = l[n]
	if not o.harcama(p["maas"], "temiz", "Uzman maaşı"):
		return o.hata("İlk ayın maaşı için %s temiz para lazım." % o.para(p["maas"]))
	var eski := uzman(rol)
	_d()["uz"][rol] = p
	p["bas"] = o.t
	p["maas_t"] = o.t
	l.remove_at(n)
	var m := "%s %s olarak işe başladı." % [p["ad"], ROL[rol]["ad"].to_lower()]
	if not eski.is_empty():
		m += " %s yolcu edildi." % eski["ad"]
	if rol == "ticaretci" and o.tic.get("sevkiyatci", false):
		o.tic["sevkiyatci"] = false
		m += " Sevkiyatçıya gerek kalmadı."
	o.degisti.emit()
	return o.tamam(m)

func kov(rol: String) -> Dictionary:
	var p := uzman(rol)
	if p.is_empty():
		return o.hata("Kimse yok.")
	_d()["uz"].erase(rol)
	if p["ajan"] == "" and p["agiz"] < 45 and o.rng.randf() < 0.3:
		o.arama = clampf(o.arama + 5.0, 0.0, 100.0)
		o.kayit("Kovduğun %s ağzını tutamadı: birkaç şey polise ulaşmış." % p["ad"], "bad")
	o.degisti.emit()
	return o.tamam("%s ile yollar ayrıldı." % p["ad"])

# Avukat etkileri (oyun ve diğer modüller okur)
func aklama_indirim() -> float:
	var p := uzman("avukat")
	return 0.0 if p.is_empty() else p["yet"] / 100.0 * 0.08

func hat_indirim() -> float:
	var p := uzman("ticaretci")
	return 0.0 if p.is_empty() else p["yet"] / 100.0 * 0.4

# ---------- günlük ----------
func gun() -> void:
	var d := _d()
	if o.t - int(d["aday_t"]) >= 5 * o.DAY or d["aday"].is_empty():
		_adaylari_yenile()
	# toplanmayan kasalar erir
	for k in d["kb"].keys():
		var v: float = float(d["kb"][k]) * (1.0 - KASA_ERIME)
		if not o.isy.has(int(k)) or not o.isy[int(k)]["sahip"]:
			d["kb"].erase(k)
		else:
			d["kb"][k] = v
	# muhasebeci işe girince birikmiş kasaları da toplar
	var m := uzman("muhasebeci")
	if not m.is_empty() and not d["kb"].is_empty():
		var top := kasa_toplam()
		d["kb"].clear()
		o.yasal(top * (1.0 - (100.0 - m["dur"]) / 100.0 * 0.1), "Muhasebeci tahsilatı")
		o.kayit("%s dükkân kasalarını topladı: %s." % [m["ad"], o.para(top)], "good")
	_maaslar()
	_avukat_gun()
	_ticaret_gun()
	_kostebek_gun()

func _maaslar() -> void:
	var gun_ay: int = o.DAY * o.DAYS_PER_MONTH
	for rol in _d()["uz"].keys():
		var p: Dictionary = _d()["uz"][rol]
		if o.t - int(p["maas_t"]) < gun_ay:
			continue
		p["maas_t"] = int(p["maas_t"]) + gun_ay
		if not o.harcama(p["maas"], "temiz", "Uzman maaşı"):
			p["sad"] = int(p["sad"]) - 20
			o.kayit("%s maaşını alamadı (%s). Sabrı tükeniyor." % [p["ad"], o.para(p["maas"])], "warn")
			if p["sad"] < 25:
				_d()["uz"].erase(rol)
				o.kayit("%s istifa edip gitti." % p["ad"], "bad")
		else:
			p["sad"] = mini(95, int(p["sad"]) + 2)

func _avukat_gun() -> void:
	var p := uzman("avukat")
	if p.is_empty():
		return
	o.arama = maxf(0.0, o.arama - (0.3 + p["yet"] * 0.015))
	for g in o.gorevler:
		if g["gorev"] == "tutuklu" and not g.get("yarali", false) and g["bitis"] > o.t:
			g["bitis"] = maxi(o.t + 60, int(g["bitis"] - o.DAY * p["yet"] / 100.0 * 0.6))

# Ticaret müdürü: raflar, tedarik, depo satışı, güven bakımı. Dürüst değilse alımlarda pay alır.
func _ticaret_gun() -> void:
	var p := uzman("ticaretci")
	if p.is_empty():
		return
	var T = o.tic_k
	var td: Dictionary = o.tic
	var yet: float = p["yet"]
	var calar: float = (100.0 - p["dur"]) / 100.0 * 0.08
	var ozet: Array = []
	# 1) güven bakımı: tanıdık esnafa uğrar
	for k in td.get("tanis", {}):
		if T._gun() - int(td["tanis"][k]["son"]) > 6:
			td["tanis"][k]["son"] = T._gun()
	# 2) boşalan raflar: önce depodan, yoksa tanıdık tedarikçiden doğrudan
	for i in o.isy:
		var r: Dictionary = o.isy[i]
		if not r["sahip"] or r.has("kiraci") or r.has("yazihane") or r.get("bos", false):
			continue
		var mal: String = T.mal_turu(i)
		if mal == "" or float(r.get("stok", 100.0)) >= 60.0:
			continue
		if T.adet("depo", mal) > 0:
			T.rafa_koy(i, "depo")
			continue
		var tam: int = T.raf_birim(i)
		var gerek := int(ceil(tam * (100.0 - float(r.get("stok", 100.0))) / 100.0))
		var en := -1
		for j in o.isy:
			if T.ticaret_dukkani(j) and T.tanis_var(j) and T.mal_turu(j) == mal and T.stok(j) > 0:
				if en < 0 or T.alis_fiyat(j) < T.alis_fiyat(en):
					en = j
		if en < 0:
			if yet >= 40.0 and o.rng.randf() < 0.3:
				_yeni_tedarikci(mal)
			continue
		var n: int = mini(gerek, T.stok(en))
		var bedel: float = ceilf(T.alis_fiyat(en) * n * (1.0 - yet / 100.0 * 0.12) * (1.0 + calar))
		if n <= 0 or not o.harcama(bedel, "temiz", "Ticaret müdürü alımı"):
			continue
		T._gunluk(en)["stok"] = T.stok(en) - n
		T._guven_ekle(en, 1.0)
		r["stok"] = minf(100.0, float(r.get("stok", 100.0)) + 100.0 * n / maxf(1.0, tam))
		ozet.append("%s rafı" % o.harita.yerler[i]["ad"])
	# 3) depodaki malı tanıdık alıcılara satar
	for mal in td.get("depo", {}).keys():
		if T.zincir_sayi(mal) > 0 and T.adet("depo", mal) < 30:
			continue   # kendi dükkânları için yedek tut
		for al in T.alicilar(mal):
			var n: int = mini(T.adet("depo", mal), int(al[2]))
			if n <= 0:
				continue
			var gelir := 0.0
			var G: Dictionary = T._gunluk(int(al[0]))
			for _k in n:
				gelir += T.alici_fiyat(int(al[0]), mal) * (1.0 + yet / 100.0 * 0.06)
				G["satilan"] = int(G["satilan"]) + 1
			gelir = floorf(gelir * (1.0 - calar))
			var kar: float = gelir - float(td["maliyet"].get(mal, 0.0)) * n
			T._koy("depo", mal, -n)
			o.kal("Ticaret müdürü satışı")
			o.temiz += gelir
			o.akl["yasal"] += maxf(0.0, kar)
			td["kar"] = float(td.get("kar", 0.0)) + kar
			ozet.append("%d %s satıldı" % [n, T.MALLAR[mal]["ad"]])
	p["calinan"] = float(p.get("calinan", 0.0)) + calar
	if not ozet.is_empty() and o.rng.randf() < 0.35:
		o.kayit("%s: %s." % [p["ad"], ", ".join(ozet.slice(0, 3))], "info")

func _yeni_tedarikci(mal: String) -> void:
	var T = o.tic_k
	for j in o.isy:
		if T.ticaret_dukkani(j) and not T.tanis_var(j) and T.mal_turu(j) == mal:
			if o.harcama(T.IKRAM, "temiz", "Tanışma ikramı"):
				o.tic["tanis"][str(j)] = {"guven": 18.0, "son": T._gun()}
				o.kayit("Ticaret müdürün yeni bir tedarikçi buldu: %s." % o.harita.yerler[j]["ad"], "info")
			return

# Köstebek: yazıhanendeki bilgiyi ailesine taşır. Muhbir ağın ya da şans onu ele verebilir.
func _kostebek_gun() -> void:
	for rol in _d()["uz"].keys():
		var p: Dictionary = _d()["uz"][rol]
		var f: String = p["ajan"]
		if f == "":
			continue
		if o.muhbir.get(f, 0) >= 2 and o.rng.randf() < 0.12:
			p["ajan_bilinen"] = true
			o.kayit("Muhbirin fısıldadı: %s (%s) aslında %s için çalışıyor!" % [p["ad"], ROL[rol]["ad"], o.hakim_ad(f)], "bad")
			o.degisti.emit()
			continue
		if o.rng.randf() > 0.06:
			continue
		o.ofke[f] = minf(100.0, o.ofke[f] + 3.0)
		match o.rng.randi() % 3:
			0:
				var harac: Array = o.isy.keys().filter(func(i): return o.isy[i]["haracli"] and not o.isy[i]["sahip"])
				if not harac.is_empty():
					var i: int = harac[o.rng.randi() % harac.size()]
					o.isy[i]["haracli"] = false
					o.isy[i]["birikim"] = 0.0
					o.kayit("%s esnafı birden haracı kesti; %s adamları tam toplama gününü biliyormuş." % [o.harita.yerler[i]["ad"], o.hakim_ad(f)], "bad")
			1:
				o.rakip_k.fk(f)["kasa"] += 80.0
				if rol == "muhasebeci":
					o.temiz = maxf(0.0, o.temiz - 60.0)
					o.kayit("Defterlerde açıklanamayan bir eksik var.", "warn")
			2:
				o.arama = clampf(o.arama + 4.0, 0.0, 100.0)
				o.kayit("Polis, yazıhanede konuşulan bir işten haberdar gibi.", "warn")

func kostebek_ele(rol: String) -> Dictionary:
	var p := uzman(rol)
	if p.is_empty() or not p.get("ajan_bilinen", false):
		return o.hata("Elinde kanıt yok.")
	_d()["uz"].erase(rol)
	o.ofke[p["ajan"]] = minf(100.0, o.ofke[p["ajan"]] + 8.0)
	o.ist_k.hq_ogren(p["ajan"], 2, true)
	o.degisti.emit()
	return o.tamam("%s sorguda çözüldü ve kapı dışarı edildi. Kaçmadan önce %s karargâhının yerini söyledi." % [p["ad"], o.hakim_ad(p["ajan"])])
