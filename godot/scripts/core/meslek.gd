extends RefCounted
# Meslekler (web prototipindeki meslek.js): düz bir işe gir, öğren, sonra işletmesini al.
# Tanınırlık ve korku işe kabulü etkiler; bazı işler korkuyu sever, bazıları yüzünü saklamanı ister.

const MESLEKLER := {
	"taksi": {"ad": "Taksi şoförü", "isletme": "Taksi filosu", "maas": 27, "fiyat": 1800, "ciro": 0.07,
		"sevW": 0.6, "korW": 0.0, "tanC": 0.55, "taban": 60,
		"ac": "Şehrin sokaklarını ezbere öğrenirsin. Tecrübeyle yürüyüş hızın artar. Korkulan ve adı kötüye çıkmış şoförü kimse çağırmaz.",
		"perk": "Yürüyüş hızı (en çok +%40)"},
	"hamal": {"ad": "Liman hamalı", "isletme": "Nakliye şirketi", "maas": 24, "fiyat": 1600, "ciro": 0.07,
		"sevW": 0.1, "korW": 0.8, "tanC": 0.1, "taban": 62,
		"ac": "Sendika adamlarıyla omuz omuza çalışırsın. Korkulan adam rahat iş bulur. Tecrübeyle yolda pusuya düşmen zorlaşır.",
		"perk": "Pusu riski (en çok −%25)"},
	"berber": {"ad": "Berber çırağı", "isletme": "Berber salonu", "maas": 21, "fiyat": 1200, "ciro": 0.08,
		"sevW": 0.9, "korW": -0.3, "tanC": 0.2, "taban": 60,
		"ac": "Mahallenin dedikodusu koltuğundan akar. Sevilen adam burada tutunur. Tecrübeyle halkın sevgisi artar.",
		"perk": "Halk sevgisi (ayda +3)"},
	"katip": {"ad": "Defter katibi", "isletme": "Muhasebe bürosu", "maas": 30, "fiyat": 2000, "ciro": 0.06,
		"sevW": 0.3, "korW": -0.2, "tanC": 0.6, "taban": 62,
		"ac": "Rakamlarla uğraşırsın. Temiz isim ister. Tecrübeyle aklama ücreti düşer, kapasite büyür.",
		"perk": "Aklama (−%30 ücret, +%40 kapasite)"},
}
const BECERI_AD := ["Çaylak", "Tecrübeli", "Usta", "Üstat"]

# Kariyer basamakları: her ilan bir basamağa aittir. Şartları tutmayan başvuramaz.
# xp: o meslekteki tecrübe · yet: beceri ağacı puanları · sicil: kirli sicil üst sınırı (yol_k.kotu)
# Basamak yükseldikçe ücret artar; çalıştığın işte şartları tutunca patron terfi verir.
const KADEME := {
	"taksi": [
		{"ad": "Garaj yamağı", "x": 0.7, "xp": 0, "yet": {}},
		{"ad": "Kiralık taksi şoförü", "x": 1.0, "xp": 8, "yet": {"surus": 18}},
		{"ad": "Otel şoförü", "x": 1.4, "xp": 30, "yet": {"surus": 32, "ikna": 18}, "sicil": 40},
		{"ad": "Özel şoför", "x": 1.9, "xp": 55, "yet": {"surus": 45, "ikna": 30}, "sicil": 25},
	],
	"hamal": [
		{"ad": "Gündelikçi", "x": 0.7, "xp": 0, "yet": {}},
		{"ad": "Rıhtım hamalı", "x": 1.0, "xp": 8, "yet": {"yakin": 25}},
		{"ad": "Vinç başı", "x": 1.4, "xp": 30, "yet": {"yakin": 35, "surus": 15}},
		{"ad": "Ustabaşı", "x": 1.9, "xp": 55, "yet": {"yakin": 42, "korku": 20}},
	],
	"berber": [
		{"ad": "Süpürgeci çırak", "x": 0.7, "xp": 0, "yet": {}},
		{"ad": "Kalfa", "x": 1.0, "xp": 10, "yet": {"ikna": 25}},
		{"ad": "Berber", "x": 1.4, "xp": 32, "yet": {"ikna": 35, "nisan": 15}},
		{"ad": "Usta berber", "x": 1.9, "xp": 58, "yet": {"ikna": 48}, "sicil": 40},
	],
	"katip": [
		{"ad": "Ayak işleri", "x": 0.7, "xp": 0, "yet": {}, "sicil": 60},
		{"ad": "Defter katibi", "x": 1.0, "xp": 8, "yet": {"pazarlik": 18}, "sicil": 45},
		{"ad": "Muhasip", "x": 1.45, "xp": 32, "yet": {"pazarlik": 32, "ikna": 22}, "sicil": 30},
		{"ad": "Baş muhasip", "x": 2.0, "xp": 58, "yet": {"pazarlik": 45, "ikna": 32}, "sicil": 15},
	],
}
const ISLETME_XP := 50.0   # işletmesini almak için "Usta" olmalısın

