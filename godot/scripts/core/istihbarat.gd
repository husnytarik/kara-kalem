extends RefCounted
# İstihbarat: düşman aileler hakkında BİLDİKLERİN. Kim nerede hâkim, kim kimden haraç alıyor, kim koruyor,
# karargâh nerede, en çok nereden kazanıyorlar... Hiçbiri kendiliğinden görünmez. Gezerek (gözlem), muhbirle,
# işyerlerine girerek ve adamlarını göreve göndererek (keşif, takip, bul, sabotaj) zamanla öğrenirsin.
# 1920'ler: telsiz yok. Adamın döner ya da dönmez; dönmezse nerede olduğunu bilemezsin. Önce bulman gerekir.
#
# Durum oyun.ist (kayda girer):
#   bolge {id: 0..3}   0 bilinmiyor · 1 söylenti (kim hâkim) · 2 nüfuz payları · 3 haraç/koruma ağı
#   sure {id: dk}      mahallede geçirdiğin zaman (gözlem birikimi)
#   hq {f: 0..2}       karargâh: 0 bilinmiyor · 1 mahallesi · 2 binası
#   uye {uid: true}    tanıdığın aile adamları
#   isy {i: true}      kime haraç verdiğini bildiğin işyerleri
#   kasa {f: i}        ailenin en çok kazandığı yer (bulunduysa)
#   op []              süren görevler: {id, adam, tur, hedef, basla, bitis}
#   kayip {adam_id: {f, durum: tutsak|olu, yer, bilinen, t, fidye, haber_t}}
#   seq                görev sayacı
#   not {b, hq, i}     HARİTADAKİ BİLGİ: her şeyin en son gördüğün hali (gün damgalı). Gerçek değişse de
#                      sen yeniden öğrenene kadar harita/panel eski halini gösterir.

const OP := {
	"kesif": {"ad": "Keşfet", "gun": [1, 2], "zor": 0.0, "risk": 0.5,
		"ac": "Mahalleyi dolaşır, barlarda kulak kabartır: kim hâkim, nüfuz payları, kimin kimden haraç aldığı."},
	"takip": {"ad": "Takip et", "gun": [1, 3], "zor": 0.1, "risk": 1.0,
		"ac": "Ailenin bir adamının peşine düşer: kimden toplar, nereye uğrar, kime rapor verir. Karargâhı da görebilir."},
	"bul": {"ad": "Bul", "gun": [2, 4], "zor": 0.15, "risk": 1.1,
		"ac": "Karargâhı, ailenin en çok kazandığı yeri ya da kaybolan adamını arar."},
	"sabotaj": {"ad": "Sabote et", "gun": [1, 2], "zor": 0.2, "risk": 1.5,
		"ac": "Bildiğin bir kasaya baskın: kırık sandık, yanan depo, kaçan müşteri. Ailenin kesesi zayıflar."},
}
const OZELLIK := {
	"golge": ["Gölge", "Takip ve keşifte fark edilmez (+%12)."],
	"geveze": ["Geveze", "Yakalanırsa çabuk konuşur."],
	"sokak": ["Sokak çocuğu", "Mahalleleri avucu gibi bilir: keşifte +%10, çabuk döner."],
	"kavgaci": ["Kavgacı", "Köşeye sıkışınca dövüşerek kaçar; sabotajda +%8."],
	"sabirli": ["Sabırlı", "Acele etmez: görev uzar ama raporu daha dolu."],
	"korkak": ["Korkak", "Tehlike sezince vazgeçer: nadiren yakalanır ama sık eli boş döner."],
	"sadik": ["Eski dost", "İşkencede bile ağzını açmaz."],
	"kumarbaz": ["Kumarbaz", "Borcu var; düşman para teklif ederse kulak verebilir."],
}

var o: Node

func _init(oyun: Node) -> void:
	o = oyun

func yeni() -> Dictionary:
	return {"bolge": {}, "sure": {}, "hq": {}, "uye": {}, "isy": {}, "kasa": {}, "op": [], "kayip": {}, "seq": 0}

func _d() -> Dictionary:
	if o.ist.is_empty():
		o.ist = yeni()
	return o.ist

# Oyun başında: kendi semtin tam, komşuları söylenti düzeyinde; Don'ların adı herkesçe bilinir.
func baslat() -> void:
	var d := _d()
	var ev_b := "southside"
	if o._ev >= 0:
		ev_b = o.harita.yerler[o._ev]["bolge"]
	d["bolge"][ev_b] = 3
	for k in o.KOMSU[ev_b]:
		d["bolge"][k] = maxi(1, int(d["bolge"].get(k, 0)))
	for f in o.NPC:
		for u in o.aile_uyeleri(f):
			if u["rutbe"] == "don":
				d["uye"][str(u["uid"])] = true

# ---------- okuma (UI bunları kullanır) ----------
func seviye(id: String) -> int:
	if o.bolge.has(id) and o.bolge[id]["inf"].get("oyuncu", 0.0) >= 15.0:
		return 3
	return int(_d()["bolge"].get(id, 0))

