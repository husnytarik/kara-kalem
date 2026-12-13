extends RefCounted
# Emlak piyasası: mahalle fiyat endeksi, mülkün piyasa değeri, satış, kiraya verme, ipotek, bakım, tadilat, emlak vergisi.
# Genel durum oyun.eml içinde ("eml" anahtarıyla kaydedilir):
#   endeks {bolge: float}, gecmis {bolge: [haftalık endeks…]}, baski {bolge: float}, vergi_borc, vergi_gecik
# Mülke ait durum oyun.isy[i] içinde: bakim (0-100), seviye (0-3), kiraci {}, ipotek {}, aday_k [], alis, tadilat_bitis

const KOMISYON := 0.08          # simsar payı
const IPOTEK_ORAN := 0.5        # değerin yarısı kadar kredi
const IPOTEK_FAIZ := 0.08
const IPOTEK_TAKSIT := 20       # haftalık taksit sayısı
const IPOTEK_HACIZ := 3         # bu kadar taksit kaçarsa banka el koyar
const VERGI := 0.01             # aylık emlak vergisi (değerin)
const SEVIYE_AD := ["Sade", "Bakımlı", "Şık", "Gösterişli"]
const SEVIYE_MALIYET := [0.4, 0.7, 1.1]   # bir sonraki seviyeye geçiş (tür fiyatının katı)
const SEVIYE_GUN := [3, 5, 8]
const BAKIM_AZALMA := 1.6       # haftalık
const GECMIS_MAX := 26
const KIRACI_MESLEK := {
	"esnaf": ["bakkal", "terzi", "berber", "kunduracı", "saatçi", "tütüncü"],
	"eglence": ["meyhaneci", "lokantacı", "bilardo salonu işletmecisi", "dans salonu sahibi"],
	"luks": ["otelci", "kuyumcu", "moda evi sahibi", "lokanta zinciri"],
	"atolye": ["matbaacı", "tamirci", "marangoz", "döküm ustası"],
	"depo": ["nakliyeci", "toptancı", "demiryolu acentesi"],
	"konut": ["memur ailesi", "işçi ailesi", "dul kadın ve çocukları", "göçmen aile", "emekli kaptan"],
}

var o: Node
var rng := RandomNumberGenerator.new()

func _init(oyun: Node) -> void:
	o = oyun
	rng.seed = 7741

static func yeni() -> Dictionary:
	return {"endeks": {}, "gecmis": {}, "baski": {}, "vergi_borc": 0.0, "vergi_gecik": 0, "satis_kar": 0.0, "kira_gelir": 0.0}

# ---------- endeks ----------
func endeks(b: String) -> float:
	var e: Dictionary = o.eml["endeks"]
	if not e.has(b):
		e[b] = 1.0
	return float(e[b])

func hedef(b: String) -> float:
	var B: Dictionary = o.bolge[b]
	return 1.0 + (float(B["huzur"]) - 60.0) / 200.0 + (o.meslek.ekonomi() - 1.0) - (float(B["kor"]) - 30.0) / 400.0 + float(o.eml["baski"].get(b, 0.0))

func trend(b: String) -> float:
	var g: Array = o.eml["gecmis"].get(b, [])
	if g.size() < 2:
		return 0.0
	var eski: float = g[maxi(0, g.size() - 5)]
	return (endeks(b) - eski) / maxf(eski, 0.1)

# Oyuncu bir mahallede mülk alınca fiyatlar kıpırdar; satınca düşer.
func alim(b: String, x: float = 0.02) -> void:
	o.eml["baski"][b] = clampf(float(o.eml["baski"].get(b, 0.0)) + x, -0.15, 0.2)

# ---------- değer ----------
func _taban(i: int) -> float:
	var r: Dictionary = o.isy[i]
	if o.tezgah(i):
		return 300.0
	if r["tur"] == "konut":
		return 900.0
	return float(o.TURLER[r["tur"]]["fiyat"])

