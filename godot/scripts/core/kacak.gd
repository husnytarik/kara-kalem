extends RefCounted
# Kaçak işler: işletmelerin arka odasında speakeasy, kumar, imalathane, kaçak depo, numara oyunu.
# Genel durum oyun.kc ("kc" anahtarıyla kaydedilir):
#   stok {banyo, yerli, kanada}, fiyat {…}, siparis [{mal, adet, varis}], kar, baskin, zehir
# İşletmeye ait durum oyun.isy[i]["gizli"]: {tur, hazir(t), sifre 0-2, fiyat 0-2, kapali(t), iz, son, toptan, hacim, pay}

const GIZLI := {
	"speakeasy": {"ad": "Speakeasy", "uzun": "Arka oda barı", "turler": ["eglence", "luks", "esnaf"], "kurulum": 600, "gun": 5,
		"ac": "Kitaplığın ardında gizli kapı, parola, caz. Stoktaki içkiyi tezgâh altından satar."},
	"kumar": {"ad": "Kumarhane", "uzun": "Arka oda kumarhanesi", "turler": ["eglence", "luks"], "kurulum": 800, "gun": 6,
		"ac": "Zar, poker, rulet. Kasa genelde kazanır; bazen büyük bir kazanan çıkar."},
	"imalat": {"ad": "İmalathane", "uzun": "İçki imalathanesi", "turler": ["atolye"], "kurulum": 700, "gun": 7,
		"ac": "Kazanlar, borular, mısır şekeri. Günde belli hacimde yerli viski üretir; kokusu iz bırakır."},
	"kacak_depo": {"ad": "Kaçak depo", "uzun": "Kaçak mal deposu", "turler": ["depo"], "kurulum": 500, "gun": 4,
		"ac": "Sandık sandık içki saklanır (+500 kapasite). İstersen fazlasını dışarıdaki barlara toptan satar."},
	"numara": {"ad": "Numara oyunu", "uzun": "Numara oyunu (policy)", "turler": ["konut", "esnaf"], "kurulum": 250, "gun": 3,
		"ac": "Mahalleli üç haneli sayıya bir kuruş yatırır. Az ama düzenli kirli para; arada biri tutturur."},
}
const ICKI := {
	"banyo": {"ad": "Banyo cini", "taban": 2.2, "satis": 7.0},
	"yerli": {"ad": "Yerli viski", "taban": 4.5, "satis": 12.0},
	"kanada": {"ad": "Kanada viskisi", "taban": 10.0, "satis": 22.0},
}
const TERCIH := {"luks": ["kanada", "yerli"], "eglence": ["yerli", "kanada", "banyo"], "esnaf": ["banyo", "yerli"]}
const MUSTERI := {"luks": 34.0, "eglence": 30.0, "esnaf": 14.0}
const KUMAR_TABAN := {"luks": 70.0, "eglence": 40.0}
const SIFRE_AD := ["Gevşek", "Normal", "Sıkı"]
const SIFRE_MUSTERI := [1.3, 1.0, 0.7]
const SIFRE_IZ := [1.6, 1.0, 0.5]
const FIYAT_AD := ["Ucuz", "Normal", "Pahalı"]
const FIYAT_K := [0.8, 1.0, 1.3]
const FIYAT_TALEP := [1.25, 1.0, 0.75]
const HAVUZ := 60
const DEPO_EK := 500
const PAY := 0.15
const IMALAT_MAX := 40
const IMALAT_MALIYET := 2.0
const KAPALI_GUN := 7

var o: Node
var rng := RandomNumberGenerator.new()

func _init(oyun: Node) -> void:
	o = oyun
	rng.randomize()

static func yeni() -> Dictionary:
	return {"stok": {"banyo": 0, "yerli": 0, "kanada": 0}, "fiyat": {"banyo": 2.2, "yerli": 4.5, "kanada": 10.0},
		"siparis": [], "kar": 0.0, "baskin": 0, "zehir": 0, "dun": 0.0}