# Haritada/panelde görünen hâkim: en son bildiğin hâkim (eskimiş olabilir); hiç bilmiyorsan "?".
func hakim_gor(id: String) -> String:
	var hk: String = o.hakim_of(id)
	var n: Dictionary = _not()["b"].get(id, {})
	# kendi mahallen ya da içinde sözün geçen yer: değişikliği anında bilirsin
	if hk == "oyuncu" or n.get("h", "") == "oyuncu" or (o.bolge.has(id) and o.bolge[id]["inf"].get("oyuncu", 0.0) >= 15.0):
		b_tazele(id)
		return hk
	if not n.is_empty():
		return n["h"]
	if seviye(id) >= 1:   # eski kayıtlar: bilgi var ama damgası yok
		b_tazele(id, true)
		return hk
	return "?"

# ---------- haritadaki bilgi (en son gördüğün hal) ----------
func _not() -> Dictionary:
	var d := _d()
	if not d.has("not"):
		d["not"] = {"b": {}, "hq": {}, "i": {}}
	return d["not"]

func _gun() -> int:
	return int(o.tarih()["gun"])

func bilgi_yasi(g: int) -> String:
	var f: int = _gun() - g
	return "bugün" if f <= 0 else "dün" if f == 1 else "%d gün önce" % f

func b_tazele(id: String, sessiz: bool = false) -> void:
	var nb: Dictionary = _not()["b"]
	var yeni: String = o.hakim_of(id)
	var eski: Dictionary = nb.get(id, {})
	nb[id] = {"h": yeni, "g": _gun()}
	if not sessiz and not eski.is_empty() and eski["h"] != yeni and yeni != "oyuncu" and eski["h"] != "oyuncu":
		o.kayit("Haber: %s artık %s elinde (bildiğin: %s, %s)." % [o.harita.bolgeler[id]["ad"], o.hakim_ad(yeni), o.hakim_ad(eski["h"]), bilgi_yasi(int(eski["g"]))], "info")

func b_not(id: String) -> Dictionary:
	return _not()["b"].get(id, {})

func hq_tazele(f: String) -> void:
	var sv := hq_bilinir(f)
	if sv <= 0:
		return
	_not()["hq"][f] = {"y": o.hq_yer(f) if sv >= 2 else -1, "b": o.hqb.get(f, ""), "g": _gun(), "yok": false}

# Haritadaki karargâh bilgisi: {y: bina (-1: yalnız mahallesi), b: mahalle, g: gün, yok: terk edilmiş mi}
func hq_not(f: String) -> Dictionary:
	var n: Dictionary = _not()["hq"].get(f, {})
	if n.is_empty() and hq_bilinir(f) > 0:
		hq_tazele(f)
		n = _not()["hq"].get(f, {})
	return n

func isy_tazele(i: int) -> void:
	_not()["i"][str(i)] = {"k": o.kontrol(i), "g": _gun()}

# İşyerinin kime bağlı olduğu, bildiğin haliyle: {k: kontrol, g: gün, canli: bool}; bilmiyorsan boş.
func isy_not(i: int) -> Dictionary:
	var k: String = o.kontrol(i)
	if k in ["sahip", "haraci"]:
		return {"k": k, "g": _gun(), "canli": true}
	var n: Dictionary = _not()["i"].get(str(i), {})
	if not n.is_empty():
		return n
	if isy_bilinir(i):
		isy_tazele(i)
		return _not()["i"][str(i)]
	return {}

func isy_bilinir(i: int) -> bool:
	var k: String = o.kontrol(i)
	if k in ["sahip", "haraci"]:
		return true
	if seviye(o.harita.yerler[i]["bolge"]) >= 3:
		return true
	return _d()["isy"].has(str(i))

func hq_bilinir(f: String) -> int:
	return int(_d()["hq"].get(f, 0))

func uye_bilinir(uid: int) -> bool:
	return _d()["uye"].has(str(uid))

func kasa_bilinen(f: String) -> int:
	return int(_d()["kasa"].get(f, -1))

# Ailenin gerçekten en çok kazandığı yer (gizli; görev bunu arar).
func kasa_gercek(f: String) -> int:
	var en := -1
	var ev := -1.0
	for i in o.isy:
		if o.kontrol(i) != f:
			continue
		var w: float = o.haftalik(i) * (1.6 if o.isy[i].get("gizli", {}).size() > 0 else 1.0)
		if w > ev:
			ev = w
			en = i
	return en

# ---------- öğrenme ----------
func bolge_ogren(id: String, sv: int, sessiz: bool = true) -> bool:
	var d := _d()
	var eski: int = int(d["bolge"].get(id, 0))
	if sv >= 1:
		b_tazele(id, eski == 0)   # her yeni duyum hâkim bilgisini tazeler
	if sv <= eski:
		return false
	d["bolge"][id] = mini(sv, 3)
	if not sessiz:
		var ad: String = o.harita.bolgeler[id]["ad"]
		var hk: String = o.hakim_of(id)
		match mini(sv, 3):
			1: o.kayit("Duyum: %s'da sözü geçen %s." % [ad, o.hakim_ad(hk)], "info")
			2: o.kayit("%s'daki güç dengesi artık belli: nüfuz payları defterinde." % ad, "info")
			3: o.kayit("%s'nın haraç ağı çözüldü: kim kimden topluyor, kim koruyor, biliyorsun." % ad, "good")
	return true

