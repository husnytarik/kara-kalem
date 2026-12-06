extends RefCounted
# KOZ: rakip ailelerin üyeleri hakkındaki gizli sırlar (ihanet, muhbirlik, zimmet, namussuzluk...).
# Sırlar rakip simülasyonunda GERÇEKTEN işler (muhbir sızdırır, zimmetçi kasayı boşaltır, hain darbe planlar).
# Oyuncu sırları muhbir ağı ve araştırmayla öğrenir; öğrenince dört şekilde kullanır:
#   şantaj (aylık haraç), ele ver (aile içinde cezalandırır), rakibe sızdır (aileleri birbirine düşürür),
#   kalkan (aile seni 3 ay sıkıştıramaz).
# Durum oyun.koz içinde: {"sirlar": [...], "seq": n, "arastir": [...], "kalkan": {aile: bitis}}

const TURLER := {
	"muhbir": {"ad": "Muhbir", "ac": "%s, ailesini gizlice %s'e ihbar ediyor."},
	"ihanet": {"ad": "Darbe planı", "ac": "%s, ailenin başına geçmek için gizli bir darbe hazırlıyor."},
	"zimmet": {"ad": "Zimmet", "ac": "%s, ailenin kasasından düzenli para çalıyor."},
	"namussuz": {"ad": "Namussuzluk", "ac": "%s, ailenin namusunu lekeleyecek bir rezalete bulaşmış."},
	"polis": {"ad": "Polis ajanı", "ac": "%s, polise bilgi satıyor."},
}
const ARASTIR_BEDEL := 60.0
const ARASTIR_GUN := 3
const SANTAJ_AYLIK := 50.0
const KALKAN_GUN := 30
const KULLANIM := ["santaj", "ele_ver", "sizdir", "kalkan"]

var oyun: Node

func _init(o: Node) -> void:
	oyun = o

func yeni() -> Dictionary:
	return {"sirlar": [], "seq": 1, "arastir": [], "kalkan": {}}

func _k() -> Dictionary:
	return oyun.koz

# ---------- sorgular ----------
func sirlar(f: String, durum: String = "") -> Array:
	return _k()["sirlar"].filter(func(s): return s["f"] == f and (durum == "" or s["durum"] == durum))

func bilinenler(f: String) -> Array:
	return _k()["sirlar"].filter(func(s): return s["f"] == f and s["bilinen"] and s["durum"] in ["aktif", "santaj"])

func sir_uye(s: Dictionary) -> Dictionary:
	return oyun.uye(s["uid"])

func aciklama(s: Dictionary) -> String:
	var u: Dictionary = sir_uye(s)
	var ad: String = oyun.uye_ad(u) if not u.is_empty() else "?"
	var T: Dictionary = TURLER[s["tur"]]
	var m: String = T["ac"] % ([ad, oyun.hakim_ad(s["g"])] if s["tur"] == "muhbir" else [ad])
	return "%s [%s, ağırlık %d]" % [m, T["ad"], s["kuvvet"]]

func arastiriliyor(uid: int) -> bool:
	for a in _k()["arastir"]:
		if a["uid"] == uid:
			return true
	return false

func kalkan_var(f: String) -> bool:
	return _k()["kalkan"].get(f, 0) > oyun.t

# ---------- sır doğuşu (aylık) ----------
func _sir_uret(f: String) -> void:
	var rk: RefCounted = oyun.rakip_k
	for u in rk.uyeler(f):
		if u["rutbe"] == "asker" and oyun.rng.randf() > 0.4:
			continue
		if not sirlar(f, "aktif").filter(func(s): return s["uid"] == u["uid"]).is_empty():
			continue
		var p := 0.035 + (30.0 - minf(u["sadakat"], 30.0)) / 600.0 + (0.02 if u["rutbe"] in ["ikinci", "kaptan", "danisman"] else 0.0)
		if oyun.rng.randf() >= p:
			continue
		var tur := ""
		var r: float = oyun.rng.randf()
		if u["sadakat"] < 35.0 and r < 0.45:
			tur = "muhbir"
		elif u["rutbe"] in ["ikinci", "kaptan"] and u["hirs"] > 55.0 and r < 0.75:
			tur = "ihanet"
		elif u["hirs"] > 50.0 and r < 0.85:
			tur = "zimmet"
		else:
			tur = ["namussuz", "polis", "muhbir"][oyun.rng.randi() % 3]
		var g := ""
		if tur == "muhbir":
			var ad: Array = oyun.NPC.filter(func(x): return x != f)
			g = ad[oyun.rng.randi() % ad.size()]
		var kv: int = 1 + (1 if u["rutbe"] in ["kaptan", "danisman"] else 0) + (2 if u["rutbe"] in ["ikinci", "don"] else 0)
		var s := {"id": _k()["seq"], "uid": u["uid"], "f": f, "tur": tur, "g": g, "kuvvet": mini(kv, 3), "bilinen": false, "durum": "aktif", "t": oyun.t, "ay": 0}
		_k()["seq"] += 1
		_k()["sirlar"].append(s)