func bakim(r: Dictionary) -> float:
	return float(r.get("bakim", 85.0))

func seviye(r: Dictionary) -> int:
	return int(r.get("seviye", 0))

# Binanın kendisi (tapu): ilan fiyatı × bakım × tadilat.
func bina_degeri(i: int) -> float:
	var r: Dictionary = o.isy[i]
	return float(o.ilan_fiyat(i)) * (0.6 + 0.4 * bakim(r) / 100.0) * (1.0 + 0.12 * seviye(r))

# Çalışan işin değeri (peştamallık): haftalık gelir ve itibar.
func is_degeri(i: int) -> float:
	var r: Dictionary = o.isy[i]
	if r.get("bos", false) or r.has("kiraci"):
		return 0.0
	return float(o.haftalik(i)) * 8.0 * (0.5 + float(r.get("itibar", 50.0)) / 100.0)

func deger(i: int) -> float:
	var r: Dictionary = o.isy[i]
	var d := is_degeri(i)
	if not r.get("kira_mi", false):
		d += bina_degeri(i)
	return d

func net_deger(i: int) -> float:
	return deger(i) - float(o.isy[i].get("ipotek", {}).get("kalan", 0.0))

func satis_bedeli(i: int) -> int:
	return int(round(deger(i) * (1.0 - KOMISYON) - float(o.isy[i].get("ipotek", {}).get("kalan", 0.0))))

# Gelire etki: tadilat seviyesi, harap bina, süren tadilat.
func gelir_k(i: int) -> float:
	var r: Dictionary = o.isy[i]
	if o.t < int(r.get("tadilat_bitis", 0)):
		return 0.0
	var k := 1.0 + 0.15 * seviye(r)
	var bk := bakim(r)
	if bk < 40.0:
		k *= 0.7 + 0.3 * bk / 40.0
	return k

func kirada(i: int) -> bool:
	return o.isy.has(i) and o.isy[i].has("kiraci")

func portfoy() -> Array:
	var l: Array = []
	for i in o.isy:
		var r: Dictionary = o.isy[i]
		if r["sahip"] or r.get("elde", "") != "":
			l.append(i)
	return l

# ---------- satış ----------
func sat(i: int) -> Dictionary:
	var r: Dictionary = o.isy[i]
	if not r["sahip"] or r.get("bos", false):
		return o.hata("Bu yer senin değil.")
	if o.t < int(r.get("tadilat_bitis", 0)):
		return o.hata("Tadilat sürerken alıcı çıkmaz.")
	var f := satis_bedeli(i)
	if f <= 0:
		return o.hata("İpotek borcu değerinden fazla: önce borcu kapat.")
	var ad: String = o.harita.yerler[i]["ad"]
	var kira_mi: bool = r.get("kira_mi", false)
	o.kc_k.kapat(i, true)
	o.kal("Mülk satışı")
	o.temiz += f
	o.eml["satis_kar"] = float(o.eml["satis_kar"]) + f - float(r.get("alis", f))
	_sahipten_cik(i)
	r["esnaf"] = _isim(o.harita.yerler[i]["bolge"])
	alim(o.harita.yerler[i]["bolge"], -0.015)
	o.kayit("%s %s: %s (simsar payı ve ipotek düşüldü)." % [ad, "devredildi" if kira_mi else "satıldı", o.para(f)], "good")
	o.degisti.emit()
	return o.tamam("%s %s. Eline %s geçti." % [ad, "devredildi" if kira_mi else "satıldı", o.para(f)])

func _sahipten_cik(i: int) -> void:
	var r: Dictionary = o.isy[i]
	r["sahip"] = false
	r["haracli"] = false
	r["birikim"] = 0.0
	r["kira_mi"] = false
	for k in ["itibar", "fiyat", "personel", "olay", "stok", "ugrama", "oto_mal", "kiraci", "ipotek", "gizli", "adaylar", "aday_k", "alis", "pay", "tahsildar"]:
		r.erase(k)

