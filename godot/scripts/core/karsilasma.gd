extends RefCounted
# Yolda bir grupla karşılaşınca çıkan konuşma/seçenek mantığı. Arayüz yok, sadece kural.
# secenekler(g) -> [{id, ad, ipucu}], uygula(g, id) -> {metin, tur, bitir}
# "Çatışma" şimdilik otomatik hesaplanır; 3D savaş sahnesi gelince burası ona geçiş olacak.

var oyun: Node
var gruplar: Node3D
var rng := RandomNumberGenerator.new()

func _init(o: Node, gr: Node3D) -> void:
	oyun = o
	gruplar = gr
	rng.randomize()

# ---------- sunum ----------
func baslik(g: Dictionary) -> String:
	return "%s (%d kişi)" % [g["ad"], g["kisi"]]

func giris(g: Dictionary) -> String:
	match g["tur"]:
		"rakip":
			if g["mod"] == "kac":
				return "%s seni görünce kaçmaya çalışıyordu ama yetiştin. Gözleri korkuyla sende." % g["ad"]
			var lu: Dictionary = oyun.uye(g["lider"]) if g.has("lider") else {}
			var ek := ""
			if not lu.is_empty():
				ek = " Başlarında %s var (ilişki: %+d)." % [oyun.uye_ad(lu), lu["iliski"]]
			return "%s yolunu kesti.%s Onlar %d kişi, senin tarafta %d kişi var." % [g["ad"], ek, g["kisi"], oyun.bos_adamlar().size() + 1]
		"polis":
			var ara := _ara(g)
			if not oyun.sil_k.ust_bos(ara):
				return "Polisler seni durdurup üstünü yokladı: %s buldular! (Arama seviyen %d)" % [oyun.sil_k.ust_yazi(ara), int(oyun.arama)]
			if oyun.arama >= 30.0:
				return "Polisler seni durdurdu: \"Aranan tipe benziyorsun.\" (Arama seviyen %d)" % int(oyun.arama)
			return "Devriye polisleri bir an seni süzdü, ama suçlu bir şey görmediler."
	return "%s ile konuşabilirsin." % g["ad"]

# Devriye seni yoklarsa üstündeki yasa dışı silah/mermi bulunur (grup başına bir kez hesaplanır).
func _ara(g: Dictionary) -> Dictionary:
	if not g.has("ara"):
		var r := {"bulundu": [], "mermi": 0}
		if rng.randf() < 0.3 + oyun.arama / 150.0:
			r = oyun.sil_k.ust_arama(rng)
		g["ara"] = r
	return g["ara"]

func _kuvvet(g: Dictionary) -> float:
	return g["kisi"] * (1.15 if g["tur"] == "polis" else 1.0)