# Sırrın gizli etkisi: aylık.
func _etki(s: Dictionary) -> void:
	var f: String = s["f"]
	var d: Dictionary = oyun.rakip_k.fk(f)
	match s["tur"]:
		"muhbir":
			d["moral"] = maxf(0.0, d["moral"] - 2.0)
			var hedef: Array = oyun.bolge.keys().filter(func(id): return oyun.hakim_of(id) == f)
			if not hedef.is_empty():
				oyun.add_inf(oyun.bolge[hedef[oyun.rng.randi() % hedef.size()]], s["g"], 2.0 * s["kuvvet"])
		"zimmet":
			d["kasa"] -= 40.0 * s["kuvvet"]
		"ihanet":
			if s["ay"] >= 4 and oyun.rng.randf() < 0.3:
				var u: Dictionary = sir_uye(s)
				if not u.is_empty() and u["durum"] == "aktif":
					var don: Array = oyun.rakip_k.uyeler(f, "don")
					if not don.is_empty() and u["rutbe"] != "don" and oyun.rng.randf() < 0.5:
						oyun.uye_oldu(don[0]["uid"], "%s tarafından devrildi" % u["ad"])
						u["rutbe"] = "don" if u["rutbe"] != "asker" else u["rutbe"]
						oyun.kayit("%s'te iç darbe: %s yönetimi ele geçirdi." % [oyun.hakim_ad(f), u["ad"]], "warn")
					else:
						oyun.uye_oldu(u["uid"], "darbe planı ortaya çıkınca idam edildi", true)
					s["durum"] = "bitti"
		"polis":
			d["kasa"] += 0.0   # yalnızca koz değeri taşır
		"namussuz":
			d["moral"] = maxf(0.0, d["moral"] - 0.5)

func ay() -> void:
	var K: Dictionary = _k()
	for f in oyun.NPC:
		_sir_uret(f)
	for s in K["sirlar"]:
		if s["durum"] == "aktif":
			s["ay"] += 1
			_etki(s)
			var u: Dictionary = sir_uye(s)
			if u.is_empty() or u["durum"] != "aktif":
				s["durum"] = "bitti"
				continue
			# aile kendi kendine yakalayabilir
			if s["ay"] > 3 and oyun.rng.randf() < 0.05:
				oyun.kayit("%s'te bir sır patladı: %s cezalandırıldı." % [oyun.hakim_ad(s["f"]), u["ad"]], "info")
				oyun.uye_oldu(u["uid"], "ihanet suçlamasıyla susturuldu", true)
				s["durum"] = "bitti"
				continue
			# muhbir ağı bazen kendiliğinden fısıldar
			if not s["bilinen"] and oyun.rng.randf() < 0.07 * oyun.muhbir.get(s["f"], 0):
				s["bilinen"] = true
				oyun.kayit("Muhbirin fısıldadı: %s" % aciklama(s), "good")
		elif s["durum"] == "santaj":
			var u2: Dictionary = sir_uye(s)
			if u2.is_empty() or u2["durum"] != "aktif":
				s["durum"] = "bitti"
				continue
			oyun.kal("Şantaj geliri")
			oyun.kirli += SANTAJ_AYLIK * s["kuvvet"]
			oyun.ofke[s["f"]] = maxf(0.0, oyun.ofke[s["f"]] - 4.0)
			if oyun.rng.randf() < 0.08:
				oyun.ofke[s["f"]] = minf(100.0, oyun.ofke[s["f"]] + 15.0)
				s["durum"] = "yandi"
				oyun.kayit("%s şantaja dayanamadı, her şeyi ailesine anlattı. %s öfkelendi." % [u2["ad"], oyun.hakim_ad(s["f"])], "bad")
			else:
				oyun.kayit("Şantaj: %s sana %s ödedi." % [u2["ad"], oyun.para(SANTAJ_AYLIK * s["kuvvet"])], "good")

# ---------- araştırma (günlük işler) ----------
func gun() -> void:
	var K: Dictionary = _k()
	var kalan: Array = []
	for a in K["arastir"]:
		if oyun.t < a["bitis"]:
			kalan.append(a)
			continue
		_arastir_bitir(a)
	K["arastir"] = kalan