# ---------- takvim ----------
func _ymd() -> Array:
	var d: Dictionary = o.tarih()
	return [1919 + int(d["yil"]), int(d["ay_yil"]), o.takvim_gun()]

func yasak() -> bool:
	var z := _ymd()
	var a: int = z[0] * 10000 + z[1] * 100 + z[2]
	return a >= 19200117 and a < 19331205

func yasak_once() -> bool:
	var z := _ymd()
	return z[0] * 10000 + z[1] * 100 + z[2] < 19200117

# ---------- havuz ----------
func kapasite() -> int:
	var k := HAVUZ
	for i in o.isy:
		var g: Dictionary = o.isy[i].get("gizli", {})
		if g.get("tur", "") == "kacak_depo" and hazir(g):
			k += DEPO_EK
	return k

func toplam() -> int:
	var s := 0
	for m in o.kc["stok"]:
		s += int(o.kc["stok"][m])
	for sp in o.kc["siparis"]:
		s += int(sp["adet"])
	return s

func fiyat(m: String) -> float:
	return float(o.kc["fiyat"].get(m, ICKI[m]["taban"]))

func hazir(g: Dictionary) -> bool:
	return not g.is_empty() and o.t >= int(g.get("hazir", 0))

func acik(g: Dictionary) -> bool:
	return hazir(g) and o.t >= int(g.get("kapali", 0))

# Kaçakçıdan sipariş: ertesi gün gelir; yolda el konabilir.
func siparis(m: String, adet: int) -> Dictionary:
	if yasak_once():
		return o.hata("İçki hâlâ serbest; kaçakçılar 17 Ocak'tan sonra iş başı yapacak.")
	var bos := kapasite() - toplam()
	adet = mini(adet, bos)
	if adet <= 0:
		return o.hata("Saklayacak yer yok (%d/%d). Kaçak depo kur ya da sat." % [toplam(), kapasite()])
	var f := int(ceil(fiyat(m) * adet))
	if not o.harcama(f, "kirli", "Kaçak içki"):
		return o.hata("%d şişe %s için %s kirli para lazım." % [adet, ICKI[m]["ad"].to_lower(), o.para(f)])
	o.kc["siparis"].append({"mal": m, "adet": adet, "varis": o.t + o.DAY, "bedel": f})
	o.degisti.emit()
	return o.tamam("%d şişe %s ısmarlandı (%s). Kamyon yarın gece iskeleden gelir." % [adet, ICKI[m]["ad"].to_lower(), o.para(f)])

# ---------- kurulum ----------
func secenekler(i: int) -> Array:
	var r: Dictionary = o.isy[i]
	var l: Array = []
	for k in GIZLI:
		if r["tur"] in GIZLI[k]["turler"]:
			l.append(k)
	return l

func kurulum_bedeli(i: int, tur: String) -> int:
	var sv: float = o.bolge[o.harita.yerler[i]["bolge"]]["servet"]
	return int(round(GIZLI[tur]["kurulum"] * (0.75 + 0.1 * sv)))

func kur(i: int, tur: String) -> Dictionary:
	var r: Dictionary = o.isy[i]
	if not r["sahip"] or r.get("bos", false):
		return o.hata("Yalnızca kendi işletmende arka oda açabilirsin.")
	if r.has("gizli"):
		return o.hata("Burada zaten bir arka oda işi var.")
	if r.has("kiraci"):
		return o.hata("Kiracının dükkânında arka oda açılmaz.")
	if not (r["tur"] in GIZLI[tur]["turler"]):
		return o.hata("Bu iş buraya uymaz.")
	if tur in ["speakeasy", "imalat"] and yasak_once():
		return o.hata("İçki hâlâ serbest: yasak 17 Ocak 1920'de başlıyor.")
	var f := kurulum_bedeli(i, tur)
	if not o.harcama(f, "kirli", "Kaçak iş kurulumu"):
		return o.hata("Kurulum için %s kirli para lazım." % o.para(f))
	r["gizli"] = {"tur": tur, "hazir": o.t + int(GIZLI[tur]["gun"]) * o.DAY, "sifre": 1, "fiyat": 1, "kapali": 0,
		"iz": 0.0, "son": "Kuruluyor…", "toptan": false, "hacim": 15, "pay": true, "toplam": 0.0}
	o.kayit("%s: arka odada %s kuruluyor (%d gün, %s kirli)." % [o.harita.yerler[i]["ad"], GIZLI[tur]["uzun"].to_lower(), GIZLI[tur]["gun"], o.para(f)], "info")
	o.degisti.emit()
	return o.tamam("%s kuruluyor; %d gün sonra açılır." % [GIZLI[tur]["uzun"], GIZLI[tur]["gun"]])