func isy_ogren(i: int) -> bool:
	var d := _d()
	isy_tazele(i)
	if d["isy"].has(str(i)):
		return false
	d["isy"][str(i)] = true
	return true

func hq_ogren(f: String, sv: int, sessiz: bool = false) -> void:
	var d := _d()
	if sv <= hq_bilinir(f):
		if sv >= hq_bilinir(f) and sv > 0:
			hq_tazele(f)
		return
	d["hq"][f] = sv
	hq_tazele(f)
	if not sessiz:
		if sv >= 2 and o.hq_yer(f) >= 0:
			o.kayit("%s karargâhı bulundu: %s (%s)." % [o.hakim_ad(f), o.harita.yerler[o.hq_yer(f)]["ad"], o.harita.bolgeler[o.hqb[f]]["ad"]], "good")
		else:
			o.kayit("%s karargâhının %s'da olduğu söyleniyor." % [o.hakim_ad(f), o.harita.bolgeler[o.hqb[f]]["ad"]], "info")
	o.degisti.emit()

func uye_ogren(uid: int) -> void:
	_d()["uye"][str(uid)] = true

# Bina panelini yakından açtın / içeri girdin: kimin koruduğunu kendi gözünle görürsün.
func gozle(i: int) -> void:
	if not o.isy.has(i):
		return
	var p: Vector3 = o.harita.yerler[i]["pos"]
	if o.ic_mekan == i or Vector2(p.x - o.oyuncu_pos.x, p.z - o.oyuncu_pos.z).length() < 30.0:
		isy_tazele(i)
		if isy_ogren(i):
			var hc: Dictionary = o.rakip_k.haracci(i)
			if not hc.is_empty():
				uye_ogren(hc["uid"])

# ---------- zaman ----------
# Her oyun saati: bulunduğun mahallede gözlem birikir; karargâh nöbetçilerini görürsen karargâhı öğrenirsin.
func saat() -> void:
	var d := _d()
	var id: String = o.oyuncu_bolge
	if id != "" and o.bolge.has(id):
		var s: int = int(d["sure"].get(id, 0)) + 60
		d["sure"][id] = s
		if s >= 60:
			bolge_ogren(id, 1, false)
		if s >= 8 * 60:
			bolge_ogren(id, 2, false)
		if s % 120 == 0 and seviye(id) >= 2:   # iki saatte bir: bir dükkânın kime ödediğini görürsün
			var l: Array = []
			for i in o.isy:
				if o.harita.yerler[i]["bolge"] == id and not d["isy"].has(str(i)) and o.FAK.has(o.kontrol(i)):
					l.append(i)
			if not l.is_empty():
				isy_ogren(l[o.rng.randi() % l.size()])
	for f in o.NPC:
		var h: int = o.hq_yer(f)
		if h >= 0:
			var p: Vector3 = o.harita.yerler[h]["pos"]
			if Vector2(p.x - o.oyuncu_pos.x, p.z - o.oyuncu_pos.z).length() < 90.0:
				hq_ogren(f, 2)
		# bildiğin karargâhın önünden geçtin ama nöbetçi yok: boşaltılmış
		var n: Dictionary = _not()["hq"].get(f, {})
		if not n.is_empty() and int(n["y"]) >= 0 and int(n["y"]) != h and not n.get("yok", false):
			var q: Vector3 = o.harita.yerler[int(n["y"])]["pos"]
			if Vector2(q.x - o.oyuncu_pos.x, q.z - o.oyuncu_pos.z).length() < 60.0:
				n["yok"] = true
				n["g"] = _gun()
				o.kayit("%s eski karargâhını (%s) boşaltmış; yeni yerini bilmiyorsun." % [o.hakim_ad(f), o.harita.yerler[int(n["y"])]["ad"]], "warn")
	_op_saat()

# Her gün: muhbir ağı bilgi taşır, kendi mahallelerin ve komşuları aydınlanır, tutsaklar konuşur.
func gun() -> void:
	var d := _d()
	for id in o.bolge:
		if o.hakim_of(id) == "oyuncu":
			bolge_ogren(id, 3)
			for k in o.KOMSU[id]:
				bolge_ogren(k, 1)
	for f in o.NPC:
		var m: int = o.muhbir.get(f, 0)
		if m <= 0:
			continue
		if hq_bilinir(f) < 1:
			hq_ogren(f, 1)
		for id in o.bolge:
			if o.hakim_of(id) == f:
				bolge_ogren(id, mini(m, 2), false)
		if m >= 2:
			for u in o.aile_uyeleri(f):
				if u["rutbe"] in ["ikinci", "kaptan", "danisman"]:
					uye_ogren(u["uid"])
		if m >= 3:
			hq_ogren(f, 2)
			if kasa_bilinen(f) < 0 and o.rng.randf() < 0.25:
				_kasa_bul(f)
	_kayip_gun()

func _kasa_bul(f: String) -> bool:
	var k := kasa_gercek(f)
	if k < 0:
		return false
	_d()["kasa"][f] = k
	isy_ogren(k)
	o.kayit("%s'nin en çok kazandığı yer: %s (%s). Oraya vurulursa keseleri sarsılır." % [o.hakim_ad(f), o.harita.yerler[k]["ad"], o.harita.bolgeler[o.harita.yerler[k]["bolge"]]["ad"]], "good")
	return true