var oyun: Node

func _init(o: Node) -> void:
	oyun = o

static func yeni() -> Dictionary:
	return {"is": {}, "beceri": {"taksi": 0.0, "hamal": 0.0, "berber": 0.0, "katip": 0.0}, "isletme": {}, "kad": {}}

static func seviye(xp: float) -> int:
	return 3 if xp >= 75.0 else 2 if xp >= 50.0 else 1 if xp >= 25.0 else 0

# İşe kabul puanı (≥ eşik ise alınırsın)
func kabul(j: String, bid: String) -> Dictionary:
	var m: Dictionary = MESLEKLER[j]
	var b: Dictionary = oyun.bolge[bid]
	var e: Dictionary = oyun.etki(b, bid)
	var kotu: float = b["tan"] * (0.2 + 0.8 * b["kor"] / 100.0) + 0.3 * oyun.arama
	var iyi: float = 12.0 * (b["tan"] / 100.0) * (b["sev"] / 100.0)
	var referans := 4.0 if b["tan"] < 10.0 else 0.0
	var puan: float = m["taban"] + 0.3 * oyun.mes["beceri"][j] + 35.0 * e["s"] * m["sevW"] + 30.0 * e["k"] * m["korW"] - m["tanC"] * kotu + iyi - referans
	puan -= maxf(0.0, oyun.yol_k.kotu() - 25.0) * 0.8   # sicili kirli olana iş vermezler
	return {"puan": int(round(puan)), "esik": 50, "ok": puan >= 50.0}

func kademe(j: String, k: int) -> Dictionary:
	return KADEME[j][clampi(k, 0, KADEME[j].size() - 1)]

func kademe_ad(j: String, k: int) -> String:
	return kademe(j, k)["ad"]

# Basamağın eksik şartları (boşsa başvurabilirsin).
func eksikler(j: String, k: int) -> Array:
	var K: Dictionary = kademe(j, k)
	var e: Array = []
	var xp: float = oyun.mes["beceri"][j]
	if xp < K["xp"]:
		e.append("%s tecrübesi %d/%d" % [MESLEKLER[j]["ad"], int(xp), K["xp"]])
	var Y: RefCounted = oyun.yet_k
	for y in K["yet"]:
		if Y.puan(y) < float(K["yet"][y]):
			e.append("%s %d/%d" % [Y.YET[y]["ad"], int(Y.puan(y)), K["yet"][y]])
	if K.has("sicil") and oyun.yol_k.kotu() > float(K["sicil"]):
		e.append("sicil fazla kirli")
	return e

func sartlar_yazi(j: String, k: int) -> String:
	var K: Dictionary = kademe(j, k)
	var p: Array = []
	if K["xp"] > 0:
		p.append("tecrübe %d" % K["xp"])
	for y in K["yet"]:
		p.append("%s %d" % [oyun.yet_k.YET[y]["ad"], K["yet"][y]])
	if K.has("sicil"):
		p.append("temiz sicil")
	return "şart yok" if p.is_empty() else ", ".join(p)