func secenekler(g: Dictionary) -> Array:
	var s: Array = []
	match g["tur"]:
		"rakip":
			if g["mod"] == "kac":
				s.append({"id": "haraci", "ad": "Para iste", "ipucu": "Yenik düşmüş ekipten haraç koparırsın."})
				s.append({"id": "saldir", "ad": "Saldır", "ipucu": "Çatışma: güçler karşılaştırılır."})
				s.append({"id": "birak", "ad": "Bırak gitsin", "ipucu": "Yolların ayrılır."})
			else:
				s.append({"id": "pazarlik", "ad": "Yol parası öde ($%d)" % (25 * g["kisi"]), "ipucu": "Kirli para ver, bir gün seni rahat bıraksınlar."})
				s.append({"id": "blof", "ad": "Blöf yap", "ipucu": "Daha güçlüysen işe yarar; yoksa kavga çıkar."})
				s.append({"id": "kac", "ad": "Kaçmayı dene", "ipucu": "Sürat ve şansa bağlı. Olmazsa kavga."})
				s.append({"id": "teslim", "ad": "Teslim ol", "ipucu": "Paranın bir kısmını verirsin, canın yanmaz."})
				s.append({"id": "saldir", "ad": "Saldır", "ipucu": "Çatışma: güçler karşılaştırılır."})
		"polis":
			var ara := _ara(g)
			if not oyun.sil_k.ust_bos(ara):
				s.append({"id": "rusvet_ara", "ad": "Rüşvet ver ($%d)" % _ara_rusvet(ara), "ipucu": "Silahlar bulundu. Kabul ederlerse görmezden gelirler."})
				s.append({"id": "kac", "ad": "Kaçmayı dene", "ipucu": "Yakalanırsan işler kötüleşir."})
				s.append({"id": "teslim", "ad": "Teslim ol", "ipucu": "Silahlara el konur, para cezası."})
				s.append({"id": "saldir", "ad": "Karşı koy", "ipucu": "Çatışma. Kazansan bile arama artar."})
			elif oyun.arama >= 30.0:
				s.append({"id": "rusvet", "ad": "Rüşvet ver ($%d)" % int(oyun.arama * 8), "ipucu": "Kirli para. Kabul ederlerse aramayı düşürür."})
				s.append({"id": "kac", "ad": "Kaçmayı dene", "ipucu": "Yakalanırsan işler kötüleşir."})
				s.append({"id": "teslim", "ad": "Teslim ol", "ipucu": "Para cezası ödersin, arama sıfırlanır."})
				s.append({"id": "saldir", "ad": "Karşı koy", "ipucu": "Çatışma. Kazansan bile arama artar."})
			else:
				s.append({"id": "selam", "ad": "Selam ver, sohbet et", "ipucu": "Mahalle hakkında bilgi alırsın."})
				s.append({"id": "bahsis", "ad": "Gönül alma ($30)", "ipucu": "Aramayı biraz düşürür."})
				s.append({"id": "ayril", "ad": "Ayrıl", "ipucu": ""})
		"sivil":
			s.append({"id": "dedikodu", "ad": "Dedikodu dinle", "ipucu": "Mahalle havası hakkında bilgi."})
			s.append({"id": "haber", "ad": "Polis ve çeteleri sor", "ipucu": "Gruplar şu an nerede, öğrenirsin."})
			s.append({"id": "bahsis", "ad": "Bahşiş ver ($5)", "ipucu": "Mahallede sevgin artar."})
			if oyun.t >= float(oyun.bolge[_bolge_id(g)].get("goz_t", 0)):
				s.append({"id": "gozdagi", "ad": "Gözdağı ver", "ipucu": "Biraz kirli para, ama korku artar, sevgi düşer, arama yükselir."})
			s.append({"id": "ayril", "ad": "Ayrıl", "ipucu": ""})
	return s

# ---------- sonuç ----------
func _r(metin: String, tur: String = "info", bitir: bool = true) -> Dictionary:
	return {"metin": metin, "tur": tur, "bitir": bitir}

func _bolge_id(g: Dictionary) -> String:
	var b: String = oyun.harita.bolge_at(g["pos"])
	return b if b != "" else g["ev"]