func kapat(i: int, sessiz: bool = false) -> Dictionary:
	var r: Dictionary = o.isy.get(i, {})
	if not r.has("gizli"):
		return o.hata("Arka oda boş.")
	var t: String = r["gizli"]["tur"]
	r.erase("gizli")
	if t == "kacak_depo":
		_tasma()
	if not sessiz:
		o.kayit("%s: arka odadaki %s söküldü." % [o.harita.yerler[i]["ad"], GIZLI[t]["uzun"].to_lower()], "info")
		o.degisti.emit()
	return o.tamam("Arka oda boşaltıldı; iz zamanla soğur.")

func _tasma() -> void:
	var fazla := toplam() - kapasite()
	if fazla <= 0:
		return
	for m in ["banyo", "yerli", "kanada"]:
		var x: int = mini(fazla, int(o.kc["stok"][m]))
		o.kc["stok"][m] = int(o.kc["stok"][m]) - x
		fazla -= x
	o.kayit("Kaçak deponun gidişiyle sığmayan şişeler sokakta yok pahasına elden çıkarıldı.", "warn")

func ayar(i: int, anahtar: String, deger) -> Dictionary:
	var g: Dictionary = o.isy[i].get("gizli", {})
	if g.is_empty():
		return o.hata("Arka oda yok.")
	match anahtar:
		"sifre", "fiyat":
			g[anahtar] = clampi(int(deger), 0, 2)
		"hacim":
			g["hacim"] = clampi(int(deger), 0, IMALAT_MAX)
		"toptan", "pay":
			g[anahtar] = bool(deger)
	o.degisti.emit()
	return o.tamam()

# ---------- personel katkısı ----------
func _guvenlik(i: int) -> float:
	return float(o.isl.rol_puan(i, "guvenlik"))

func _agzi_sikilik(i: int) -> float:
	var x := 0.0
	for p in o.isy[i].get("personel", []):
		var oz: Array = p.get("oz", [])
		if "sessiz" in oz:
			x -= 0.08
		if "geveze" in oz:
			x += 0.15
	return x

func risk(i: int) -> float:
	var g: Dictionary = o.isy[i].get("gizli", {})
	if g.is_empty():
		return 0.0
	var d: float = o.polis.dikkat() * (0.5 if o.pol["aylik"] else 1.0)
	return 1.0 - exp(-0.00001 * float(g["iz"]) * d)