func ulasilan(j: String) -> int:
	return int(oyun.mes.get("kad", {}).get(j, -1))

func tecrube(j: String) -> float:
	return oyun.mes["beceri"][j] / 100.0

# Becerinin etkisi: işletmesi senin ise tam, değilse çeyreği.
func etki_guc(j: String) -> float:
	return tecrube(j) * (1.0 if oyun.mes["isletme"].has(j) else 0.25)

func maas_gun(j: String, bid: String) -> float:
	var m: Dictionary = MESLEKLER[j]
	var b: Dictionary = oyun.bolge[bid]
	return round(m["maas"] * (0.7 + 0.8 * tecrube(j)) * (0.8 + 0.08 * b["servet"]) * 10.0) / 10.0

func isletme_gelir(j: String) -> int:
	var m: Dictionary = MESLEKLER[j]
	return int(round(m["fiyat"] * m["ciro"] * (0.6 + 0.8 * tecrube(j))))

# --- diğer sistemlere kancalar ---
func yurume_carpan() -> float:
	return 1.0 + 0.4 * etki_guc("taksi")

func pusu_carpan() -> float:
	return 1.0 - 0.25 * etki_guc("hamal")

func aklama_ucret(ucret: float) -> float:
	return ucret * (1.0 - 0.3 * etki_guc("katip"))

func aklama_kapasite() -> float:
	return 1.0 + 0.4 * etki_guc("katip")

func calisiyor() -> bool:
	return not oyun.mes["is"].is_empty()

# --- dönemsel gerçekçilik ---
const TUR_MESLEK := {"esnaf": "berber", "eglence": "taksi", "luks": "katip", "atolye": "hamal", "depo": "hamal", "konut": "katip"}
const MEVSIM_CARPAN := {
	"taksi": [1.0, 1.15, 1.0, 0.9], "hamal": [1.0, 0.95, 1.1, 1.15],
	"berber": [1.05, 1.0, 0.95, 0.9], "katip": [1.0, 0.9, 1.1, 1.15]}   # ilkbahar, yaz, sonbahar, kış
const TATILLER := [[1, 1, "Yılbaşı"], [10, 1, "Hasat Bayramı"]]   # ay_yil, ay_gun

func pazar_mi() -> bool:
	return (oyun.tarih()["gun"] % 7) == 6

func tatil_adi() -> String:
	var d: Dictionary = oyun.tarih()
	for h in TATILLER:
		if d["ay_yil"] == h[0] and d["ay_gun"] == h[1]:
			return h[2]
	if pazar_mi():
		return "Pazar"
	return ""

# Ekonomi dalgası: kriz / refah, ±%12
func ekonomi() -> float:
	return 1.0 + 0.12 * sin(float(oyun.tarih()["ay"]) * 0.52)

func donem_carpan(j: String) -> float:
	var ms: int = (int(oyun.tarih()["ay"]) % 12) / 3
	return MEVSIM_CARPAN[j][ms] * ekonomi()

func donem_yazi() -> String:
	var e := ekonomi()
	return "%s · %s" % [oyun.mevsim(), "ekonomi canlı" if e > 1.06 else "ekonomi durgun" if e < 0.94 else "ekonomi normal"]

# --- gazete ilanları: her gün değişir ---
# Kayıtlı ilan panosu: yalnızca gazete okunduğunda (gazete.gd ilan_yenile) güncellenir.
func ilanlar() -> Array:
	return oyun.gaz.get("ilan", [])