# ---------- adamların ek özellikleri (tembel üretim) ----------
func hazirla(a: Dictionary) -> Dictionary:
	if a.has("gizlilik"):
		return a
	var r: RandomNumberGenerator = o.rng
	a["gizlilik"] = clampi(int(30 + r.randi() % 50 + (a.get("zeka", 50) - 50) * 0.3), 10, 95)
	a["agiz"] = clampi(35 + r.randi() % 55, 10, 95)
	var oz: Array = []
	var anahtar: Array = OZELLIK.keys()
	for k in 1 + (1 if r.randf() < 0.45 else 0):
		var x: String = anahtar[r.randi() % anahtar.size()]
		if not oz.has(x):
			oz.append(x)
	a["ozellik"] = oz
	if oz.has("geveze"):
		a["agiz"] = mini(a["agiz"], 40)
	if oz.has("sadik"):
		a["agiz"] = maxi(a["agiz"], 80)
	if oz.has("golge"):
		a["gizlilik"] = maxi(a["gizlilik"], 60)
	return a

func oz_var(a: Dictionary, k: String) -> bool:
	return hazirla(a)["ozellik"].has(k)

func ozellik_yazi(a: Dictionary) -> String:
	var l: Array = []
	for k in hazirla(a)["ozellik"]:
		l.append(OZELLIK[k][0])
	return ", ".join(l)

# ---------- görevler ----------
# Hedef: kesif -> mahalle id · takip -> aile · bul -> "hq:f" | "kasa:f" | "kayip:<adam id>" · sabotaj -> işyeri indeksi (str)
func hedefler(tur: String) -> Array:
	var l: Array = []
	match tur:
		"kesif":
			for id in o.bolge:
				if seviye(id) < 3:
					l.append([id, "%s  (%s)" % [o.harita.bolgeler[id]["ad"], ["bilinmiyor", "söylenti", "payları belli", "tam"][seviye(id)]]])
		"takip":
			for f in o.NPC:
				if not o.aile_uyeleri(f).is_empty():
					l.append([f, o.hakim_ad(f)])
		"bul":
			for f in o.NPC:
				if hq_bilinir(f) < 2:
					l.append(["hq:" + f, "%s karargâhı" % o.hakim_ad(f)])
				if kasa_bilinen(f) < 0:
					l.append(["kasa:" + f, "%s'nin kasası (en çok kazandığı yer)" % o.hakim_ad(f)])
			for k in _d()["kayip"]:
				var kp: Dictionary = _d()["kayip"][k]
				if not kp["bilinen"]:
					l.append(["kayip:" + k, "Kayıp adamın: %s" % kp.get("ad", "?")])
		"sabotaj":
			for i in o.isy:
				var f: String = o.kontrol(i)
				if o.NPC.has(f) and isy_bilinir(i):
					var kasa: bool = kasa_bilinen(f) == i
					l.append([str(i), "%s%s · %s" % ["★ " if kasa else "", o.harita.yerler[i]["ad"], o.hakim_ad(f)]])
			l.sort_custom(func(a, b): return a[1] < b[1])
	return l

func _zorluk(tur: String, hedef: String) -> float:
	var z: float = OP[tur]["zor"]
	var f := ""
	var id := ""
	match tur:
		"kesif":
			id = hedef
			f = o.hakim_of(id)
		"takip":
			f = hedef
		"bul":
			f = hedef.get_slice(":", 1)
			if hedef.begins_with("kayip:"):
				f = _d()["kayip"].get(hedef.get_slice(":", 1), {}).get("f", "")
			if hedef.begins_with("hq:"):
				z += 0.05
		"sabotaj":
			var i := int(hedef)
			id = o.harita.yerler[i]["bolge"]
			f = o.kontrol(i)
			if kasa_bilinen(f) == i:
				z += 0.1   # kasa iyi korunur
	if id != "" and o.FAK.has(f) and f != "oyuncu":
		z += o.bolge[id]["inf"].get(f, 0.0) / 400.0
	if o.NPC.has(f):
		z -= 0.04 * o.muhbir.get(f, 0)
		if o.gerginlik.savasta("oyuncu", f):
			z += 0.08   # savaşta herkes tetikte
	return z

func sans(a: Dictionary, tur: String, hedef: String) -> float:
	hazirla(a)
	var p: float = 0.62 + (a["gizlilik"] - 50) / 100.0 * 0.5 + (a["zeka"] - 50) / 100.0 * 0.3
	if tur == "sabotaj":
		p += (a["yumruk"] + a["bicak"] - 100) / 200.0 * 0.3
	if oz_var(a, "golge") and tur in ["kesif", "takip"]:
		p += 0.12
	if oz_var(a, "sokak") and tur == "kesif":
		p += 0.10
	if oz_var(a, "kavgaci") and tur == "sabotaj":
		p += 0.08
	if oz_var(a, "korkak"):
		p -= 0.08
	return clampf(p - _zorluk(tur, hedef), 0.08, 0.93)