func arastir(uid: int) -> Dictionary:
	var u: Dictionary = oyun.uye(uid)
	if u.is_empty() or u["durum"] != "aktif":
		return oyun.hata("Bu kişi artık yok.")
	if arastiriliyor(uid):
		return oyun.hata("Zaten araştırılıyor.")
	if oyun.muhbir.get(u["fak"], 0) <= 0:
		return oyun.hata("%s içinde muhbir ağın yok; araştırma için en az 1 seviye gerekir." % oyun.hakim_ad(u["fak"]))
	if not oyun.harcama(ARASTIR_BEDEL, "kirli", "Koz"):
		return oyun.hata("Araştırma için %s lazım." % oyun.para(ARASTIR_BEDEL))
	_k()["arastir"].append({"uid": uid, "bitis": oyun.t + ARASTIR_GUN * oyun.DAY})
	oyun.degisti.emit()
	return oyun.tamam("%s araştırılıyor. %d gün sürer." % [oyun.uye_ad(u), ARASTIR_GUN])

func _arastir_bitir(a: Dictionary) -> void:
	var u: Dictionary = oyun.uye(a["uid"])
	if u.is_empty() or u["durum"] != "aktif":
		return
	var gizli: Array = sirlar(u["fak"], "aktif").filter(func(s): return s["uid"] == a["uid"] and not s["bilinen"])
	var seviye: int = oyun.muhbir.get(u["fak"], 0)
	if not gizli.is_empty() and oyun.rng.randf() < 0.45 + 0.15 * seviye:
		gizli[0]["bilinen"] = true
		oyun.kayit("Araştırma sonuçlandı: %s" % aciklama(gizli[0]), "good")
	else:
		oyun.kayit("%s hakkında araştırma bir şey bulamadı." % oyun.uye_ad(u), "info")
	oyun.degisti.emit()

# ---------- kullanım ----------
func kullan(sid: int, nasil: String, g: String = "") -> Dictionary:
	var s: Dictionary = {}
	for x in _k()["sirlar"]:
		if x["id"] == sid:
			s = x
	if s.is_empty() or not s["bilinen"] or s["durum"] not in ["aktif", "santaj"]:
		return oyun.hata("Bu koz artık kullanılamaz.")
	var f: String = s["f"]
	var u: Dictionary = sir_uye(s)
	var ad: String = oyun.uye_ad(u) if not u.is_empty() else "?"
	match nasil:
		"santaj":
			if s["durum"] == "santaj":
				return oyun.hata("Zaten şantaj altında.")
			s["durum"] = "santaj"
			return oyun.tamam("%s artık sana aylık %s ödeyecek. Ama sabrı taşabilir." % [ad, oyun.para(SANTAJ_AYLIK * s["kuvvet"])])
		"ele_ver":
			s["durum"] = "kullanildi"
			var m := "%s'in sırrını ailesine ilettin. " % ad
			if s["tur"] == "zimmet":
				oyun.rakip_k.fk(f)["kasa"] += 60.0 * s["kuvvet"]
				m += "Çalınan para geri alındı. "
			if s["tur"] == "muhbir":
				oyun.gerginlik.ekle(s["g"], f, 3.0, "casusluk ortaya çıktı")
			oyun.uye_oldu(u["uid"], "ele verilince cezalandırıldı", true)
			oyun.ofke[f] = maxf(0.0, oyun.ofke[f] - 10.0 * s["kuvvet"])
			oyun.gerginlik.ekle("oyuncu", f, -4.0 * s["kuvvet"])
			oyun.rakip_k.fk(f)["moral"] = maxf(0.0, oyun.rakip_k.fk(f)["moral"] - 4.0)
			return oyun.tamam(m + "%s sana minnettar; öfkesi düştü." % oyun.hakim_ad(f))
		"sizdir":
			if g == "" or g == f:
				return oyun.hata("Kime sızdıracağını seç.")
			s["durum"] = "kullanildi"
			oyun.gerginlik.ekle(g, f, 7.0 * s["kuvvet"], "sızdırılan sır (%s)" % ad)
			oyun.rakip_k.fk(f)["moral"] = maxf(0.0, oyun.rakip_k.fk(f)["moral"] - 6.0 * s["kuvvet"])
			var hd: Array = oyun.bolge.keys().filter(func(id): return oyun.hakim_of(id) == f)
			if not hd.is_empty():
				oyun.add_inf(oyun.bolge[hd[oyun.rng.randi() % hd.size()]], g, 3.0 * s["kuvvet"])
			return oyun.tamam("%s hakkındaki sır %s'e ulaştı. İki aile birbirine girmek üzere." % [ad, oyun.hakim_ad(g)])
		"kalkan":
			s["durum"] = "kullanildi"
			_k()["kalkan"][f] = oyun.t + KALKAN_GUN * oyun.DAY
			oyun.ofke[f] = 0.0
			if oyun.gerginlik.savasta("oyuncu", f):
				oyun.gerginlik.baris("oyuncu", f)
			oyun.gerginlik.ekle("oyuncu", f, -50.0)
			return oyun.tamam("%s'e kozunu gösterdin. %d gün seni rahat bırakacaklar." % [oyun.hakim_ad(f), KALKAN_GUN])
	return oyun.hata("?")