func _isim(b: String) -> String:
	var st: Dictionary = preload("res://scripts/core/mahalle_stil.gd").al(b)
	var adlar: Array = st["ad"] if not (st["ad"] as Array).is_empty() else o.ISIMLER
	var soylar: Array = st["soy"] if not (st["soy"] as Array).is_empty() else ["Moran", "Rossi", "Cohen", "Walsh", "Novak", "Keller", "Byrne"]
	return "%s %s" % [adlar[rng.randi() % adlar.size()], soylar[rng.randi() % soylar.size()]]

# ---------- kiraya verme ----------
func kiraci_adaylari(i: int) -> Array:
	var r: Dictionary = o.isy[i]
	var hafta: int = o.t / (o.DAY * 7)
	if int(r.get("aday_k_h", -1)) == hafta and r.has("aday_k"):
		return r["aday_k"]
	var b: String = o.harita.yerler[i]["bolge"]
	var l: Array = []
	var n := 2 + rng.randi() % 2
	var meslekler: Array = KIRACI_MESLEK.get(r["tur"], KIRACI_MESLEK["esnaf"])
	for k in n:
		var guven := 20 + rng.randi() % 80
		# güvenilir kiracı daha az öder; riskli olan fazlasını vaat eder
		var kira := deger(i) * 0.012 * rng.randf_range(0.85, 1.2) * (1.25 - float(guven) / 250.0)
		l.append({"ad": _isim(b), "meslek": meslekler[rng.randi() % meslekler.size()], "guven": guven,
			"kira": maxi(3, int(round(kira))), "sure": [8, 12, 20][rng.randi() % 3]})
	r["aday_k"] = l
	r["aday_k_h"] = hafta
	return l

func kiraya_ver(i: int, idx: int) -> Dictionary:
	var r: Dictionary = o.isy[i]
	if not r["sahip"] or r.get("bos", false):
		return o.hata("Bu yer senin değil.")
	if r.get("kira_mi", false):
		return o.hata("Kiracı olduğun yeri başkasına kiralayamazsın.")
	if r.has("kiraci"):
		return o.hata("Zaten kirada.")
	if r.has("gizli"):
		return o.hata("Arka odadaki işi kapatmadan kiraya veremezsin.")
	var l := kiraci_adaylari(i)
	if idx < 0 or idx >= l.size():
		return o.hata("Aday bulunamadı.")
	var k: Dictionary = l[idx].duplicate()
	k["bas"] = o.t / o.DAY
	k["son"] = o.t / o.DAY
	k["gecik"] = 0
	k["odenen"] = 0
	r["kiraci"] = k
	var ps: Array = r.get("personel", [])
	if not ps.is_empty():
		o.kayit("%s: personel (%d kişi) yeni kiracıyla yoluna devam edecek; senin bordrondan çıktı." % [o.harita.yerler[i]["ad"], ps.size()], "info")
	r["personel"] = []
	l.remove_at(idx)
	o.kayit("%s: %s (%s) haftalık %s ile %d haftalığına kiracı oldu." % [o.harita.yerler[i]["ad"], k["ad"], k["meslek"], o.para(k["kira"]), k["sure"]], "good")
	o.degisti.emit()
	return o.tamam("%s kiracın oldu. Haftalık kira %s." % [k["ad"], o.para(k["kira"])])