func uygula(g: Dictionary, id: String) -> Dictionary:
	match id:
		"ayril", "birak":
			gruplar.serbest_birak(g, 30)
			return _r("Yollarınız ayrıldı.")
		"pazarlik":
			var m: int = 25 * g["kisi"]
			if not oyun.harcama(m, "kirli", "Sokak karşılaşması"):
				return _r("Yeterli kirli paran yok ($%d lazım)." % m, "bad", false)
			gruplar.serbest_birak(g, 1440)
			if g.has("lider"):
				var lp: Dictionary = oyun.uye(g["lider"])
				lp["iliski"] = mini(100, lp["iliski"] + 6)
			oyun.kayit("%s'a yol parası ödedin ($%d)." % [g["ad"], m], "warn")
			return _r("Parayı sayıp başlarını salladılar: \"Bu seferlik geç.\" Bir gün seni rahat bırakacaklar.", "warn")
		"blof":
			var oran: float = oyun.guc() / _kuvvet(g)
			var p := clampf(0.2 + (oran - 1.0) * 0.35 + oyun.yet_k.etki("ikna") * 0.25 + oyun.yet_k.etki("korku") * 0.25 + oyun.sil_k.tan_bonus() * 0.01, 0.05, 0.9)
			if rng.randf() < p:
				gruplar.serbest_birak(g, 1440)
				g["mod"] = "kac"
				_bolge_tan(g, 2.0)
				oyun.kayit("%s blöfüne yenildi, geri çekildi." % g["ad"], "good")
				return _r("Kendinden emin konuştun. Birbirlerine baktılar ve gerilediler. Mahallede adın duyuldu.", "good")
			return _carpis(g, 0.85, "Blöfün tutmadı, ilk yumruk onlardan geldi!")
		"kac":
			var p2 := clampf((0.45 if g["tur"] == "rakip" else 0.35) + (oyun.guc() / _kuvvet(g) - 1.0) * 0.1 + oyun.yet_k.etki("kacis") * 0.3, 0.1, 0.9)
			if rng.randf() < p2:
				gruplar.serbest_birak(g, 120)
				oyun.kayit("%s'dan kaçtın." % g["ad"], "info")
				return _r("Sokaklara dalıp izini kaybettirdin. Bir süre peşini bırakacaklar.", "good")
			return _carpis(g, 0.8, "Kaçarken yakalandın!")
		"teslim":
			if g["tur"] == "polis":
				var ceza := int(60 + oyun.arama * 5)
				var ek_yazi := ""
				var ara_t := _ara(g)
				if not oyun.sil_k.ust_bos(ara_t):
					ceza += 40
					oyun.sil_k.musadere(ara_t)
					ek_yazi = " El konuldu: %s (geri almak için rüşvet gerekir)." % oyun.sil_k.ust_yazi(ara_t)
				var odenen := _para_ode(ceza)
				oyun.arama = 0.0
				gruplar.serbest_birak(g, 720)
				oyun.kayit("Polise teslim oldun, $%d ceza ödedin." % odenen, "bad")
				return _r("Karakolda ifade verdin, $%d ceza ödedin. Dosyan kapandı (arama sıfırlandı).%s" % [odenen, ek_yazi], "bad")
			var kayip := _para_orani(0.35)
			gruplar.serbest_birak(g, 1440)
			oyun.kayit("%s'a teslim oldun, $%d kaybettin." % [g["ad"], kayip], "bad")
			return _r("Ellerini kaldırdın. Ceplerini boşalttılar ($%d) ama dokunmadılar." % kayip, "bad")
		"haraci":
			var al: int = g["kisi"] * 15
			oyun.kal("Sokak karşılaşması")
			oyun.kirli += al
			gruplar.serbest_birak(g, 1440)
			_bolge_tan(g, 1.0)
			oyun.kayit("%s'dan $%d koparttın." % [g["ad"], al], "good")
			return _r("Cebindekileri çıkarttılar: $%d kirli para." % al, "good")
		"rusvet_ara":
			var ara2 := _ara(g)
			var m3 := _ara_rusvet(ara2)
			if not oyun.harcama(m3, "kirli", "Sokak karşılaşması"):
				return _r("Yeterli kirli paran yok ($%d lazım)." % m3, "bad", false)
			var pr := clampf(0.6 + oyun.yet_k.etki("rusvet") * 0.5 - oyun.aile_k.etki("rusvet") * 0.5 + oyun.kis_k.oz("rusvet") * 0.3 - oyun.arama / 200.0, 0.2, 0.92)
			if rng.randf() < pr:
				g["ara"] = {"bulundu": [], "mermi": 0}
				gruplar.serbest_birak(g, 720)
				oyun.arama += 3.0
				oyun.kayit("Polis üstünde silah buldu; rüşvetle kapattın.", "warn")
				return _r("Zarfı cebine attı: \"Üstünü bulmadım.\" Silahların cebinde kaldı.", "warn")
			oyun.arama += 10.0
			return _r("Rüşveti reddedip seni sıkıştırdılar! Para gitti, arama arttı.", "bad", false)
		"rusvet":
			var m2 := int(oyun.arama * 8)
			if not oyun.harcama(m2, "kirli", "Sokak karşılaşması"):
				return _r("Yeterli kirli paran yok ($%d lazım)." % m2, "bad", false)
			if rng.randf() < 0.7:
				oyun.arama = maxf(0.0, oyun.arama - 25.0)
				gruplar.serbest_birak(g, 720)
				oyun.kayit("Polise rüşvet verdin, arama düştü.", "warn")
				return _r("Zarfı cebine attı: \"Bu akşam seni görmedim.\" Arama düştü.", "warn")
			oyun.arama += 10.0
			return _r("Rüşveti reddedip seni sıkıştırdılar! Para gitti, arama arttı.", "bad", false)
		"bahsis":
			if g["tur"] == "polis":
				if not oyun.harcama(30, "kirli", "Sokak karşılaşması"):
					return _r("Yeterli kirli paran yok.", "bad", false)
				oyun.arama = maxf(0.0, oyun.arama - 8.0)
				gruplar.serbest_birak(g, 240)
				return _r("Sigara parası verdin. Gülümsediler, gözleri yumuşadı.", "good")
			if not oyun.harcama(5, "temiz", "Sokak karşılaşması"):
				return _r("Yeterli temiz paran yok.", "bad", false)
			var b: Dictionary = oyun.bolge[_bolge_id(g)]
			b["sev"] = minf(100.0, b["sev"] + 1.5)
			gruplar.serbest_birak(g, 60)
			return _r("Teşekkür ettiler: \"Sağ ol evlat, Allah razı olsun.\" Mahallede sevgin biraz arttı.", "good")
		"gozdagi":
			var b2: Dictionary = oyun.bolge[_bolge_id(g)]
			var al2 := int((10 + rng.randi() % 21) * clampf(1.0 - float(b2["kor"]) / 120.0, 0.15, 1.0))
			b2["goz_t"] = oyun.t + 720
			oyun.kal("Sokak karşılaşması")
			oyun.kirli += al2
			b2["kor"] = minf(100.0, b2["kor"] + 1.5)
			b2["sev"] = maxf(0.0, b2["sev"] - 2.0)
			oyun.arama += 4.0
			gruplar.dagit(g)
			oyun.kayit("%s gözdağı verip $%d aldın." % [g["ad"], al2], "warn")
			return _r("Göz korkuttun, $%d kirli para bıraktılar. Sevgi düştü, korku arttı." % al2, "warn")
		"saldir":
			return _carpis(g, 1.0, "Silahlar çekildi!")
		"selam":
			var bid := _bolge_id(g)
			var h: Dictionary = oyun.bolge[bid]
			var yorum := "Mahalle sakin, rahat ol." if h["huzur"] >= 55.0 else "Buralar son zamanlarda gergin, başımız ağrıyor."
			gruplar.serbest_birak(g, 60)
			return _r("\"%s\" dedi memur. (%s huzur: %d)" % [yorum, oyun.harita.bolgeler[bid]["ad"], int(h["huzur"])])
		"dedikodu":
			gruplar.serbest_birak(g, 60)
			return _r(_dedikodu(g))
		"haber":
			gruplar.serbest_birak(g, 60)
			return _r(_haber())
	return _r("...")