func ilan_uret() -> Array:
	var g: int = oyun.tarih()["gun"]
	var _ilan: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = g * 7919 + 13 + oyun.tohum
	var adaylar: Array = []
	for i in oyun.isy:
		var r: Dictionary = oyun.isy[i]
		if r["sahip"] or not TUR_MESLEK.has(r["tur"]):
			continue
		adaylar.append(i)
	adaylar.sort()
	for n in 6:
		if adaylar.is_empty():
			break
		var i: int = adaylar[rng.randi() % adaylar.size()]
		adaylar.erase(i)
		var j: String = TUR_MESLEK[oyun.isy[i]["tur"]]
		var bid: String = oyun.harita.yerler[i]["bolge"]
		# zengin mahallede üst basamak ilanı daha sık; üst basamak her zaman nadir
		var k := 0
		var sv: int = int(oyun.bolge[bid]["servet"]) if oyun.bolge.has(bid) else 2
		for adim in 3:
			if rng.randf() < 0.3 + 0.05 * sv:
				k += 1
			else:
				break
		_ilan.append({"j": j, "k": k, "bina": i, "bolge": bid, "carpan": snappedf(rng.randf_range(0.85, 1.2), 0.05)})
	return _ilan

# --- eylemler ---
func is_gir(j: String, bid: String, bina: int = -1, carpan: float = 1.0, k: int = 0) -> Dictionary:
	var M: Dictionary = oyun.mes
	if not MESLEKLER.has(j):
		return oyun.hata("Böyle bir meslek yok.")
	if not oyun.bolge.has(bid):
		return oyun.hata("Bu mahallede iş yok.")
	if not M["is"].is_empty():
		return oyun.hata("Zaten bir işte çalışıyorsun. Önce ayrıl.")
	var eks := eksikler(j, k)
	if not eks.is_empty():
		return oyun.hata("%s için şartları tutmuyorsun: %s." % [kademe_ad(j, k), ", ".join(eks)])
	var kb := kabul(j, bid)
	if not kb["ok"]:
		var b: Dictionary = oyun.bolge[bid]
		var neden := "Mahalle senden korkuyor; kimse başına iş açmak istemiyor." if b["tan"] > 30.0 and b["kor"] > 35.0 else "Mahalle sana güvenmiyor."
		return oyun.hata("%s olarak seni almadılar (puan %d/%d). %s" % [kademe_ad(j, k), kb["puan"], kb["esik"], neden])
	var gn: int = oyun.tarih()["gun"]
	M["is"] = {"j": j, "k": k, "b": bid, "gun": 0, "tgun": 0, "bina": bina, "carpan": carpan, "son": gn}
	_ulas(j, k)
	var yer := " (%s)" % oyun.harita.yerler[bina]["ad"] if bina >= 0 else ""
	oyun.kayit("%s (%s) olarak işe girdin%s. Her gün iş yerine gidip (J) mesai yapmalısın; ücret mesai bitince orada ödenir (~%s/mesai)." % [kademe_ad(j, k), MESLEKLER[j]["ad"], yer, oyun.para(mesai_ucret())], "good")
	return oyun.tamam()

func mesai_ucret() -> int:
	var I: Dictionary = oyun.mes["is"]
	if I.is_empty():
		return 0
	return int(round(maas_gun(I["j"], I["b"]) * kademe(I["j"], int(I.get("k", 1)))["x"] * I.get("carpan", 1.0) * donem_carpan(I["j"])))

func _ulas(j: String, k: int) -> void:
	if not oyun.mes.has("kad"):
		oyun.mes["kad"] = {}
	oyun.mes["kad"][j] = maxi(ulasilan(j), k)

# Şu an mesaiye başlanamıyorsa nedeni; başlanabiliyorsa boş.
func mesai_engeli() -> String:
	if not oyun.vardiya.is_empty():
		return "Zaten çalışıyorsun."
	var th := tatil_adi()
	if th != "":
		return "Bugün %s: iş yeri kapalı." % th
	var I: Dictionary = oyun.mes["is"]
	if not I.is_empty() and int(I.get("mgun", -1)) == int(oyun.tarih()["gun"]):
		return "Bugünkü mesaini yaptın; yarın 07:00'de gel."
	var gdk: int = oyun.t % oyun.DAY
	if gdk < MESAI_BAS * 60 or gdk >= MESAI_BIT * 60 - 60:
		return "Mesai %02d:00–%02d:00; en geç %02d:00'te başlamalısın." % [MESAI_BAS, MESAI_BIT, MESAI_BIT - 1]
	return oyun.kis_k.calisma_engeli()

