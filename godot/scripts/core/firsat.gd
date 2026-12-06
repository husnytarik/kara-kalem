extends RefCounted
# Süreli işler: haritada geri sayan fırsatlar ve süre tanıyan talepler (talepleri ilgi.gd üretir).
# Durum oyun.firsat içinde: {liste: [kayıt], seq, sonraki}. Kayıt: {id, tip: "firsat"|"talep", tur, bina,
# bas, son (oyun dakikası), olcek, bedel, aile}. Fırsata bas..son arasında binanın içinde (ya da adam yollayarak)
# yetişmek gerekir; sık sık aynı saate iki fırsat denk gelir.

# ad, anlatı, peşin (x ölçek), kasa ("temiz"/"kirli"/""), adam gönderilebilir mi
const FIRSAT := {
	"mal": {"ad": "Sahipsiz mal", "ac": "Bir hamal fısıldadı: kimsenin sormayacağı birkaç sandık satılıyor.", "pesin": 30, "kasa": "kirli", "adam": true},
	"yuk": {"ad": "Acele yük boşaltma", "ac": "Tüccarın malı yağmurda kalacak; elini çabuk tutana iyi para var.", "pesin": 0, "kasa": "", "adam": false},
	"muzayede": {"ad": "İcralık mal satışı", "ac": "İflas eden bir dükkânın malı yok pahasına gidecek. Nakit ve temiz para şart.", "pesin": 60, "kasa": "temiz", "adam": false},
	"tahsilat": {"ad": "Kaçan borçlu", "ac": "Borcunu takan biri bu gece şehirden gidiyor; alacaklı yarısını sana bırakıyor.", "pesin": 0, "kasa": "", "adam": true},
	"nobet": {"ad": "Dükkân nöbeti", "ac": "Esnaf camlarının indirileceğini duymuş; kapıda biri dursun istiyor.", "pesin": 0, "kasa": "", "adam": true},
}
const TALEP := {
	"mafya": "Aile haracı istiyor",
	"polis": "Komiser ifadeye çağırıyor",
	"rakip": "Rakip esnaf fiyat kırıyor",
}

var o: Node
var rng: RandomNumberGenerator

func _init(oyun: Node) -> void:
	o = oyun
	rng = oyun.rng

func yeni() -> Dictionary:
	return {"liste": [], "seq": 1, "sonraki": o.t + o.DAY + 600}

func liste() -> Array:
	return o.firsat["liste"]

func bul(id: int) -> Dictionary:
	for e in liste():
		if int(e["id"]) == id:
			return e
	return {}

func burada(i: int) -> Array:
	return liste().filter(func(e): return int(e["bina"]) == i)

func acik(e: Dictionary) -> bool:
	return o.t >= e["bas"] and o.t <= e["son"]

func ad(e: Dictionary) -> String:
	return TALEP[e["tur"]] if e["tip"] == "talep" else FIRSAT[e["tur"]]["ad"]

func yer_ad(e: Dictionary) -> String:
	return o.harita.yerler[int(e["bina"])]["ad"]

func saat_kisa(dk: int) -> String:
	var gun_farki: int = dk / o.DAY - o.t / o.DAY
	var on := "" if gun_farki <= 0 else ("yarın " if gun_farki == 1 else "%d gün sonra " % gun_farki)
	return "%s%02d:%02d" % [on, (dk % o.DAY) / 60, dk % 60]

func sure_yazi(dk: int) -> String:
	dk = maxi(0, dk)
	if dk >= o.DAY:
		return "%d gün %d sa" % [dk / o.DAY, (dk % o.DAY) / 60]
	if dk >= 60:
		return "%d sa %d dk" % [dk / 60, dk % 60]
	return "%d dk" % dk

func zaman_yazi(e: Dictionary) -> String:
	if e["tip"] == "talep":
		return "son: %s (%s kaldı)" % [saat_kisa(e["son"]), sure_yazi(e["son"] - o.t)]
	if o.t < e["bas"]:
		return "%s–%s (%s sonra)" % [saat_kisa(e["bas"]), saat_kisa(e["son"]), sure_yazi(e["bas"] - o.t)]
	return "ŞİMDİ · %s kaldı" % sure_yazi(e["son"] - o.t)