func gorev_ver(adam_id: int, tur: String, hedef: String) -> Dictionary:
	if not o.buro_k.yazihane_var():
		return o.hata("Görev vermek için bir yazıhanen olmalı: adamların sana nereye rapor verecek?")
	var a: Dictionary = o.adam_bul(adam_id)
	if a.is_empty() or a["gorev"] != "":
		return o.hata("Adam boşta değil.")
	if hedef == "":
		return o.hata("Hedef seç.")
	hazirla(a)
	var d := _d()
	var g: Array = OP[tur]["gun"]
	var sure: int = (g[0] + o.rng.randi() % (g[1] - g[0] + 1)) * o.DAY
	if oz_var(a, "sabirli"):
		sure = int(sure * 1.4)
	if oz_var(a, "sokak"):
		sure = int(sure * 0.8)
	d["seq"] = int(d["seq"]) + 1
	d["op"].append({"id": d["seq"], "adam": adam_id, "tur": tur, "hedef": hedef, "basla": o.t, "bitis": o.t + sure, "sans": sans(a, tur, hedef)})
	a["gorev"] = "op"
	o.degisti.emit()
	return o.tamam("%s yola çıktı (%s · %s). Döndüğünde haber verir; dönmezse… bilemezsin." % [a["ad"], OP[tur]["ad"], hedef_ad(tur, hedef)])

func hedef_ad(tur: String, hedef: String) -> String:
	match tur:
		"kesif": return o.harita.bolgeler[hedef]["ad"]
		"takip": return o.hakim_ad(hedef)
		"bul":
			var f := hedef.get_slice(":", 1)
			if hedef.begins_with("hq:"):
				return "%s karargâhı" % o.hakim_ad(f)
			if hedef.begins_with("kasa:"):
				return "%s kasası" % o.hakim_ad(f)
			return "kayıp adam"
		"sabotaj": return o.harita.yerler[int(hedef)]["ad"]
	return "?"

func op_of(adam_id: int) -> Dictionary:
	for g in _d()["op"]:
		if g["adam"] == adam_id:
			return g
	return {}

func durum_yazi(a: Dictionary) -> String:
	if a["gorev"] == "kayip":
		var kp: Dictionary = _d()["kayip"].get(str(a["id"]), {})
		if kp.get("bilinen", false):
			if kp["durum"] == "tutsak":
				return "TUTSAK: %s elinde, %s'da tutuluyor. Baskınla kurtarabilirsin." % [o.hakim_ad(kp["f"]), o.harita.yerler[kp["yer"]]["ad"]]
		if kp.get("fidye", 0) > 0:
			return "KAYIP — %s fidye istiyor: %s" % [o.hakim_ad(kp["f"]), o.para(kp["fidye"])]
		return "KAYIP — dönmedi, ne olduğu bilinmiyor. 'Bul' göreviyle aratabilirsin."
	var g := op_of(a["id"])
	if g.is_empty():
		return "Görevde"
	var kalan: int = maxi(1, int(ceil((g["bitis"] - o.t) / 60.0)))
	return "%s: %s · ~%d saat sonra dönmesi bekleniyor" % [OP[g["tur"]]["ad"], hedef_ad(g["tur"], g["hedef"]), kalan]

func _op_saat() -> void:
	var d := _d()
	for g in d["op"].duplicate():
		if o.t >= g["bitis"]:
			d["op"].erase(g)
			_coz(g)

func _coz(g: Dictionary) -> void:
	var a: Dictionary = o.adam_bul(g["adam"])
	if a.is_empty():
		return
	a["gorev"] = ""
	var tur: String = g["tur"]
	var hedef: String = g["hedef"]
	if o.rng.randf() < g["sans"]:
		_basari(a, tur, hedef)
		return
	# başarısız: eli boş mu döndü, yakalandı mı, öldü mü?
	var f := _aile(tur, hedef)
	var dovus: float = (a["yumruk"] + a["bicak"]) / 200.0
	var risk: float = OP[tur]["risk"]
	if oz_var(a, "korkak"):
		risk *= 0.5
	var r: float = o.rng.randf()
	var olum: float = 0.07 * risk * (1.2 - dovus)
	var yakalan: float = 0.18 * risk * (1.1 - dovus * 0.5)
	if oz_var(a, "kavgaci"):
		yakalan *= 0.7
		olum *= 1.2
	if f == "" or not o.NPC.has(f):
		olum *= 0.4
		yakalan = 0.0
	if r < olum:
		_kaybet(a, f, "olu")
	elif r < olum + yakalan:
		_kaybet(a, f, "tutsak")
	else:
		var m := "%s döndü: %s işi tutmadı, eli boş." % [a["ad"], OP[tur]["ad"]]
		if o.NPC.has(f) and o.rng.randf() < 0.4:
			o.gerginlik.ekle(f, "oyuncu", 2.0, "adamın etrafı kolaçan ederken görüldü")
			m += " Üstelik fark edilmiş: %s tetikte." % o.hakim_ad(f)
		if tur == "sabotaj" and o.rng.randf() < 0.35:
			o.yarala(a, 2 + o.rng.randi() % 3)
			m += " Yaralı döndü."
		o.kayit(m, "warn")
	o.degisti.emit()