func kiraci_cikar(i: int) -> Dictionary:
	var r: Dictionary = o.isy[i]
	if not r.has("kiraci"):
		return o.hata("Kiracı yok.")
	var k: Dictionary = r["kiraci"]
	var tazmin := 0
	if int(k["gecik"]) == 0:
		tazmin = int(k["kira"]) * 2
		if not o.harcama(tazmin, "temiz", "Kiracı tahliyesi"):
			return o.hata("Sözleşmeyi bozmanın bedeli %s (iki haftalık kira)." % o.para(tazmin))
	r.erase("kiraci")
	r["ugrama"] = o.t / o.DAY
	o.kayit("%s: %s çıkarıldı%s. İşletme yeniden senin elinde." % [o.harita.yerler[i]["ad"], k["ad"], (" (tazminat %s)" % o.para(tazmin)) if tazmin > 0 else ""], "info")
	o.degisti.emit()
	return o.tamam("%s çıktı. Personel tutup işi yeniden çevirmelisin." % k["ad"])

func _kiraci_hafta(i: int, r: Dictionary) -> void:
	var k: Dictionary = r["kiraci"]
	var ad: String = o.harita.yerler[i]["ad"]
	var gun: int = o.t / o.DAY
	var ode_p: float = 0.55 + float(k["guven"]) / 220.0
	if rng.randf() < ode_p:
		var x := float(k["kira"]) * (1 + int(k["gecik"]))
		o.yasal(x, "Kira geliri · " + ad)
		o.eml["kira_gelir"] = float(o.eml["kira_gelir"]) + x
		if int(k["gecik"]) > 0:
			o.kayit("%s: %s birikmiş kirayı da ödedi (%s)." % [ad, k["ad"], o.para(x)], "good")
		k["gecik"] = 0
		k["odenen"] = int(k["odenen"]) + 1
	else:
		k["gecik"] = int(k["gecik"]) + 1
		o.kayit("%s: kiracı %s kirayı ödemedi (%d hafta)." % [ad, k["ad"], k["gecik"]], "warn")
		if int(k["gecik"]) >= 3:
			r.erase("kiraci")
			r["bakim"] = maxf(0.0, bakim(r) - 10.0)
			o.kayit("%s: %s gece yarısı taşındı; üç haftalık kira ve kırık camlar bıraktı." % [ad, k["ad"]], "bad")
			return
	# özensiz kiracı binayı yıpratır
	r["bakim"] = maxf(0.0, bakim(r) - (100.0 - float(k["guven"])) / 60.0)
	if gun - int(k["bas"]) >= int(k["sure"]) * 7:
		if rng.randf() < 0.5 + float(k["guven"]) / 300.0:
			k["bas"] = gun
			o.kayit("%s: %s sözleşmeyi %d hafta uzattı." % [ad, k["ad"], k["sure"]], "info")
		else:
			r.erase("kiraci")
			o.kayit("%s: %s sözleşme bitince çıktı. Yer boş; yeni kiracı bul ya da işi kendin çevir." % [ad, k["ad"]], "info")

# ---------- ipotek ----------
func ipotek_tutar(i: int) -> int:
	return int(round(bina_degeri(i) * IPOTEK_ORAN))

func ipotek_al(i: int) -> Dictionary:
	var r: Dictionary = o.isy[i]
	if not r["sahip"] or r.get("bos", false) or r.get("kira_mi", false):
		return o.hata("Yalnızca tapusu sende olan yer ipotek edilir.")
	if r.has("ipotek"):
		return o.hata("Bu mülk zaten ipotekli.")
	if o.yol_k.sicil_kirli() and o.arama >= 50.0:
		return o.hata("Banka dosyanı duymuş: soruşturma altındakine kredi yok.")
	var x := ipotek_tutar(i)
	var top := x * (1.0 + IPOTEK_FAIZ)
	r["ipotek"] = {"ana": x, "kalan": top, "taksit": ceilf(top / IPOTEK_TAKSIT), "kacan": 0, "son": o.t / o.DAY}
	o.kal("İpotek kredisi")
	o.temiz += x
	o.kayit("%s ipotek edildi: %s kredi, %d hafta %s taksit." % [o.harita.yerler[i]["ad"], o.para(x), IPOTEK_TAKSIT, o.para(r["ipotek"]["taksit"])], "info")
	o.degisti.emit()
	return o.tamam("Banka %s verdi. Haftalık taksit %s; üç taksit kaçarsa mülke el konur." % [o.para(x), o.para(r["ipotek"]["taksit"])])