# ---------- yardımcılar ----------
func _ara_rusvet(ara: Dictionary) -> int:
	return int(round((60.0 + 45.0 * ara["bulundu"].size() + (30.0 if ara["mermi"] > 0 else 0.0)) * (1.0 - 0.3 * oyun.yet_k.etki("pazarlik"))))

func _bolge_tan(g: Dictionary, d: float) -> void:
	var b: Dictionary = oyun.bolge[_bolge_id(g)]
	b["tan"] = minf(100.0, b["tan"] + d)

func _para_ode(m: int) -> int:
	var odenen := 0
	var k := mini(int(oyun.kirli), m)
	oyun.kal("Sokak karşılaşması")
	oyun.kirli -= k
	odenen += k
	var t := mini(int(oyun.temiz), m - k)
	oyun.kal("Sokak karşılaşması")
	oyun.temiz -= t
	return odenen + t

func _para_orani(o: float) -> int:
	var top := 0
	var a := int(oyun.kirli * o)
	oyun.kal("Sokak karşılaşması")
	oyun.kirli -= a
	var b := int(oyun.temiz * o)
	oyun.kal("Sokak karşılaşması")
	oyun.temiz -= b
	top = a + b
	return top

# Otomatik çatışma. Hesap: iki tarafın gücü + zar. 3D savaş gelene kadar yer tutucu.
var otomatik := false   # true: eski otomatik çatışma (testler için)