func _aile(tur: String, hedef: String) -> String:
	match tur:
		"kesif": return o.hakim_of(hedef)
		"takip": return hedef
		"bul":
			if hedef.begins_with("kayip:"):
				return _d()["kayip"].get(hedef.get_slice(":", 1), {}).get("f", "")
			return hedef.get_slice(":", 1)
		"sabotaj": return o.kontrol(int(hedef))
	return ""

func _basari(a: Dictionary, tur: String, hedef: String) -> void:
	var dolu: bool = oz_var(a, "sabirli")
	match tur:
		"kesif":
			var eski := seviye(hedef)
			bolge_ogren(hedef, mini(3, eski + (2 if dolu or o.rng.randf() < 0.5 else 1)))
			var ogr := 0
			for i in o.isy:
				if o.harita.yerler[i]["bolge"] == hedef and o.FAK.has(o.kontrol(i)) and o.rng.randf() < (0.6 if dolu else 0.4):
					if isy_ogren(i):
						ogr += 1
			var f: String = o.hakim_of(hedef)
			var ek := ""
			if o.NPC.has(f) and o.hqb.get(f, "") == hedef and o.rng.randf() < 0.5:
				hq_ogren(f, 2, true)
				ek = " Karargâhları da burada: %s!" % o.harita.yerler[o.hq_yer(f)]["ad"]
			o.kayit("%s keşiften döndü: %s artık %s. %d işyerinin kime ödediği belli.%s" % [a["ad"], o.harita.bolgeler[hedef]["ad"],
				["bilinmiyor", "söylenti düzeyinde", "güç dengesiyle belli", "haraç ağıyla çözülmüş"][seviye(hedef)], ogr, ek], "good")
		"takip":
			var f: String = hedef
			var aday: Array = o.aile_uyeleri(f).filter(func(u): return u["rutbe"] in ["kaptan", "asker", "ikinci"])
			if aday.is_empty():
				o.kayit("%s döndü: %s adamlarından kimseyi yakalayamadı." % [a["ad"], o.hakim_ad(f)], "info")
				return
			var u: Dictionary = aday[o.rng.randi() % aday.size()]
			uye_ogren(u["uid"])
			var topl: Array = []
			for i in o.isy:
				if int(o.isy[i].get("hc", -1)) == u["uid"] or (o.kontrol(i) == f and o.rng.randf() < 0.08):
					isy_ogren(i)
					topl.append(o.harita.yerler[i]["ad"])
			var m := "%s, %s'i günlerce izledi." % [a["ad"], o.uye_ad(u)]
			if not topl.is_empty():
				m += " Uğradığı yerler: %s." % ", ".join(topl.slice(0, 4))
			if o.rng.randf() < (0.55 if dolu else 0.35) and hq_bilinir(f) < 2:
				hq_ogren(f, 2, true)
				m += " Akşamları rapor verdiği yer: %s — %s karargâhı!" % [o.harita.yerler[o.hq_yer(f)]["ad"], o.hakim_ad(f)]
			if kasa_bilinen(f) < 0 and o.rng.randf() < 0.25:
				m += " Topladığı parayı götürdüğü yer de belli oldu."
				_kasa_bul(f)
			if o.rng.randf() < 0.2 and o.koz_k.has_method("arastir_bedava"):
				o.koz_k.arastir_bedava(u["uid"])
			o.kayit(m, "good")
		"bul":
			var f := hedef.get_slice(":", 1)
			if hedef.begins_with("hq:"):
				hq_ogren(f, 2, true)
				o.kayit("%s buldu: %s karargâhı %s'da, %s." % [a["ad"], o.hakim_ad(f), o.harita.bolgeler[o.hqb[f]]["ad"], o.harita.yerler[o.hq_yer(f)]["ad"]], "good")
			elif hedef.begins_with("kasa:"):
				if not _kasa_bul(f):
					o.kayit("%s döndü: %s'nin kayda değer bir kasası yok gibi." % [a["ad"], o.hakim_ad(f)], "info")
			else:
				var kp: Dictionary = _d()["kayip"].get(f, {})
				if kp.is_empty():
					return
				kp["bilinen"] = true
				var k_ad: String = kp.get("ad", "?")
				if kp["durum"] == "olu":
					o.kayit("%s acı haberle döndü: %s öldürülmüş. Cesedi %s yakınında bulunmuş." % [a["ad"], k_ad, o.harita.bolgeler[o.harita.yerler[kp["yer"]]["bolge"]]["ad"]], "bad")
					_kayip_sil(f)
				else:
					o.kayit("%s buldu: %s, %s elinde — %s'da tutuluyor. Baskın yapıp kurtarabilirsin." % [a["ad"], k_ad, o.hakim_ad(kp["f"]), o.harita.yerler[kp["yer"]]["ad"]], "good")
		"sabotaj":
			var i := int(hedef)
			var f: String = o.kontrol(i)
			if not o.NPC.has(f):
				o.kayit("%s döndü: %s artık kimseye ödemiyor, iş yersiz kaldı." % [a["ad"], o.harita.yerler[i]["ad"]], "info")
				return
			var kasa: bool = kasa_bilinen(f) == i
			var zarar: float = o.haftalik(i) * (6.0 if kasa else 3.0)
			o.rakip_k.fk(f)["kasa"] -= zarar
			o.rakip_k.darbe(f, 0.3 if kasa else 0.12)
			o.add_inf(o.bolge[o.harita.yerler[i]["bolge"]], f, -(6.0 if kasa else 3.0))
			o.isy[i]["hasar_t"] = o.t + 6 * o.DAY
			o.ofke[f] = minf(100.0, o.ofke[f] + (14.0 if kasa else 7.0))
			var iz: bool = o.rng.randf() < 0.45 - a["gizlilik"] / 250.0
			if iz:
				o.gerginlik.ekle(f, "oyuncu", 8.0, "%s baskınının arkasında sen varsın" % o.harita.yerler[i]["ad"])
			else:
				var baska: Array = o.NPC.filter(func(x): return x != f)
				o.gerginlik.ekle(f, baska[o.rng.randi() % baska.size()], 6.0, "%s baskını" % o.harita.yerler[i]["ad"])
			o.kayit("%s işi bitirdi: %s darmadağın. %s %s kaybetti%s%s" % [a["ad"], o.harita.yerler[i]["ad"], o.hakim_ad(f), o.para(zarar),
				" — kesesi ciddi sarsıldı!" if kasa else ".", " Ama iz bıraktı: senden şüpheleniyorlar." if iz else " Suçu başka bir aileye yıktılar."], "good")
	o.degisti.emit()