# ---------- günlük ----------
func gun() -> void:
	var k: Dictionary = o.kc
	# fiyatlar: arz şokları, mevsim, yasak dışında çöküş
	for m in ICKI:
		var taban: float = ICKI[m]["taban"] * (1.0 if yasak() else 0.5)
		var f := fiyat(m)
		f += (taban - f) * 0.12 + taban * rng.randf_range(-0.06, 0.06)
		if rng.randf() < 0.02:
			f *= 1.35
			o.kayit("İskelede kıtlık: %s fiyatı fırladı." % ICKI[m]["ad"].to_lower(), "info")
		k["fiyat"][m] = clampf(f, taban * 0.6, taban * 2.2)
	_siparis_gun()
	var toplam_gelir := 0.0
	for i in o.isy.keys():
		var r: Dictionary = o.isy[i]
		if not r.has("gizli"):
			continue
		var g: Dictionary = r["gizli"]
		if not r["sahip"]:
			r.erase("gizli")
			continue
		if not hazir(g):
			continue
		if not g.get("acildi", false):
			g["acildi"] = true
			o.kayit("%s: %s açıldı. Parola kapıda." % [o.harita.yerler[i]["ad"], GIZLI[g["tur"]]["uzun"]], "good")
		g["iz"] = float(g["iz"]) * 0.88
		if o.t < int(g["kapali"]):
			g["son"] = "Mühürlü (%d gün)" % ceili(float(int(g["kapali"]) - o.t) / o.DAY)
			continue
		var x := _isle(i, r, g)
		if x > 0.0:
			x = _pay_dus(i, g, x)
			toplam_gelir += x
			g["toplam"] = float(g.get("toplam", 0.0)) + x
		if rng.randf() < risk(i):
			_baskin(i, r, g)
	if toplam_gelir > 0.0:
		o.kal("Kaçak iş geliri")
		o.kirli += toplam_gelir
		k["kar"] = float(k["kar"]) + toplam_gelir
	k["dun"] = toplam_gelir

func _siparis_gun() -> void:
	var k: Dictionary = o.kc
	var kalan: Array = []
	for sp in k["siparis"]:
		if o.t < int(sp["varis"]):
			kalan.append(sp)
			continue
		var p := 0.05 + (0.06 if o.arama >= 50.0 else 0.0) - (0.03 if o.hakim_of("docks") == "oyuncu" else 0.0)
		if rng.randf() < p:
			k["baskin"] = int(k["baskin"]) + 1
			o.polis.kanit(4.0, "Federal ajanlar iskelede bir kamyon içki yakaladı; şoför ağzını sıkı tuttu.")
			o.kayit("Kaçak sevkiyat yolda yakalandı: %d şişe %s gitti." % [sp["adet"], ICKI[sp["mal"]]["ad"].to_lower()], "bad")
			continue
		k["stok"][sp["mal"]] = int(k["stok"][sp["mal"]]) + int(sp["adet"])
		var hk: String = o.hakim_of("docks")
		if hk != "" and hk != "oyuncu" and o.FAK.has(hk):
			o.ofke[hk] = maxf(0.0, o.ofke[hk] - 0.5)   # iskeleden geçiş parası bedelin içinde
		o.kayit("Kaçak sevkiyat geldi: %d şişe %s." % [sp["adet"], ICKI[sp["mal"]]["ad"].to_lower()], "info")
	k["siparis"] = kalan