# ---------- yer seçimi ----------
func _konum() -> Vector3:
	if o.oyuncu_pos != Vector3.ZERO:
		return o.oyuncu_pos
	return o.harita.yerler[o._ev]["pos"] if o._ev >= 0 else o.harita.yerler[0]["pos"]

# Yürünerek yetişilebilecek yakınlıkta bir iş yeri.
func yakin_isyeri(disla: Array = [], en_cok: float = 230.0) -> int:
	var p := _konum()
	var adaylar: Array = []
	var yedek: Array = []
	for i in o.isy:
		if o.isy[i].get("bos", false) or disla.has(i) or not o.erisim(o.harita.yerler[i]["bolge"]):
			continue
		var d: float = p.distance_to(o.harita.yerler[i]["pos"])
		if d > 35.0 and d < en_cok:
			adaylar.append(i)
		yedek.append([d, i])
	if not adaylar.is_empty():
		return adaylar[rng.randi() % adaylar.size()]
	if yedek.is_empty():
		return -1
	yedek.sort_custom(func(a, b): return a[0] < b[0])
	return yedek[mini(yedek.size() - 1, rng.randi() % 4)][1]

# Yürüyüşün yaklaşık oyun dakikası (harita_oyuncu hızı 9 m/s).
func yol_dk(i: int) -> int:
	return int(_konum().distance_to(o.harita.yerler[i]["pos"]) * 1.35 / (9.0 * o.arac_k.hiz_carpan()) * o.DK_SN)

# ---------- üretim ve süre ----------
func ekle(e: Dictionary) -> Dictionary:
	e["id"] = o.firsat["seq"]
	o.firsat["seq"] += 1
	liste().append(e)
	return e

func uret() -> void:
	var cift: bool = rng.randf() < 0.4
	var turler: Array = FIRSAT.keys()
	var binalar: Array = []
	var secilen: Array = []
	for n in (2 if cift else 1):
		var i := yakin_isyeri(binalar)
		if i < 0:
			break
		var tur: String = turler[rng.randi() % turler.size()]
		turler.erase(tur)
		binalar.append(i)
		secilen.append([tur, i])
	if secilen.is_empty():
		return
	var yol := 0
	for s in secilen:
		yol = maxi(yol, yol_dk(s[1]))
	var bas: int = int(ceil((o.t + yol + 150 + rng.randi() % 240) / 60.0)) * 60
	var son: int = bas + 180
	var yazilar: Array = []
	for s in secilen:
		var e := ekle({"tip": "firsat", "tur": s[0], "bina": s[1], "bas": bas, "son": son, "olcek": 1.0 + 0.6 * o.kart_k.seviye()})
		yazilar.append("%s (%s)" % [ad(e), yer_ad(e)])
	if secilen.size() > 1:
		o.kayit("İKİ FIRSAT AYNI SAATTE: %s ve %s — ikisi de %s–%s. Birini seç (O: oraya git)." % [yazilar[0], yazilar[1], saat_kisa(bas), saat_kisa(son)], "warn")
	else:
		o.kayit("FIRSAT: %s — %s–%s arasında orada ol (O: oraya git)." % [yazilar[0], saat_kisa(bas), saat_kisa(son)], "warn")

func saat() -> void:
	var F: Dictionary = o.firsat
	var s: int = (o.t % o.DAY) / 60
	if o.t >= F["sonraki"] and s >= 8 and s <= 17:
		uret()
		F["sonraki"] = o.t + rng.randi_range(1, 2) * o.DAY + rng.randi_range(0, 240)
	for e in liste().duplicate():
		if o.t <= e["son"]:
			continue
		liste().erase(e)
		if e["tip"] == "talep":
			o.ilgi_k.bedel_ode(e, "Cevap vermedin")
		else:
			o.kis_k.degis("sikinti", 8.0)
			o.kayit("Fırsat kaçtı: %s (%s)." % [ad(e), yer_ad(e)], "info")

# ---------- fırsatı yapmak ----------
func pesin(e: Dictionary) -> int:
	return int(round(FIRSAT[e["tur"]]["pesin"] * e["olcek"]))

func bos_adam() -> Dictionary:
	var gun: int = o.t / o.DAY
	for a in o.bos_adamlar():
		if int(a.get("firsat_gun", -1)) != gun:
			return a
	return {}