# ---------- kayıp / tutsak ----------
func _kaybet(a: Dictionary, f: String, durum: String) -> void:
	var yer: int = o.hq_yer(f)
	var alt: Array = []
	for i in o.isy:
		if o.kontrol(i) == f:
			alt.append(i)
	if (yer < 0 or o.rng.randf() < 0.45) and not alt.is_empty():
		yer = alt[o.rng.randi() % alt.size()]
	if yer < 0:
		durum = "olu"
		yer = 0
	a["gorev"] = "kayip"
	_d()["kayip"][str(a["id"])] = {"ad": a["ad"], "f": f, "durum": durum, "yer": yer, "bilinen": false, "t": o.t, "fidye": 0,
		"haber_t": o.t + (1 + o.rng.randi() % 4) * o.DAY}
	o.kayit("%s dönmedi. Ne olduğunu bilmiyorsun — yakalanmış da olabilir, ölmüş de." % a["ad"], "bad")

func _kayip_sil(k: String) -> void:
	_d()["kayip"].erase(k)
	var a: Dictionary = o.adam_bul(int(k))
	if not a.is_empty():
		o.adamlar.erase(a)

func _kayip_gun() -> void:
	var d := _d()
	for k in d["kayip"].keys():
		var kp: Dictionary = d["kayip"][k]
		var a: Dictionary = o.adam_bul(int(k))
		if a.is_empty():
			d["kayip"].erase(k)
			continue
		var f: String = kp["f"]
		if kp["durum"] == "olu":
			if o.t >= kp["haber_t"] and not kp["bilinen"]:
				o.kayit("Gazete: nehirden bir ceset çıkarıldı. Tarif %s'e uyuyor. Artık dönmeyeceğini biliyorsun." % kp["ad"], "bad")
				_kayip_sil(k)
			continue
		# tutsak: sorgu, konuşma, fidye, infaz
		hazirla(a)
		var gun: float = (o.t - kp["t"]) / float(o.DAY)
		var konus: float = (100.0 - a["agiz"]) / 100.0 * 0.22 + (0.1 if oz_var(a, "kumarbaz") else 0.0) - (0.1 if oz_var(a, "sadik") else 0.0)
		if o.rng.randf() < konus:
			_ifsa(a, f)
		if kp["fidye"] == 0 and gun >= 2.0 and not o.gerginlik.savasta("oyuncu", f) and o.rng.randf() < 0.3:
			kp["fidye"] = int(round((150.0 + o.beceri(a) * 4.0) / 10.0) * 10.0)
			o.kayit("Kapına bir zarf bırakılmış: %s, %s'i tutuyor. Fidye: %s. Yeri yazmıyor." % [o.hakim_ad(f), kp["ad"], o.para(kp["fidye"])], "warn")
		if gun >= 5.0 and o.rng.randf() < 0.08 + (0.1 if o.gerginlik.savasta("oyuncu", f) else 0.0):
			kp["durum"] = "olu"
			kp["haber_t"] = o.t + (1 + o.rng.randi() % 3) * o.DAY
			kp["bilinen"] = false