func ipotek_kapat(i: int) -> Dictionary:
	var r: Dictionary = o.isy[i]
	if not r.has("ipotek"):
		return o.hata("İpotek yok.")
	var k: float = ceilf(float(r["ipotek"]["kalan"]))
	if not o.harcama(k, "temiz", "İpotek taksiti"):
		return o.hata("Borcu kapatmak için %s temiz para lazım." % o.para(k))
	r.erase("ipotek")
	o.kayit("%s: ipotek kapandı, tapu temiz." % o.harita.yerler[i]["ad"], "good")
	o.degisti.emit()
	return o.tamam("İpotek kapandı.")

func _ipotek_hafta(i: int, r: Dictionary) -> void:
	var p: Dictionary = r["ipotek"]
	var ad: String = o.harita.yerler[i]["ad"]
	var x: float = minf(float(p["taksit"]), float(p["kalan"]))
	if o.harcama(x, "temiz", "İpotek taksiti"):
		p["kalan"] = float(p["kalan"]) - x
		p["kacan"] = 0
		if float(p["kalan"]) <= 0.5:
			r.erase("ipotek")
			o.kayit("%s: son ipotek taksiti ödendi, tapu temiz." % ad, "good")
		return
	p["kacan"] = int(p["kacan"]) + 1
	p["kalan"] = float(p["kalan"]) * 1.02   # gecikme faizi
	if int(p["kacan"]) >= IPOTEK_HACIZ:
		o.kc_k.kapat(i, true)
		_sahipten_cik(i)
		r["esnaf"] = "First Union Bankası"
		o.kayit("%s: %d taksit ödenmedi, banka mülke el koydu!" % [ad, IPOTEK_HACIZ], "bad")
	else:
		o.kayit("%s: ipotek taksiti (%s) ödenemedi. %d kez daha kaçarsa banka el koyar." % [ad, o.para(x), IPOTEK_HACIZ - int(p["kacan"])], "bad")

# ---------- bakım ve tadilat ----------
func tamir_bedeli(i: int) -> int:
	return int(ceil((100.0 - bakim(o.isy[i])) / 100.0 * _taban(i) * 0.3))

func tamir(i: int) -> Dictionary:
	var r: Dictionary = o.isy[i]
	var f := tamir_bedeli(i)
	if f <= 0:
		return o.hata("Bina zaten bakımlı.")
	if not o.harcama(f, "temiz", "Bakım onarım"):
		return o.hata("Tamir için %s temiz para lazım." % o.para(f))
	r["bakim"] = 100.0
	o.kayit("%s: badana, çatı, tesisat elden geçti (%s)." % [o.harita.yerler[i]["ad"], o.para(f)], "info")
	o.degisti.emit()
	return o.tamam("Bina yenilendi.")

func tadilat_bedeli(i: int) -> int:
	var s := seviye(o.isy[i])
	if s >= SEVIYE_MALIYET.size():
		return 0
	var sv: float = o.bolge[o.harita.yerler[i]["bolge"]]["servet"]
	return int(round(_taban(i) * SEVIYE_MALIYET[s] * (0.7 + 0.1 * sv)))