func yap(id: int, adamla: bool = false) -> Dictionary:
	var e := bul(id)
	if e.is_empty() or e["tip"] != "firsat":
		return o.hata("Bu fırsat artık yok.")
	if not acik(e):
		return o.hata("Henüz erken: %s'de başlıyor." % saat_kisa(e["bas"]))
	var F: Dictionary = FIRSAT[e["tur"]]
	var adam := {}
	if adamla:
		if not F["adam"]:
			return o.hata("Bu iş bizzat gidilmeden olmaz.")
		adam = bos_adam()
		if adam.is_empty():
			return o.hata("Boşta, bugün henüz yollamadığın bir adam yok.")
	var p := pesin(e)
	if p > 0 and not o.harcama(p, F["kasa"]):
		return o.hata("Peşin %s lazım." % o.para(p))
	var m: float = e["olcek"]
	var pay := 1.0
	if adamla:
		adam["firsat_gun"] = o.t / o.DAY
		if rng.randf() > 0.4 + o.beceri(adam) / 200.0:
			liste().erase(e)
			o.yarala(adam, 2)
			return _son("%s: %s işi yüzüne gözüne bulaştırdı, yaralandı." % [ad(e), adam["ad"]], "bad")
		pay = 0.6
	var bid: String = o.harita.yerler[int(e["bina"])]["bolge"]
	var b: Dictionary = o.bolge[bid]
	liste().erase(e)
	if not adamla:
		o.kis_k.degis("yorgun", 8.0)
		o.kis_k.degis("sikinti", -20.0)
	match e["tur"]:
		"mal":
			if rng.randf() < 0.18:
				o.arama = minf(100.0, o.arama + 12.0)
				return _son("Mal alınırken polis bastı: para ve sandıklar gitti, arama arttı.", "bad")
			var k := int(round((55 + rng.randi() % 40) * m * pay))
			o.kal("Süreli fırsat")
			o.kirli += k + p
			o.arama = minf(100.0, o.arama + 2.0)
			return _son("Sandıklar elden çıktı: %s kirli kâr." % o.para(k), "good")
		"yuk":
			var k2 := 16 + rng.randi() % 14
			o.yasal(k2, "Fırsat geliri · " + str(e["tur"]))
			o.kis_k.degis("yorgun", 14.0)
			o.kis_k.degis("aclik", 8.0)
			b["sev"] = clampf(b["sev"] + 1.0, 0, 100)
			return _son("Yük boşaltıldı: %s temiz. Belin tutuldu." % o.para(k2), "good")
		"muzayede":
			if rng.randf() < 0.18:
				o.yasal(p * 0.5, "Fırsat geliri · " + str(e["tur"]))
				return _son("Sandıkların yarısı çürük çıktı: paranın yarısı geri döndü.", "warn")
			var gel := int(round(p * rng.randf_range(1.6, 2.3)))
			o.yasal(gel, "Fırsat geliri · " + str(e["tur"]))
			return _son("Malı ucuza kapatıp sattın: %s temiz." % o.para(gel), "good")
		"tahsilat":
			var k3 := int(round((35 + rng.randi() % 40) * m * pay))
			o.kal("Süreli fırsat")
			o.kirli += k3
			b["sev"] = clampf(b["sev"] - 2.0, 0, 100)
			if not adamla and o.adamlar.is_empty() and rng.randf() < 0.35:
				o.kis_k.yara_ekle(18.0)
				return _son("Borçlu bıçak çekti; yine de %s aldın." % o.para(k3), "warn")
			return _son("Borçlu cüzdanını boşalttı: %s kirli." % o.para(k3), "good")
		_:
			var k4 := int(round(12 * m * pay))
			o.kal("Süreli fırsat")
			o.kirli += k4
			b["sev"] = clampf(b["sev"] + 5.0, 0, 100)
			o._nufuz(bid, 2.0)
			if not adamla and o.adamlar.is_empty() and rng.randf() < 0.25:
				o.kis_k.yara_ekle(15.0)
				return _son("Camcılar geldi; dayak yedin ama dükkân ayakta. Mahalle bunu konuşuyor (+%s)." % o.para(k4), "warn")
			return _son("Gece olaysız geçti. Esnaf minnettar (+%s, mahallede sevgin arttı)." % o.para(k4), "good")

func _son(m: String, tur: String) -> Dictionary:
	o.kayit(m, tur)
	o.degisti.emit()
	return {"ok": tur != "bad", "msg": m}