# Tutsak adam konuştu: aile senin hakkında bir şey öğrenir. Sen yalnızca sonucunu görürsün.
func _ifsa(a: Dictionary, f: String) -> void:
	o.ofke[f] = minf(100.0, o.ofke[f] + 10.0)
	o.gerginlik.ekle(f, "oyuncu", 5.0, "%s sorguda konuştu" % a["ad"])
	var r: float = o.rng.randf()
	var harac: Array = o.isy.keys().filter(func(i): return o.isy[i]["haracli"] and not o.isy[i]["sahip"])
	if r < 0.4 and not harac.is_empty():
		var i: int = harac[o.rng.randi() % harac.size()]
		o.isy[i]["haracli"] = false
		o.isy[i]["birikim"] = 0.0
		o.kayit("%s esnafı haracı kesti: %s adamları gelip 'artık bize ödersiniz' demiş. Birileri konuşmuş olmalı." % [o.harita.yerler[i]["ad"], o.hakim_ad(f)], "bad")
	elif r < 0.7:
		o.arama = clampf(o.arama + 8.0, 0.0, 100.0)
		o.kayit("Polis birden fazla şey biliyor gibi: dosyan kabardı. Bir yerden sızıntı var.", "bad")
	else:
		var y: int = o.buro_k.yazihane()
		if y >= 0:
			_d()["ifsa_yzh"] = _d().get("ifsa_yzh", {})
			_d()["ifsa_yzh"][f] = true
			o.kayit("Yazıhanenin önünde yabancı yüzler dolaşıyor. Yerini biliyorlar.", "bad")

func fidye_ode(k: String) -> Dictionary:
	var kp: Dictionary = _d()["kayip"].get(k, {})
	if kp.is_empty() or kp["fidye"] <= 0 or kp["durum"] != "tutsak":
		return o.hata("Fidye teklifi yok.")
	if not o.harcama(kp["fidye"], "kirli", "Fidye"):
		return o.hata("Fidye için %s kirli para lazım." % o.para(kp["fidye"]))
	var a: Dictionary = o.adam_bul(int(k))
	_d()["kayip"].erase(k)
	if not a.is_empty():
		a["gorev"] = ""
		o.yarala(a, 3)
		a["sadakat"] = minf(100.0, a.get("sadakat", 60) + 15.0)
	o.degisti.emit()
	return o.tamam("Fidye ödendi. %s hırpalanmış halde kapına bırakıldı; sana minnettar." % kp["ad"])

func ekipten_sil(k: String) -> Dictionary:
	if not _d()["kayip"].has(k):
		return o.hata("Kayıp değil.")
	var ad: String = _d()["kayip"][k]["ad"]
	_kayip_sil(k)
	o.degisti.emit()
	return o.tamam("%s'in adını defterden sildin." % ad)

# Bu binada bildiğin bir tutsak var mı? (baskın için)
func tutsak_burada(i: int) -> String:
	for k in _d()["kayip"]:
		var kp: Dictionary = _d()["kayip"][k]
		if kp["durum"] == "tutsak" and kp["bilinen"] and kp["yer"] == i:
			return k
	return ""

func baskin_guc(i: int) -> Array:
	var k := tutsak_burada(i)
	var f: String = _d()["kayip"][k]["f"]
	var biz: float = o.guc()
	var onlar: float = 3.0 + o.kudret(f) * 0.6 + (5.0 if o.hq_yer(f) == i else 0.0)
	return [biz, onlar]

# Oyuncunun yönettiği baskın: yakında olmalısın; yanındaki boştaki adamlar seninle gelir.
func baskin(i: int) -> Dictionary:
	var k := tutsak_burada(i)
	if k == "":
		return o.hata("Burada bildiğin bir tutsak yok.")
	var p: Vector3 = o.harita.yerler[i]["pos"]
	if Vector2(p.x - o.oyuncu_pos.x, p.z - o.oyuncu_pos.z).length() > 60.0:
		return o.hata("Baskın için binanın dibinde olmalısın.")
	var kp: Dictionary = _d()["kayip"][k]
	var f: String = kp["f"]
	var g := baskin_guc(i)
	var pr: float = clampf(g[0] / (g[0] + g[1]) * 1.1, 0.1, 0.9)
	o.ofke[f] = minf(100.0, o.ofke[f] + 18.0)
	o.gerginlik.ekle(f, "oyuncu", 12.0, "%s baskını" % o.harita.yerler[i]["ad"])
	o.arama = clampf(o.arama + 6.0, 0.0, 100.0)
	if o.rng.randf() < pr:
		var a: Dictionary = o.adam_bul(int(k))
		_d()["kayip"].erase(k)
		if not a.is_empty():
			a["gorev"] = ""
			o.yarala(a, 2)
			a["sadakat"] = minf(100.0, a.get("sadakat", 60) + 25.0)
		o.rakip_k._kayip(f, 1 + o.rng.randi() % 2, 0.4)
		o.degisti.emit()
		return o.tamam("Kapı kırıldı, silahlar konuştu: %s kurtarıldı! %s ağır kayıp verdi; bunu unutmayacaklar." % [kp["ad"], o.hakim_ad(f)])
	var bos: Array = o.bos_adamlar()
	var m := "Baskın püskürtüldü."
	if not bos.is_empty():
		var y: Dictionary = bos[o.rng.randi() % bos.size()]
		o.yarala(y, 3 + o.rng.randi() % 3)
		m += " %s yaralandı." % y["ad"]
	if o.rng.randf() < 0.3:
		kp["yer"] = o.hq_yer(f) if o.hq_yer(f) >= 0 else kp["yer"]
		kp["bilinen"] = kp["yer"] == i
		if not kp["bilinen"]:
			m += " Tutsağı başka yere taşıdılar; yeniden bulman gerek."
	o.degisti.emit()
	return o.hata(m)
