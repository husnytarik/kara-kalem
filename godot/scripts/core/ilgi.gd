extends RefCounted
# Seni fark eden şehir: paran ve ünün arttıkça aileler, polis ve rakip esnaf kapına daha sık gelir; dürüst
# kalsan da. Gelen her talebin süresi vardır (firsat.gd listesi); öde, git ya da bedelini çek.
# Ağır bir darbe yedikten sonra birkaç gün kimse üstüne gelmez (oyun.firsat["sakin"]).

var o: Node
var rng: RandomNumberGenerator

func _init(oyun: Node) -> void:
	o = oyun
	rng = oyun.rng

# 0..100: şehrin gözündeki ağırlığın. Cebi dolu ama sessiz biri de fark edilir.
func skor() -> float:
	return maxf(o.kis_k.taninma(), minf(60.0, (o.temiz + o.kirli) / 35.0))

func skor_ad() -> String:
	var s := skor()
	if s < 12.0:
		return "kimse seni tanımıyor"
	if s < 28.0:
		return "adın duyulmaya başladı"
	if s < 50.0:
		return "gözler üstünde"
	return "şehrin hedefindesin"

func sakin() -> bool:
	return o.t < int(o.firsat.get("sakin", 0))

func darbe() -> void:
	if sakin():
		return
	var gun := rng.randi_range(3, 5)
	o.firsat["sakin"] = o.t + gun * o.DAY
	o.kayit("Ağır bir darbe yedin. Ortalık duruldu: birkaç gün kimse üstüne gelmeyecek, toparlan.", "info")

func _talep_sayisi() -> int:
	return o.firsat_k.liste().filter(func(e): return e["tip"] == "talep").size()

func _dukkanlar() -> Array:
	return o.isy.keys().filter(func(i): return o.isy[i]["sahip"])

func gun() -> void:
	if sakin() or o.tarih()["gun"] < 5:
		return
	var s := skor()
	if _talep_sayisi() >= (2 if s >= 60.0 else 1):
		return
	if rng.randf() >= clampf((s - 8.0) * 0.0035, 0.0, 0.2):
		return
	var dk := _dukkanlar()
	var havuz := {"mafya": 3.0, "polis": 0.8 + o.arama / 18.0}
	if not dk.is_empty():
		havuz["rakip"] = 1.8
	var top := 0.0
	for k in havuz:
		top += havuz[k]
	var x := rng.randf() * top
	var tur := "mafya"
	for k in havuz:
		x -= havuz[k]
		if x <= 0.0:
			tur = k
			break
	talep(tur)

func talep(tur: String) -> void:
	var dk := _dukkanlar()
	var servet: float = o.temiz + o.kirli
	var bina: int = -1
	var aile := ""
	var bedel := 0
	match tur:
		"mafya":
			bina = dk[rng.randi() % dk.size()] if not dk.is_empty() else o.firsat_k.yakin_isyeri()
			if bina < 0:
				return
			var hk: String = o.hakim_of(o.harita.yerler[bina]["bolge"])
			aile = hk if hk != "" and hk != "oyuncu" else o.NPC[rng.randi() % o.NPC.size()]
			if o.rakip_k.ittifak_var(aile):
				return
			bedel = int(clampf(servet * 0.1, 25.0, 600.0))
		"polis":
			bina = o.firsat_k.yakin_isyeri([], 200.0)
			bedel = int(clampf(servet * 0.05, 10.0, 300.0))
		"rakip":
			if dk.is_empty():
				return
			bina = dk[rng.randi() % dk.size()]
			bedel = int(clampf(o.haftalik(bina) * 0.6, 15.0, 400.0))
	if bina < 0:
		return
	var gun_say := 2
	var son: int = (o.t / o.DAY + gun_say) * o.DAY + 20 * 60
	var e: Dictionary = o.firsat_k.ekle({"tip": "talep", "tur": tur, "bina": bina, "bas": o.t, "son": son, "bedel": bedel, "aile": aile, "olcek": 1.0})
	o.kayit("%s: %s — %s'a git. Son süre %s." % [o.firsat_k.ad(e).replace("i", "İ").replace("ı", "I").to_upper(), metin(e), o.firsat_k.yer_ad(e), o.firsat_k.saat_kisa(son)], "bad")

func metin(e: Dictionary) -> String:
	match e["tur"]:
		"mafya":
			return "%s'in adamı %s istiyor: \"Buralarda para kazanan, payımızı verir.\"" % [o.FAK[e["aile"]]["ad"], o.para(e["bedel"])]
		"polis":
			return "Komiserin adamı bekliyor: ya %s \"çay parası\", ya da oturup uzun uzun ifade." % o.para(e["bedel"])
		_:
			return "Karşı dükkân fiyat kırdı, müşterin oraya akıyor. İndirim ve ilan için %s gerek, yoksa itibarın gider." % o.para(e["bedel"])