func savas_verisi(g: Dictionary, ceza: float) -> Dictionary:
	var sv: Dictionary = oyun.sil_k.savas_verisi()
	var ekip: Array = [{"ad": "Sen", "silah": sv["silah"], "sd": sv["sd"], "stok": sv["stok"], "hp": oyun.ozet.get("hp", 100.0), "isabet": sv["isabet"], "id": 0, "oyuncu": true}]
	for a in oyun.bos_adamlar():
		ekip.append({"ad": a["ad"], "silah": a.get("silah", "bicak"), "hp": 60.0 + oyun.beceri(a) / 2.0,
			"isabet": 0.45 + a["zeka"] / 250.0, "id": a["id"]})
	var dus: Array = []
	var renk := Color(0.85, 0.25, 0.25)
	var havuz: Array = ["tabanca", "bicak"]
	var hp := 55.0
	match g["tur"]:
		"polis":
			havuz = ["tabanca", "tabanca", "pompali"]
			hp = 70.0
			renk = Color(0.2, 0.3, 0.8)
		"rakip":
			match g["fak"]:
				"marchetti": havuz = ["tommy", "tabanca", "tabanca", "bicak"]
				"obrien": havuz = ["yumruk", "bicak", "tabanca", "tabanca", "pompali"]
				"moran": havuz = ["tommy", "pompali", "tabanca", "tabanca"]
				"genna": havuz = ["pompali", "tabanca", "tabanca", "bicak"]
				"tong": havuz = ["bicak", "bicak", "tabanca"]
				_: havuz = ["tabanca"]
	var n: int = mini(g["kisi"], 10)
	var lu: Dictionary = oyun.uye(g["lider"]) if g.has("lider") else {}
	if not lu.is_empty() and n > 0:
		var gc: Dictionary = oyun.uye_guc(lu)
		var sl: Array = gc["silah"]
		dus.append({"ad": oyun.uye_ad(lu), "silah": sl[rng.randi() % sl.size()], "hp": gc["hp"], "isabet": gc["isabet"], "lider": true})
		n -= 1
	for i in n:
		dus.append({"ad": "Düşman", "silah": havuz[rng.randi() % havuz.size()], "hp": hp, "isabet": rng.randf_range(0.4, 0.55)})
	var alan: Dictionary = oyun.harita.savas_alani(gruplar.oyuncu.global_position)
	return {"tur": alan["tur"], "sahne": alan["sahne"], "oyuncu_takimi": ekip, "dusman_takimi": dus,
		"dusman_ad": g["ad"], "dusman_renk": renk, "dezavantaj": clampf(ceza, 0.5, 1.0) if ceza < 1.0 else 1.0}

func savas_bitir(g: Dictionary, s: Dictionary) -> Dictionary:
	var sil_yazi: String = oyun.sil_k.savas_sonu(s, g)
	var ad: String = g["ad"]
	var olen: int = s["dusman_olu"]
	g["kisi"] = maxi(0, g["kisi"] - olen)
	var yazi: String = sil_yazi
	var lu: Dictionary = oyun.uye(g["lider"]) if g.has("lider") else {}
	if s.get("lider_olu", false) and not lu.is_empty():
		var lad: String = oyun.uye_ad(lu)
		oyun.uye_oldu(lu["uid"])
		yazi += " %s yere serildi!" % lad
		if s["sonuc"] == "zafer":
			yazi += oyun.sil_k.ganimet_lider(lu)
		_bolge_tan(g, 6.0 if lu["rutbe"] in ["don", "ikinci"] else 2.0)
		if g["kisi"] > 0 and not g.has("don"):
			gruplar.lider_ata(g)
		elif g.has("don"):
			g["kisi"] = 0
	elif not lu.is_empty() and s["sonuc"] != "kacis":
		lu["iliski"] = maxi(-100, lu["iliski"] - 20)
	for id in s["adam_olu"]:
		for a in oyun.adamlar:
			if a["id"] == id:
				if rng.randf() < 0.4:
					oyun.adamlar.erase(a)
					yazi += " %s hayatını kaybetti." % a["ad"]
				else:
					oyun.yarala(a, 2 + rng.randi() % 3)
					yazi += " %s yaralandı." % a["ad"]
				break
	match s["sonuc"]:
		"zafer":
			var metin := "Çatışmayı kazandın: %d kişi yere serildi." % olen
			if g["tur"] == "rakip" and not s.get("lider_olu", false):
				metin += oyun.sil_k.ganimet_rastgele()
			if g["tur"] == "rakip":
				oyun.kal("Sokak karşılaşması")
				oyun.kirli += olen * 20
				metin += " Ganimet: $%d kirli para." % (olen * 20)
				_bolge_tan(g, 3.0)
			else:
				oyun.arama += 15.0
				metin += " Ama polise el kaldırdın: arama arttı."
			if g["kisi"] <= 0:
				gruplar.dagit(g)
			else:
				gruplar.serbest_birak(g, 1440)
				g["mod"] = "kac"
			oyun.kayit("%s çatışması: kazandın." % ad, "good")
			return _r(metin + yazi, "good")
		"yenilgi":
			var k := _para_orani(0.3)
			gruplar.serbest_birak(g, 1440)
			oyun.kayit("%s çatışması: kaybettin, $%d gitti." % [ad, k], "bad")
			oyun.kis_k.yara_ekle(15.0 + rng.randf() * 15.0)
			return _r("Çatışmayı kaybettin. Cebinden $%d gitti.%s" % [k, yazi], "bad")
	var k2 := _para_orani(0.12)
	gruplar.serbest_birak(g, 180)
	oyun.kayit("%s çatışmasından geri çekildin ($%d)." % [ad, k2], "warn")
	return _r("Geri çekildin, kaçarken $%d düşürdün.%s" % [k2, yazi], "warn")