# Mesai saati sabittir: 07:00'de başlar, 16:00'da biter. Geç gelen yine 16:00'da çıkar;
# ücret çalışılan süreyle orantılıdır (07:30'a kadar gelen tam alır).
const MESAI_BAS := 7
const MESAI_BIT := 16
const MESAI_TOLERANS := 30

# İş yerinde mesaiyi başlat (arayüz yakınlığı denetler)
# yoldan: mesai saatinde yola çıkıldıysa, varış 16:00'dan önceyse mesai başlar.
func mesai_baslat(i: int, yoldan: bool = false) -> Dictionary:
	var I: Dictionary = oyun.mes["is"]
	if I.is_empty() or I.get("bina", -1) != i:
		return oyun.hata("Burası senin iş yerin değil.")
	var engel: String = mesai_engeli()
	if yoldan and engel.begins_with("Mesai ") and oyun.t % oyun.DAY < MESAI_BIT * 60 - 15:
		engel = oyun.kis_k.calisma_engeli()   # yola zamanında çıktın, biraz geç vardın
	if engel != "":
		return oyun.hata(engel)
	var gun_bas: int = oyun.t - oyun.t % oyun.DAY
	var bitis: int = gun_bas + MESAI_BIT * 60
	var tam: int = (MESAI_BIT - MESAI_BAS) * 60
	var gec: int = maxi(0, oyun.t - (gun_bas + MESAI_BAS * 60 + MESAI_TOLERANS))
	var ucret: int = mesai_ucret()
	if gec > 0:
		ucret = maxi(1, int(round(float(ucret) * float(bitis - oyun.t) / float(tam))))
	I["mgun"] = int(oyun.tarih()["gun"])
	oyun.vardiya = {"bina": i, "bitis": bitis, "ucret": ucret, "meslek": true}
	var not_: String = " Geç kaldın (%d dk): ücretin kesildi." % (gec + MESAI_TOLERANS) if gec > 0 else ""
	oyun.kayit("%s mesaisi başladı (16:00'ya kadar, %s).%s" % [MESLEKLER[I["j"]]["ad"], oyun.para(ucret), not_], "warn" if gec > 0 else "info")
	return oyun.tamam("Mesaiye başladın; 16:00'da biter, ücret orada ödenir." + not_)

# Mesai bitti: ücret ödenmiş olur; beceri ve yorgunluk güncellenir
func mesai_bitti() -> void:
	var M: Dictionary = oyun.mes
	if M["is"].is_empty():
		return
	var j: String = M["is"]["j"]
	var m: Dictionary = MESLEKLER[j]
	M["is"]["son"] = oyun.tarih()["gun"]
	M["is"]["gun"] += 1
	oyun.kis_k.oz_ekle({"taksi": "taksici_dostu", "hamal": "dayanikli", "berber": "mahalleli", "katip": "hesapci"}[j], 1.2)
	oyun.kis_k.degis("yorgun", 6.0)
	oyun.yet_k.meslek(j)
	var xp: float = M["beceri"][j]
	M["beceri"][j] = minf(100.0, xp + 1.2 * (1.0 - xp / 115.0))
	if seviye(M["beceri"][j]) > seviye(xp):
		oyun.kayit("%s işinde \"%s\" oldun." % [m["ad"], BECERI_AD[seviye(M["beceri"][j])]], "good")
	# terfi: bir üst basamağın şartlarını tutuyorsan ve en az 6 mesaidir bu basamaktaysan
	var k: int = int(M["is"].get("k", 1))
	if k < KADEME[j].size() - 1 and M["is"]["gun"] - int(M["is"].get("tgun", 0)) >= 6:
		var eks := eksikler(j, k + 1)
		if eks.is_empty():
			M["is"]["k"] = k + 1
			M["is"]["tgun"] = M["is"]["gun"]
			_ulas(j, k + 1)
			oyun.kayit("TERFİ: patron seni %s yaptı. Mesai ücretin artık ~%s." % [kademe_ad(j, k + 1), oyun.para(mesai_ucret())], "good")
		elif M["is"]["gun"] % 10 == 0:
			oyun.kayit("Patron: \"%s olmak için daha çok şey öğrenmen lazım\" (%s)." % [kademe_ad(j, k + 1), ", ".join(eks)], "info")