func tadilat(i: int) -> Dictionary:
	var r: Dictionary = o.isy[i]
	var s := seviye(r)
	if not r["sahip"] or r.get("bos", false):
		return o.hata("Bu yer senin değil.")
	if s >= SEVIYE_AD.size() - 1:
		return o.hata("Daha fazla süslenemez.")
	if o.t < int(r.get("tadilat_bitis", 0)):
		return o.hata("Tadilat zaten sürüyor.")
	if r.has("kiraci"):
		return o.hata("Kiracı varken tadilat yapılmaz.")
	var f := tadilat_bedeli(i)
	if not o.harcama(f, "temiz", "Tadilat"):
		return o.hata("Tadilat için %s temiz para lazım." % o.para(f))
	r["seviye"] = s + 1
	r["bakim"] = 100.0
	r["tadilat_bitis"] = o.t + SEVIYE_GUN[s] * o.DAY
	o.kayit("%s: tadilat başladı → %s (%d gün kapalı, %s)." % [o.harita.yerler[i]["ad"], SEVIYE_AD[s + 1], SEVIYE_GUN[s], o.para(f)], "info")
	o.degisti.emit()
	return o.tamam("Tadilat %d gün sürecek. Sonra gelir +%%%d, bir personel kadrosu daha." % [SEVIYE_GUN[s], 15 * (s + 1)])

# ---------- döngü ----------
func gun() -> void:
	var e: Dictionary = o.eml
	for b in o.bolge:
		var x := endeks(b)
		x += (hedef(b) - x) * 0.03 + rng.randf_range(-0.012, 0.012)
		e["endeks"][b] = clampf(x, 0.55, 1.8)
		e["baski"][b] = float(e["baski"].get(b, 0.0)) * 0.97
	var gun_no: int = o.t / o.DAY
	if gun_no % 7 != 0:
		return
	for b in o.bolge:
		var g: Array = e["gecmis"].get(b, [])
		g.append(snappedf(endeks(b), 0.001))
		if g.size() > GECMIS_MAX:
			g.remove_at(0)
		e["gecmis"][b] = g
	for i in o.isy.keys():
		var r: Dictionary = o.isy[i]
		if not r["sahip"] or r.get("bos", false):
			continue
		var once := bakim(r)
		r["bakim"] = maxf(0.0, once - BAKIM_AZALMA * (1.4 if r["tur"] in ["atolye", "depo"] else 1.0))
		if once >= 40.0 and r["bakim"] < 40.0:
			o.kayit("%s: bina yıpranıyor (bakım %d). Müşteri kaçar, değer düşer; tamir ettir." % [o.harita.yerler[i]["ad"], int(r["bakim"])], "warn")
		if r.has("kiraci"):
			_kiraci_hafta(i, r)
		if r.has("ipotek"):
			_ipotek_hafta(i, r)

func vergi_tutar() -> int:
	var top := 0.0
	for i in o.isy:
		var r: Dictionary = o.isy[i]
		if r["sahip"] and not r.get("bos", false) and not r.get("kira_mi", false):
			top += bina_degeri(i) * VERGI
	return int(round(top))

func ay() -> void:
	var e: Dictionary = o.eml
	var v := vergi_tutar() + int(ceil(float(e["vergi_borc"])))
	if v <= 0:
		return
	if o.harcama(v, "temiz", "Emlak vergisi"):
		e["vergi_borc"] = 0.0
		e["vergi_gecik"] = 0
		o.kayit("Emlak vergisi ödendi: %s." % o.para(v), "info")
		return
	e["vergi_borc"] = v * 1.1
	e["vergi_gecik"] = int(e["vergi_gecik"]) + 1
	o.kayit("Emlak vergisi (%s) ödenemedi; %%10 gecikme cezası eklendi." % o.para(v), "bad")
	if int(e["vergi_gecik"]) >= 3:
		var en := -1
		for i in o.isy:
			var r: Dictionary = o.isy[i]
			if r["sahip"] and not r.get("bos", false) and not r.get("kira_mi", false) and (en < 0 or bina_degeri(i) < bina_degeri(en)):
				en = i
		if en >= 0:
			o.kc_k.kapat(en, true)
			_sahipten_cik(en)
			o.isy[en]["esnaf"] = "Belediye (müzayede)"
			e["vergi_borc"] = 0.0
			e["vergi_gecik"] = 0
			o.kayit("Belediye vergi borcuna karşılık %s'a el koydu ve müzayedeye çıkardı!" % o.harita.yerler[en]["ad"], "bad")