func _isle(i: int, r: Dictionary, g: Dictionary) -> float:
	var bid: String = o.harita.yerler[i]["bolge"]
	var sv: float = o.bolge[bid]["servet"]
	var sk: float = 0.7 + 0.15 * sv
	var guv := _guvenlik(i)
	var iz_k: float = SIFRE_IZ[int(g["sifre"])] * (1.0 - clampf(guv / 250.0, 0.0, 0.35)) * maxf(0.3, 1.0 + _agzi_sikilik(i)) * maxf(0.3, 1.0 + o.aile_k.etki("alkol_gizli") * -1.0)
	var gelir := 0.0
	match g["tur"]:
		"speakeasy":
			var talep: float = MUSTERI.get(r["tur"], 14.0) * (0.5 + 0.25 * sv) * SIFRE_MUSTERI[int(g["sifre"])] * FIYAT_TALEP[int(g["fiyat"])]
			talep *= (0.6 + float(r.get("itibar", 50.0)) / 125.0) * (1.0 if yasak() else 0.3) * (1.0 + float(o.isl.rol_puan(i, "itibar")) / 300.0)
			var sise: int = int(round(talep / 4.0 * rng.randf_range(0.8, 1.2)))
			var satilan := 0
			var zehir := 0
			for m in TERCIH.get(r["tur"], TERCIH["esnaf"]):
				if sise <= 0:
					break
				var x: int = mini(sise, int(o.kc["stok"][m]))
				o.kc["stok"][m] = int(o.kc["stok"][m]) - x
				sise -= x
				satilan += x
				gelir += x * float(ICKI[m]["satis"]) * FIYAT_K[int(g["fiyat"])] * sk
				if m == "banyo":
					zehir += x
			g["iz"] = float(g["iz"]) + (3.0 + satilan * 0.45) * iz_k
			if satilan == 0:
				g["son"] = "Tezgâh kuru: stokta uygun içki yok. Müşteriler kapıdan döndü."
				r["itibar"] = maxf(0.0, float(r.get("itibar", 50.0)) - 0.5)
			else:
				g["son"] = "Dün gece %d şişe gitti, kasaya %s." % [satilan, o.para(gelir)]
				if sise > 0:
					g["son"] += " Stok yetmedi, %d şişelik talep boşa gitti." % sise
			if zehir > 0 and rng.randf() < 0.004 * zehir:
				_zehir(i, r)
		"kumar":
			var taban: float = KUMAR_TABAN.get(r["tur"], 40.0) * (0.5 + 0.25 * sv) * SIFRE_MUSTERI[int(g["sifre"])]
			gelir = taban * rng.randf_range(0.6, 1.5)
			if rng.randf() < 0.06:
				var kayip := taban * rng.randf_range(2.0, 5.0)
				gelir -= kayip
				g["son"] = "Biri masada şansını yakaladı: kasa %s kaybetti." % o.para(kayip)
			else:
				g["son"] = "Masalar doluydu; kasa %s kazandı." % o.para(gelir)
			if gelir < 0.0:
				o.harcama(-gelir, "kirli", "Kaçak iş zararı")
				gelir = 0.0
			g["iz"] = float(g["iz"]) + 5.0 * iz_k
		"imalat":
			var h: int = int(g["hacim"])
			var yer: int = kapasite() - toplam()
			h = mini(h, yer)
			if h <= 0:
				g["son"] = "Kazanlar soğuk: hacim sıfır ya da saklayacak yer yok."
			else:
				var usta: float = float(o.isl.rol_puan(i, "kalite"))
				var maliyet := h * IMALAT_MALIYET * maxf(0.3, 1.0 + o.aile_k.etki("alkol_maliyet"))
				if o.harcama(maliyet, "kirli", "Kaçak içki"):
					var cikti: int = int(round(h * (0.75 + usta / 400.0)))
					o.kc["stok"]["yerli"] = int(o.kc["stok"]["yerli"]) + cikti
					g["son"] = "%d şişe yerli viski damıtıldı (mısır ve şeker %s)." % [cikti, o.para(maliyet)]
					g["iz"] = float(g["iz"]) + (2.0 + h * 0.35) * iz_k
					if usta < 30.0 and rng.randf() < 0.01:
						r["bakim"] = maxf(0.0, float(r.get("bakim", 85.0)) - 25.0)
						o.kayit("%s: kazan patladı! Atölye yandı yakıldı, bina harap." % o.harita.yerler[i]["ad"], "bad")
				else:
					g["son"] = "Hammadde alacak kirli para yok."
		"kacak_depo":
			g["iz"] = float(g["iz"]) + 1.0 * iz_k
			g["son"] = "Sandıklar yerinde; havuz kapasitesi %d." % kapasite()
			if g.get("toptan", false) and yasak():
				var sat := 0
				for m in ["kanada", "yerli", "banyo"]:
					var x: int = mini(30 - sat, maxi(0, int(o.kc["stok"][m]) - 20))
					if x <= 0:
						continue
					o.kc["stok"][m] = int(o.kc["stok"][m]) - x
					sat += x
					gelir += x * fiyat(m) * 1.45
				if sat > 0:
					g["son"] = "Dışarıdaki barlara %d şişe toptan gitti (%s)." % [sat, o.para(gelir)]
					g["iz"] = float(g["iz"]) + sat * 0.3 * iz_k
		"numara":
			gelir = 22.0 * (0.4 + 0.3 * (6.0 - sv)) * rng.randf_range(0.7, 1.3)
			if rng.randf() < 0.035:
				var ode := gelir * rng.randf_range(4.0, 9.0)
				o.harcama(ode, "kirli", "Kaçak iş zararı")
				g["son"] = "Bir kunduracı 3 haneyi tutturdu: %s ödendi." % o.para(ode)
				gelir = 0.0
			else:
				g["son"] = "Koşucular kuponları topladı; %s kâr." % o.para(gelir)
			g["iz"] = float(g["iz"]) + 2.0 * iz_k
	o.pol["iz_ek"] = float(o.pol.get("iz_ek", 0.0)) + float(g["iz"]) * 0.01
	return maxf(gelir, 0.0)