# Düğmeler: [{ad, id, can}]
func secenekler(e: Dictionary) -> Array:
	var para_var: bool = o.temiz + o.kirli >= e["bedel"]
	match e["tur"]:
		"mafya":
			return [{"ad": "Öde (%s)" % o.para(e["bedel"]), "id": "ode", "can": para_var},
				{"ad": "Kapıyı göster (%d adamın var, 3 gerek)" % o.adamlar.size(), "id": "red", "can": o.adamlar.size() >= 3}]
		"polis":
			return [{"ad": "Çay parası ver (%s)" % o.para(e["bedel"]), "id": "ode", "can": para_var},
				{"ad": "İfade ver (bedava, yorucu)", "id": "ifade", "can": true}]
		_:
			return [{"ad": "İndirim ve ilan (%s)" % o.para(e["bedel"]), "id": "ode", "can": para_var}]

func cevapla(id: int, secim: String) -> Dictionary:
	var e: Dictionary = o.firsat_k.bul(id)
	if e.is_empty():
		return o.hata("Bu iş kapandı.")
	var m := ""
	if secim == "ode":
		if not o.harcama(e["bedel"], "kirli", "Talepler"):
			return o.hata("Para yetmiyor (%s)." % o.para(e["bedel"]))
		match e["tur"]:
			"mafya":
				o.ofke[e["aile"]] = maxf(0.0, o.ofke[e["aile"]] - 6.0)
				m = "Payını verdin; %s şimdilik memnun." % o.FAK[e["aile"]]["ad"]
			"polis":
				o.arama = maxf(0.0, o.arama - 5.0)
				m = "Zarf el değiştirdi; dosyan biraz inceldi."
			_:
				var r: Dictionary = o.isy[int(e["bina"])]
				r["itibar"] = minf(100.0, r.get("itibar", 50.0) + 6.0)
				m = "İndirim tuttu; müşteri geri döndü."
	elif secim == "ifade":
		o.kis_k.degis("yorgun", 15.0)
		o.kis_k.stres_ekle(10.0)
		o.arama = maxf(0.0, o.arama - 2.0)
		m = "Saatlerce soru cevapladın; elleri boş döndüler."
	elif secim == "red":
		o.ofke[e["aile"]] = minf(100.0, o.ofke[e["aile"]] + 12.0)
		if rng.randf() < 0.35 + 0.08 * o.adamlar.size():
			m = "Adamların kapıya dizildi; haberci arkasına bakmadan gitti. Bunu unutmayacaklar."
		else:
			o.firsat_k.liste().erase(e)
			bedel_ode(e, "Kafa tuttun")
			return {"ok": false, "msg": "Kafa tuttun ama gece geri geldiler."}
	o.firsat_k.liste().erase(e)
	o.kayit(m, "info")
	o.degisti.emit()
	return o.tamam(m)

# Süre doldu ya da geri tepti.
func bedel_ode(e: Dictionary, neden: String) -> void:
	var i: int = int(e["bina"])
	var r: Dictionary = o.isy.get(i, {})
	match e["tur"]:
		"mafya":
			if r.get("sahip", false):
				var tamir: float = minf(o.temiz + o.kirli, e["bedel"] * 0.8)
				o.harcama(tamir, "kirli", "Talepler")
				r["itibar"] = maxf(0.0, r.get("itibar", 50.0) - 20.0)
				r["olay"] = {"tur": "baski", "ad": "Cam çerçeve indirildi", "bitis": o.t / o.DAY + 4, "carpan": 0.0}
				o.kayit("%s: %s adamları %s'ı dağıttı. 4 gün kapalı, tamirat %s." % [neden, o.FAK[e["aile"]]["ad"], o.firsat_k.yer_ad(e), o.para(tamir)], "bad")
			else:
				var al: float = minf((o.temiz + o.kirli) * 0.25, 400.0)
				o.harcama(al, "kirli", "Talepler")
				o.kis_k.yara_ekle(22.0)
				o.kis_k.stres_ekle(18.0)
				o.kayit("%s: %s adamları yolunu kesti, dövdü ve %s aldı." % [neden, o.FAK[e["aile"]]["ad"], o.para(al)], "bad")
		"polis":
			var ceza: float = minf(o.temiz + o.kirli, e["bedel"] * 2.0)
			o.harcama(ceza, "kirli", "Talepler")
			o.arama = minf(100.0, o.arama + 14.0)
			o.kis_k.stres_ekle(12.0)
			o.kayit("%s: polis kapıya dayandı, %s ceza kesti ve dosyanı kabarttı." % [neden, o.para(ceza)], "bad")
		_:
			if r.get("sahip", false):
				r["itibar"] = maxf(0.0, r.get("itibar", 50.0) - 25.0)
				r["olay"] = {"tur": "rakip", "ad": "Müşteri karşıya geçti", "bitis": o.t / o.DAY + 8, "carpan": 0.55}
				o.kayit("%s: %s müşterisini rakibe kaptırdı." % [neden, o.firsat_k.yer_ad(e)], "bad")
	darbe()
	o.degisti.emit()