func is_birak() -> Dictionary:
	if not calisiyor():
		return oyun.hata("Zaten işsizsin.")
	oyun.kayit("%s işinden ayrıldın." % MESLEKLER[oyun.mes["is"]["j"]]["ad"], "info")
	oyun.mes["is"] = {}
	return oyun.tamam()

func isletme_al(j: String) -> Dictionary:
	var M: Dictionary = oyun.mes
	if not MESLEKLER.has(j):
		return oyun.hata("Böyle bir meslek yok.")
	var m: Dictionary = MESLEKLER[j]
	if M["isletme"].has(j):
		return oyun.hata("Bu işletme zaten senin.")
	if M["beceri"][j] < ISLETME_XP:
		return oyun.hata("%s almak için bu işte en az \"Usta\" olmalısın (tecrübe %d/%d)." % [m["isletme"], int(M["beceri"][j]), int(ISLETME_XP)])
	if not oyun.harcama(float(m["fiyat"]), "temiz", "Meslek"):
		return oyun.hata("Temiz para yetmiyor (%s)." % oyun.para(m["fiyat"]))
	M["isletme"][j] = {"t": oyun.t}
	oyun.kayit("%s satın aldın (%s). Gelir her ay doğrudan kasana girer; tecrüben (%%%d) ve mevsim belirler." % [m["isletme"], oyun.para(m["fiyat"]), int(M["beceri"][j])], "good")
	return oyun.tamam()

# --- zaman ---
func gun() -> void:
	var M: Dictionary = oyun.mes
	if M["is"].is_empty():
		return
	var j: String = M["is"]["j"]
	var bid: String = M["is"]["b"]
	var m: Dictionary = MESLEKLER[j]
	var b: Dictionary = oyun.bolge[bid]
	var k := kabul(j, bid)
	if k["puan"] < 35:
		oyun.kayit("%s işinden kovuldun: %s (puan %d)." % [m["ad"], "mahalle senden korkuyor" if b["tan"] > 30.0 and b["kor"] > 35.0 else "mahalle sana sırt çevirdi", k["puan"]], "bad")
		M["is"] = {}
		return
	var yok: int = oyun.tarih()["gun"] - int(M["is"].get("son", 0))
	if yok == 4:
		oyun.kayit("%s patronu: \"4 gündür ortada yoksun. Yarın gelmezsen işin biter.\"" % m["ad"], "warn")
	elif yok >= 5:
		oyun.kayit("%s işinden devamsızlıktan kovuldun." % m["ad"], "bad")
		M["is"] = {}

func ay() -> void:
	var M: Dictionary = oyun.mes
	var top := 0
	var adlar: Array = []
	for j in M["isletme"]:
		var g := int(round(isletme_gelir(j) * donem_carpan(j)))
		oyun.yasal(g, "Meslek geliri · " + str(MESLEKLER[j].get("ad", j)))
		top += g
		adlar.append(MESLEKLER[j]["isletme"])
		if j == "berber":
			for id in oyun.bolge:
				var b: Dictionary = oyun.bolge[id]
				b["sev"] = clampf(b["sev"] + 3.0 * tecrube("berber") * (1.0 if oyun.hakim_of(id) == "oyuncu" else 0.4), 0.0, 100.0)
	if top > 0:
		oyun.kayit("İŞLETMELER: %s · temiz gelir %s." % [", ".join(adlar), oyun.para(top)], "good")
	# çalışmayan ve işletmesi olmayan beceri çok yavaş körelir
	var cj: String = M["is"].get("j", "")
	for j in M["beceri"]:
		if j != cj and not M["isletme"].has(j):
			M["beceri"][j] = maxf(0.0, M["beceri"][j] - 0.3)