# Bölgeyi tutan aileye pay: ödersen sessiz, ödemezsen öfke birikir ve polise ihbar gelir.
func _pay_dus(i: int, g: Dictionary, x: float) -> float:
	var hk: String = o.hakim_of(o.harita.yerler[i]["bolge"])
	if hk == "" or hk == "oyuncu" or not o.FAK.has(hk):
		return x
	if g.get("pay", true):
		return x * (1.0 - PAY)
	o.ofke[hk] = minf(100.0, o.ofke[hk] + 0.6)
	if o.ofke[hk] > 40.0 and rng.randf() < 0.03:
		g["iz"] = float(g["iz"]) + 40.0
		o.kayit("%s: %s pay alamayınca polise isim verdi; arka oda göz önünde!" % [o.harita.yerler[i]["ad"], o.hakim_ad(hk)], "bad")
	return x

func _zehir(i: int, r: Dictionary) -> void:
	var ol := 1 + rng.randi() % 3
	o.kc["zehir"] = int(o.kc["zehir"]) + ol
	r["itibar"] = maxf(0.0, float(r.get("itibar", 50.0)) - 25.0)
	r["gizli"]["iz"] = float(r["gizli"]["iz"]) + 60.0
	o.polis.kanit(10.0, "Metil alkol: %d kişi banyo cininden kör oldu ya da öldü. Gazeteler 'zehirli içki' diye yazıyor." % ol)
	o.kayit("%s: ucuz banyo cini zehirledi — %d kişi hastanelik ya da ölü!" % [o.harita.yerler[i]["ad"], ol], "bad")

func _baskin(i: int, r: Dictionary, g: Dictionary) -> void:
	var ad: String = o.harita.yerler[i]["ad"]
	o.kc["baskin"] = int(o.kc["baskin"]) + 1
	var guv := _guvenlik(i)
	if guv >= 55.0 and rng.randf() < guv / 160.0:
		g["iz"] = float(g["iz"]) * 0.5
		o.kayit("%s: kapıdaki adam devriyeyi erken gördü; zil çaldı, şişeler lavaboya. Polis eli boş döndü." % ad, "good")
		return
	var el := 0
	for m in o.kc["stok"]:
		var x: int = int(round(int(o.kc["stok"][m]) * (0.4 if g["tur"] != "kacak_depo" else 0.8)))
		o.kc["stok"][m] = int(o.kc["stok"][m]) - x
		el += x
	var ceza := minf(300.0, maxf(0.0, o.temiz))
	o.kal("Polis cezası")
	o.temiz -= ceza
	g["kapali"] = o.t + KAPALI_GUN * o.DAY
	g["iz"] = 0.0
	r["itibar"] = maxf(0.0, float(r.get("itibar", 50.0)) - 15.0)
	o.polis.kanit(12.0, "%s arka odası basıldı: %d şişe, masa ve kasa." % [ad, el])
	o.kayit("BASKIN: %s! %d şişeye el kondu, %s ceza, kapı %d gün mühürlü." % [ad, el, o.para(ceza), KAPALI_GUN], "bad")
	if rng.randf() < 0.35:
		var ps: Array = r.get("personel", [])
		if not ps.is_empty():
			var p: Dictionary = ps[rng.randi() % ps.size()]
			p["talep"] = {"tur": "sorgu", "bitis": o.t + 3 * o.DAY}
			o.kayit("%s: %s karakola götürüldü, sorguda." % [ad, p["ad"]], "warn")