func _carpis(g: Dictionary, ceza: float, giris_yazi: String) -> Dictionary:
	if not otomatik:
		return {"savas": true, "ceza": ceza, "metin": giris_yazi, "tur": "warn", "bitir": false}
	var pw: float = oyun.guc() * ceza
	var ew := _kuvvet(g) * rng.randf_range(0.8, 1.25)
	var p := pw / (pw + ew)
	var kazan := rng.randf() < p
	var ad: String = g["ad"]
	if kazan:
		var kayip_dusman := maxi(1, int(ceil(g["kisi"] * 0.6)))
		g["kisi"] = maxi(0, g["kisi"] - kayip_dusman)
		var metin := "%s Çatışmayı kazandın: %s ekibinden %d kişi yere serildi." % [giris_yazi, ad, kayip_dusman]
		if g["tur"] == "rakip":
			var ganimet := kayip_dusman * 20
			oyun.kal("Sokak karşılaşması")
			oyun.kirli += ganimet
			metin += " Ganimet: $%d kirli para." % ganimet
			_bolge_tan(g, 3.0)
		else:
			oyun.arama += 15.0
			metin += " Ama polise el kaldırdın: arama arttı."
		metin += _yaralanma(0.15)
		if g["kisi"] == 0:
			gruplar.dagit(g)
		else:
			gruplar.serbest_birak(g, 1440)
			g["mod"] = "kac"
		oyun.kayit("%s çatışması: kazandın." % ad, "good")
		return _r(metin, "good")
	var metin2 := "%s Çatışmayı kaybettin." % giris_yazi
	var kayip := _para_orani(0.3)
	metin2 += " Cebinden $%d gitti." % kayip
	metin2 += _yaralanma(0.45)
	gruplar.serbest_birak(g, 1440)
	oyun.kayit("%s çatışması: kaybettin, $%d gitti." % [ad, kayip], "bad")
	oyun.kis_k.yara_ekle(15.0 + rng.randf() * 15.0)
	return _r(metin2, "bad")

func _yaralanma(sans: float) -> String:
	var yazi := ""
	for a in oyun.bos_adamlar():
		if rng.randf() < sans:
			oyun.yarala(a, 1 + rng.randi() % 2)
			yazi += " %s yaralandı." % a["ad"]
	return yazi

func _dedikodu(g: Dictionary) -> String:
	var bid := _bolge_id(g)
	var h: Dictionary = oyun.bolge[bid]
	var ad: String = oyun.harita.bolgeler[bid]["ad"]
	var hk: String = oyun.hakim_of(bid)
	var olasi: Array = []
	olasi.append("\"%s'da bugünlerde %s söz sahibi, ona göre davran.\"" % [ad, oyun.hakim_ad(hk) if hk != "" else "kimse"])
	olasi.append("\"Mahallede huzur %s.\"" % ("yerinde" if h["huzur"] >= 55.0 else "kalmadı artık"))
	olasi.append("\"Senin hakkında konuşuyorlar: %s.\"" % ["bir kısmı sevgiyle, bir kısmı korkuyla anıyor" if h["sev"] >= 40.0 else "pek sevenin yok, dikkatli ol"])
	olasi.append("\"Polis son günlerde bu taraflara sık uğruyor.\"")
	olasi.append("\"Esnaf haraçtan şikâyetçi ama kimse ağzını açmaya cesaret edemiyor.\"")
	return "%s fısıldadı: %s" % [g["ad"], olasi[rng.randi() % olasi.size()]]

func _haber() -> String:
	var satir: Array = []
	for x in gruplar.liste:
		if x["tur"] == "sivil":
			continue
		var b: String = oyun.harita.bolge_at(x["pos"])
		satir.append("%s: %s civarında (%d kişi)" % [x["ad"], oyun.harita.bolgeler[b]["ad"] if b != "" else "yollarda", x["kisi"]])
	satir.shuffle()
	return "Duyduğuma göre: " + "; ".join(satir.slice(0, 4)) + "."
