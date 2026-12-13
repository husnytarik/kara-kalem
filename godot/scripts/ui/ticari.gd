extends RefCounted
const Tema := preload("res://scripts/ui/tema.gd")
# Ticari yapı arayüzü: bina içi Personel / Emlak / Arka oda sayfaları ve Ticaret defterinin
# Emlak piyasası / Portföy / Kaçak sekmeleri. arayuz.gd'nin yardımcılarını (ui._lbl, ui._btn…) kullanır.

const R := {"good": Tema.IYI, "bad": Tema.KOTU, "warn": Tema.UYARI, "info": Tema.BILGI, "altin": Tema.VURGU, "soluk": Tema.SOLUK}
const ETKI_RENK := {"kalite": Color("b0936a"), "itibar": Color("a89870"), "guvenlik": Color("8a7a9a"), "hesap": Color("7a9a7a")}

static var _onay := ""   # iki tıklamalı onay (sat, kov…)

# Küçük çizgi grafik: endeks geçmişi.
class Cizgi extends Control:
	var veri: Array = []
	var renk: Color = Color("d9b862")
	func _draw() -> void:
		var s: Vector2 = size
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.12))
		if veri.size() < 2:
			return
		var en: float = 1e9
		var ek: float = -1e9
		for v in veri:
			en = minf(en, float(v))
			ek = maxf(ek, float(v))
		var ar: float = maxf(ek - en, 0.04)
		var pts := PackedVector2Array()
		for k in veri.size():
			var x: float = s.x * float(k) / float(veri.size() - 1)
			var y: float = s.y - 2.0 - (float(veri[k]) - en) / ar * (s.y - 4.0)
			pts.append(Vector2(x, y))
		draw_polyline(pts, renk, 1.6, true)
		# 1.0 çizgisi
		if en < 1.0 and ek > 1.0:
			var y1: float = s.y - 2.0 - (1.0 - en) / ar * (s.y - 4.0)
			draw_dashed_line(Vector2(0, y1), Vector2(s.x, y1), Color(1, 1, 1, 0.18), 1.0, 4.0)

static func _cizgi(ebeveyn: Node, veri: Array, renk: Color, boy: Vector2 = Vector2(90, 22)) -> void:
	var c := Cizgi.new()
	c.veri = veri
	c.renk = renk
	c.custom_minimum_size = boy
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ebeveyn.add_child(c)

static func _ok(ui: Node, r: Dictionary) -> void:
	_onay = ""
	ui._sonuc_goster(r, "Tamam.")

static func _yuzde(x: float) -> String:
	return ("+" if x >= 0.0 else "−") + "%d%%" % int(round(absf(x) * 100.0))

static func _trend_renk(x: float) -> Color:
	return R["good"] if x > 0.01 else (R["bad"] if x < -0.01 else R["soluk"])

static func _satir_h(ui: Node, ebeveyn: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	ebeveyn.add_child(h)
	return h

static func _kucuk_btn(ui: Node, ebeveyn: Node, metin: String, fn: Callable, pasif: bool = false, secili: bool = false) -> Button:
	var b: Button = ui._btn(ebeveyn, ("► " if secili else "") + metin, fn, pasif)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 28)
	b.add_theme_font_size_override("font_size", Tema.boyut(13))
	return b

static func _yer_ad(o: Node, i: int) -> String:
	return String(o.harita.yerler[i]["ad"])

static func _bolge_ad(o: Node, b: String) -> String:
	return String(o.harita.bolgeler[b]["ad"])

# =====================================================================
# BİNA İÇİ: PERSONEL
# =====================================================================
static func personel(ui: Node, o: Node, i: int) -> void:
	var ic: Node = ui._ic
	var isl: RefCounted = o.isl
	var r: Dictionary = o.isy[i]
	if r.has("kiraci"):
		ui._lbl(ic, "Yer kirada: personeli kiracı tutar. İşi kendin çevirmek için önce kiracıyı çıkar (Emlak sayfası).", 14, R["soluk"])
		return
	var ps: Array = r["personel"]
	for p in ps:
		isl._p_tamamla(p)
	ui._satir(ic, "Kadro", "%d / %d" % [ps.size(), isl.personel_max(i)])
	ui._satir(ic, "Haftalık bordro", o.para(isl.bordro(i)))
	var md: Dictionary = isl.mudur(r)
	ui._satir(ic, "Müdür", md["ad"] if not md.is_empty() else "yok", R["good"] if not md.is_empty() else R["warn"])
	var kullanilan: Dictionary = {}
	for rl in isl.roller(i):
		kullanilan[rl[1]] = true
	for e in isl.ETKI_AD:
		if kullanilan.has(e):
			ui._bar(ic, String(isl.ETKI_AD[e]).capitalize(), isl.rol_puan(i, e), ETKI_RENK[e])
	ui._lbl(ic, "Roller: " + ", ".join(isl.roller(i).map(func(x): return "%s (%s)" % [x[0], isl.ETKI_AD[x[1]]])), 12, R["soluk"])
	# bekleyen kişisel meseleler en üstte
	for p in ps:
		if not p.get("talep", {}).is_empty():
			_talep_kutusu(ui, o, i, p)
	ui._bolum(ic, "Çalışanlar")
	if ps.is_empty():
		ui._lbl(ic, "Kimse çalışmıyor: kalite düşük, raflar boşalır, kasa açık kalır.", 14, R["warn"])
	for p in ps:
		_calisan(ui, o, i, p)
	ui._bolum(ic, "İş arayanlar · bu hafta")
	var dolu: bool = ps.size() >= isl.personel_max(i)
	if dolu:
		ui._lbl(ic, "Kadro dolu. Tadilat her seviyede bir kadro açar.", 13, R["soluk"])
	var ad: Array = isl.adaylar(i)
	if ad.is_empty():
		ui._lbl(ic, "Bu hafta kapıyı çalan olmadı. Pazartesi yeniden bak.", 13, R["soluk"])
	for k in ad.size():
		_aday_karti(ui, o, i, k, ad[k], dolu)
	ui._ayrac(ic)
	ui._lbl(ic, "Eski usul (doğrudan): çırak ya da tanıdık usta.", 12, R["soluk"])
	var h := _satir_h(ui, ic)
	_kucuk_btn(ui, h, "Çırak tut · $80", func(): _ok(ui, isl.tut(i, false)), dolu)
	_kucuk_btn(ui, h, "Usta tut · $250", func(): _ok(ui, isl.tut(i, true)), dolu)

static func _oz_yazi(isl: RefCounted, p: Dictionary) -> String:
	var l: Array = []
	for k in isl.oz_bilinen(p):
		l.append(String(isl.OZ[k]["ad"]))
	var g: int = p.get("gizli_oz", []).size()
	if g > 0:
		l.append("? " if g == 1 else "?? ")
	return ", ".join(l) if not l.is_empty() else "—"

static func _calisan(ui: Node, o: Node, i: int, p: Dictionary) -> void:
	var isl: RefCounted = o.isl
	var v: VBoxContainer = ui._kutu(ui._ic)
	var pid: int = int(p["pid"])
	var ust := _satir_h(ui, v)
	ui._portre(ust, String(p["ad"]), Vector2(44, 50))
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 0)
	ust.add_child(sv)
	var baslik := "%s%s · %s" % [p["ad"], "  ★ müdür" if p.get("mudur", false) else "", p["rol"]]
	ui._lbl(sv, baslik, 16, R["altin"] if p.get("mudur", false) else Color.WHITE)
	ui._lbl(sv, "%d yaşında · %s · %d gündür burada" % [int(p["yas"]), p["aile"], isl.kidem(p)], 12, R["soluk"])
	var izinde: bool = o.t < int(p.get("izin", 0))
	var durum: Array = []
	if izinde:
		durum.append("izinde")
	if float(p.get("borc", 0.0)) > 0.5:
		durum.append("borcu %s" % o.para(p["borc"]))
	if int(p.get("odenmedi", 0)) > 0:
		durum.append("maaşı ödenmedi!")
	if int(p.get("uyari", 0)) > 0:
		durum.append("%d uyarı" % int(p["uyari"]))
	var sp: int = int(p.get("supheli", 0))
	if sp >= 25:
		durum.append("şüphe %d" % sp)
	if p.get("fak_bilinen", false):
		durum.append("%s'in adamı!" % o.FAK[p["ajan"]]["ad"])
	if not durum.is_empty():
		ui._lbl(sv, " · ".join(durum), 12, R["bad"] if sp >= 70 or p.get("fak_bilinen", false) else R["warn"])
	ui._lbl(v, "Huy: " + _oz_yazi(isl, p), 13, R["info"])
	ui._bar(v, "Beceri", isl.efektif(p), Color("b0936a"), "%d/%d" % [int(isl.efektif(p)), int(p["beceri"])])
	var mr: float = float(p["moral"])
	ui._bar(v, "Moral", mr, R["good"] if mr >= 55.0 else (R["warn"] if mr >= 30.0 else R["bad"]))
	ui._bar(v, "Sadakat", float(p["sadakat"]), Color("a89870"))
	var mf: String = "haftalık %s" % o.para(p["maas"])
	if int(p["maas"]) < int(p["ister"]):
		mf += " (hak ettiğini düşündüğü %s)" % o.para(p["ister"])
	ui._lbl(v, mf, 13, R["soluk"] if int(p["maas"]) >= int(p["ister"]) else R["warn"])
	var h1 := _satir_h(ui, v)
	_kucuk_btn(ui, h1, "Zam +%20", func(): _ok(ui, isl.zam(i, pid)))
	_kucuk_btn(ui, h1, "Prim %s" % o.para(int(p["maas"]) * 2), func(): _ok(ui, isl.prim(i, pid)))
	_kucuk_btn(ui, h1, "Maaş kes", func(): _ok(ui, isl.indir(i, pid)))
	_kucuk_btn(ui, h1, "Uyar", func(): _ok(ui, isl.uyar(i, pid)))
	var h2 := _satir_h(ui, v)
	_kucuk_btn(ui, h2, "Müdürlükten al" if p.get("mudur", false) else "Müdür yap", func(): _ok(ui, isl.mudur_yap(i, pid)), not p.get("mudur", false) and int(p["sadakat"]) < 45)
	_kucuk_btn(ui, h2, "Soruştur $60", func(): _ok(ui, isl.sorustur(i, pid)))
	var kk := "kov%d" % pid
	_kucuk_btn(ui, h2, "Emin misin? Kov" if _onay == kk else "Kov", func():
		if _onay == kk:
			_ok(ui, isl.kov(i, pid))
		else:
			_onay = kk
			ui._yenile(true))
	if sp >= 50 or p.get("fak_bilinen", false):
		_kucuk_btn(ui, h2, "İnfaz", func(): _ok(ui, isl.infaz(i, pid)))

static func _talep_kutusu(ui: Node, o: Node, i: int, p: Dictionary) -> void:
	var isl: RefCounted = o.isl
	var v: VBoxContainer = ui._kutu(ui._ic, "Kişisel mesele · " + String(p["ad"]))
	ui._lbl(v, isl.talep_metin(p), 14, R["warn"])
	var kalan: int = int(ceil(float(int(p["talep"].get("bitis", o.t)) - o.t) / float(o.DAY)))
	ui._lbl(v, "Cevap bekliyor · %d gün içinde karar vermezsen kendi başının çaresine bakar." % maxi(0, kalan), 12, R["soluk"])
	for s in isl.talep_secenekleri(p):
		var sid: String = s[0]
		var pid: int = int(p["pid"])
		ui._btn(v, s[1], func(): _ok(ui, isl.talep_cevap(i, pid, sid)), s[2])

static func _aday_karti(ui: Node, o: Node, i: int, k: int, p: Dictionary, dolu: bool) -> void:
	var isl: RefCounted = o.isl
	var v: VBoxContainer = ui._kutu(ui._ic)
	var ust := _satir_h(ui, v)
	ui._portre(ust, String(p["ad"]), Vector2(40, 46))
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 0)
	ust.add_child(sv)
	ui._lbl(sv, "%s · %s adayı" % [p["ad"], p["rol"]], 15)
	ui._lbl(sv, "%d yaşında · %s · beceri ~%d" % [int(p["yas"]), p["aile"], int(round(float(p["beceri"]) / 10.0) * 10)], 12, R["soluk"])
	ui._lbl(v, "Görünen huy: " + _oz_yazi(isl, p), 13, R["info"])
	ui._lbl(v, String(p.get("referans", "")), 12, R["soluk"])
	ui._btn(v, "İşe al  (haftalık %s · avans %s)" % [o.para(p["ister"]), o.para(int(p["ister"]) * 2)], func(): _ok(ui, isl.ise_al(i, k)), dolu)

# =====================================================================
# BİNA İÇİ: EMLAK (değer, sat, kirala, ipotek, bakım, tadilat)
# =====================================================================
static func emlak(ui: Node, o: Node, i: int) -> void:
	var ic: Node = ui._ic
	var E: RefCounted = o.eml_k
	var r: Dictionary = o.isy[i]
	var b: String = o.harita.yerler[i]["bolge"]
	var kira_mi: bool = r.get("kira_mi", false)
	var tadilatta: bool = o.t < int(r.get("tadilat_bitis", 0))
	ui._bolum(ic, "Piyasa değeri")
	if not kira_mi:
		ui._satir(ic, "Bina (tapu)", o.para(E.bina_degeri(i)))
	ui._satir(ic, "İşin değeri (peştamallık)", o.para(E.is_degeri(i)))
	ui._satir(ic, "Toplam", o.para(E.deger(i)), R["altin"])
	if r.has("alis"):
		var fark: float = E.deger(i) - float(r["alis"])
		ui._satir(ic, "Alış fiyatın", "%s  (%s%s)" % [o.para(r["alis"]), "+" if fark >= 0 else "−", o.para(absf(fark))], _trend_renk(fark))
	var h := _satir_h(ui, ic)
	ui._lbl(h, "%s endeksi %.2f · 5 haftada %s" % [_bolge_ad(o, b), E.endeks(b), _yuzde(E.trend(b))], 13, _trend_renk(E.trend(b)))
	_cizgi(h, o.eml["gecmis"].get(b, []), Color("d9b862"))
	if kira_mi:
		ui._lbl(ic, "Burası kiralık: tapu ev sahibinde. Ancak işi devredebilirsin (peştamallık).", 13, R["soluk"])
	# satış
	var sb: int = E.satis_bedeli(i)
	var sk := "sat%d" % i
	ui._btn(ic, ("Emin misin? " if _onay == sk else "") + ("İşi devret" if kira_mi else "Mülkü sat") + "  (eline %s)" % o.para(sb), func():
		if _onay == sk:
			_ok(ui, E.sat(i))
		else:
			_onay = sk
			ui._yenile(true), sb <= 0 or tadilatta)
	ui._lbl(ic, "Simsar %%%d alır; ipotek borcu satıştan düşülür. Sattığın mahallede fiyatlar biraz geriler." % int(E.KOMISYON * 100), 12, R["soluk"])
	# bakım ve tadilat
	ui._bolum(ic, "Bina")
	var bk: float = E.bakim(r)
	ui._bar(ic, "Bakım", bk, R["good"] if bk >= 60.0 else (R["warn"] if bk >= 40.0 else R["bad"]))
	if bk < 40.0:
		ui._lbl(ic, "Bina harap: gelir ve itibar düşüyor.", 13, R["bad"])
	var tb: int = E.tamir_bedeli(i)
	ui._btn(ic, "Tamir ettir  (%s)" % o.para(tb), func(): _ok(ui, E.tamir(i)), tb <= 0)
	var sv: int = E.seviye(r)
	ui._satir(ic, "Döşeme", "%s (gelir +%%%d)" % [E.SEVIYE_AD[sv], 15 * sv])
	if tadilatta:
		ui._lbl(ic, "Tadilat sürüyor: %d gün daha kapalı." % int(ceil(float(int(r["tadilat_bitis"]) - o.t) / o.DAY)), 14, R["warn"])
	elif sv < E.SEVIYE_AD.size() - 1:
		ui._btn(ic, "Tadilat → %s  (%s · %d gün kapalı)" % [E.SEVIYE_AD[sv + 1], o.para(E.tadilat_bedeli(i)), E.SEVIYE_GUN[sv]], func(): _ok(ui, E.tadilat(i)), r.has("kiraci"))
	# ipotek
	if not kira_mi:
		ui._bolum(ic, "Banka")
		if r.has("ipotek"):
			var ip: Dictionary = r["ipotek"]
			ui._satir(ic, "İpotek borcu", o.para(ip["kalan"]), R["warn"])
			ui._satir(ic, "Haftalık taksit", o.para(ip["taksit"]))
			if int(ip["kacan"]) > 0:
				ui._lbl(ic, "%d taksit kaçtı! %d daha kaçarsa banka el koyar." % [int(ip["kacan"]), E.IPOTEK_HACIZ - int(ip["kacan"])], 13, R["bad"])
			ui._btn(ic, "Borcu kapat  (%s)" % o.para(ceil(float(ip["kalan"]))), func(): _ok(ui, E.ipotek_kapat(i)))
		else:
			ui._btn(ic, "İpotek et  (%s kredi · %d hafta)" % [o.para(E.ipotek_tutar(i)), E.IPOTEK_TAKSIT], func(): _ok(ui, E.ipotek_al(i)))
			ui._lbl(ic, "Faiz %%%d. Üç taksit kaçarsa banka mülke el koyar." % int(E.IPOTEK_FAIZ * 100), 12, R["soluk"])
	# kiracı
	if kira_mi:
		return
	ui._bolum(ic, "Kiraya ver")
	if r.has("kiraci"):
		var k: Dictionary = r["kiraci"]
		ui._satir(ic, "Kiracı", "%s (%s)" % [k["ad"], k["meslek"]])
		ui._satir(ic, "Haftalık kira", o.para(k["kira"]), R["good"])
		ui._satir(ic, "Sözleşme", "%d hafta · %d hafta ödendi" % [int(k["sure"]), int(k["odenen"])])
		ui._bar(ic, "Güvenilirlik", float(k["guven"]), Color("a89870"))
		if int(k["gecik"]) > 0:
			ui._lbl(ic, "%d haftalık kira gecikti." % int(k["gecik"]), 13, R["warn"])
		ui._btn(ic, "Kiracıyı çıkar" + ("  (tazminat %s)" % o.para(int(k["kira"]) * 2) if int(k["gecik"]) == 0 else ""), func(): _ok(ui, E.kiraci_cikar(i)))
		return
	ui._lbl(ic, "İşi kendin çevirmek yerine dükkânı kiraya verebilirsin: personel ve mal derdi kalmaz, gelir sabit ama düşük. Bina kiracı elinde yıpranır.", 12, R["soluk"])
	if r.has("gizli"):
		ui._lbl(ic, "Arka odada iş varken kiracı alınmaz.", 13, R["warn"])
		return
	var ka: Array = E.kiraci_adaylari(i)
	for n in ka.size():
		var a: Dictionary = ka[n]
		var idx: int = n
		var guv: int = int(a["guven"])
		var gy := "güvenilir" if guv >= 70 else ("idare eder" if guv >= 40 else "riskli")
		ui._btn(ic, "%s, %s · %s  (%s/hafta · %d hf)" % [a["ad"], a["meslek"], gy, o.para(a["kira"]), int(a["sure"])], func(): _ok(ui, E.kiraya_ver(i, idx)))

# =====================================================================
# BİNA İÇİ: ARKA ODA (kaçak işler)
# =====================================================================
static func gizli(ui: Node, o: Node, i: int) -> void:
	var ic: Node = ui._ic
	var K: RefCounted = o.kc_k
	var r: Dictionary = o.isy[i]
	if r.has("kiraci"):
		ui._lbl(ic, "Kiracının dükkânında arka oda açılmaz.", 14, R["soluk"])
		return
	_yasak_satiri(ui, o)
	if not r.has("gizli"):
		var sec: Array = K.secenekler(i)
		if sec.is_empty():
			ui._lbl(ic, "Bu tür yerin arka odası kaçak işe uygun değil.", 14, R["soluk"])
			return
		ui._lbl(ic, "Ön tarafta dükkân döner, arka odada asıl para. Kurulum kirli parayla yapılır; her gece iz bırakır, iz biriktikçe baskın riski artar.", 13, R["soluk"])
		for t in sec:
			var tur: String = t
			var G: Dictionary = K.GIZLI[tur]
			var v: VBoxContainer = ui._kutu(ic, String(G["uzun"]))
			ui._lbl(v, String(G["ac"]), 13, R["soluk"])
			var yok: bool = tur in ["speakeasy", "imalat"] and K.yasak_once()
			ui._btn(v, "Kur  (%s kirli · %d gün)" % [o.para(K.kurulum_bedeli(i, tur)), int(G["gun"])], func(): _ok(ui, K.kur(i, tur)), yok)
		return
	var g: Dictionary = r["gizli"]
	var G2: Dictionary = K.GIZLI[g["tur"]]
	ui._bolum(ic, String(G2["uzun"]))
	if not K.hazir(g):
		ui._lbl(ic, "Kuruluyor: %d gün sonra açılır." % int(ceil(float(int(g["hazir"]) - o.t) / o.DAY)), 14, R["warn"])
	elif not K.acik(g):
		ui._damga(ic, "Mühürlü · %d gün" % int(ceil(float(int(g["kapali"]) - o.t) / o.DAY)), R["bad"])
	else:
		ui._lbl(ic, String(g.get("son", "")), 14, R["info"])
	ui._satir(ic, "Toplam kazanç", o.para(g.get("toplam", 0.0)), R["altin"])
	var rk: float = K.risk(i)
	ui._bar(ic, "İz", minf(100.0, float(g["iz"])), R["warn"], str(int(g["iz"])))
	ui._satir(ic, "Bu gece baskın riski", "%%%.1f" % (rk * 100.0), R["bad"] if rk > 0.02 else (R["warn"] if rk > 0.008 else R["good"]))
	var guv: float = o.isl.rol_puan(i, "guvenlik")
	ui._satir(ic, "Kapıdaki adam", ("güvenlik %d" % int(guv)) if guv > 0.0 else "yok — fedai / bekçi tut", R["good"] if guv >= 55.0 else R["warn"])
	var gev: float = K._agzi_sikilik(i)
	if gev > 0.0:
		ui._lbl(ic, "Personelde geveze var: dışarıya laf sızıyor (iz +%%%d)." % int(gev * 100), 12, R["warn"])
	# ayarlar
	if g["tur"] in ["speakeasy", "kumar"]:
		ui._lbl(ic, "Kapı / parola", 14)
		var h1 := _satir_h(ui, ic)
		for n in 3:
			var x: int = n
			_kucuk_btn(ui, h1, K.SIFRE_AD[x], func(): _ok(ui, K.ayar(i, "sifre", x)), false, int(g["sifre"]) == x)
		ui._lbl(ic, "Gevşek kapı: daha çok müşteri, daha çok iz. Sıkı: tanıdık yüzler, az iz.", 12, R["soluk"])
	if g["tur"] == "speakeasy":
		ui._lbl(ic, "Fiyatlar", 14)
		var h2 := _satir_h(ui, ic)
		for n in 3:
			var x: int = n
			_kucuk_btn(ui, h2, K.FIYAT_AD[x], func(): _ok(ui, K.ayar(i, "fiyat", x)), false, int(g["fiyat"]) == x)
		var st: Dictionary = o.kc["stok"]
		ui._lbl(ic, "Stok: %d banyo cini · %d yerli · %d Kanada (Ticaret defteri › Kaçak'tan ısmarla)" % [int(st["banyo"]), int(st["yerli"]), int(st["kanada"])], 12, R["soluk"])
	if g["tur"] == "imalat":
		ui._lbl(ic, "Günlük damıtma: %d şişe (şişe başı %s kirli)" % [int(g["hacim"]), o.para(K.IMALAT_MALIYET)], 14)
		var h3 := _satir_h(ui, ic)
		for d in [-10, -5, 5, 10]:
			var dd: int = d
			_kucuk_btn(ui, h3, ("+%d" % dd) if dd > 0 else str(dd), func(): _ok(ui, K.ayar(i, "hacim", int(g["hacim"]) + dd)))
		ui._lbl(ic, "Usta (kalite rolü) iyi değilse kazan patlayabilir.", 12, R["soluk"])
	if g["tur"] == "kacak_depo":
		ui._btn(ic, "Toptan satışı durdur" if g.get("toptan", false) else "Fazlasını barlara toptan sat", func(): _ok(ui, K.ayar(i, "toptan", not g.get("toptan", false))))
	var hk: String = o.hakim_of(o.harita.yerler[i]["bolge"])
	if hk != "" and hk != "oyuncu" and o.FAK.has(hk):
		ui._btn(ic, ("Paylarını kes  (%s)" if g.get("pay", true) else "%s'e pay ver  (%%%d)") % ([o.hakim_ad(hk)] if g.get("pay", true) else [o.hakim_ad(hk), int(K.PAY * 100)]), func(): _ok(ui, K.ayar(i, "pay", not g.get("pay", true))))
		ui._lbl(ic, "Mahalle %s'in: kazancın %%%d'ini alırlar. Vermezsen öfke birikir, polise isim verebilirler." % [o.hakim_ad(hk), int(K.PAY * 100)], 12, R["soluk"])
	var kk := "gk%d" % i
	ui._btn(ic, "Emin misin? Arka odayı sök" if _onay == kk else "Arka odayı sök", func():
		if _onay == kk:
			_ok(ui, K.kapat(i))
		else:
			_onay = kk
			ui._yenile(true))

static func _yasak_satiri(ui: Node, o: Node) -> void:
	var K: RefCounted = o.kc_k
	if K.yasak_once():
		ui._damga(ui._ic, "İçki yasağı 17 Ocak 1920'de başlıyor", R["info"])
	elif K.yasak():
		ui._damga(ui._ic, "Yasak yürürlükte · içki altın değerinde", R["altin"])
	else:
		ui._damga(ui._ic, "Yasak kalktı · kaçak içki para etmiyor", R["soluk"])

# =====================================================================
# TİCARET DEFTERİ SEKMELERİ
# =====================================================================
static func piyasa(ui: Node, o: Node) -> void:
	var ic: Node = ui._ic
	var E: RefCounted = o.eml_k
	ui._lbl(ic, "Mahalle endeksi: huzur, ekonomi, kanunsuzluk ve alım baskısıyla haftadan haftaya oynar. 1.00 = olağan.", 13, R["soluk"])
	ui._bolum(ic, "Mahalleler")
	var bl: Array = o.bolge.keys()
	bl.sort_custom(func(a, c): return E.endeks(a) > E.endeks(c))
	for b in bl:
		var h := _satir_h(ui, ic)
		var l: Label = ui._lbl(h, _bolge_ad(o, b), 15)
		l.custom_minimum_size = Vector2(140, 0)
		l.size_flags_horizontal = Control.SIZE_FILL
		_cizgi(h, o.eml["gecmis"].get(b, []), _trend_renk(E.trend(b)), Vector2(110, 22))
		var tr: float = E.trend(b)
		var l2: Label = ui._lbl(h, "%.2f  %s  %s" % [E.endeks(b), "▲" if tr > 0.01 else ("▼" if tr < -0.01 else "•"), _yuzde(tr)], 14, _trend_renk(tr))
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui._bolum(ic, "İlandaki yerler")
	var il: Array = []
	for i in o.isy:
		var r: Dictionary = o.isy[i]
		if r.get("bos", false) and r.get("elde", "") == "":
			il.append(i)
	il.sort_custom(func(a, c): return o.ilan_fiyat(a) < o.ilan_fiyat(c))
	if il.is_empty():
		ui._lbl(ic, "Şu an ilanda yer yok.", 13, R["soluk"])
	for i in il.slice(0, 12):
		var b: String = o.harita.yerler[i]["bolge"]
		var er: bool = o.erisim(b)
		var ii: int = i
		var dv: bool = o.isy[i].get("devren", false)
		ui._btn(ic, "%s · %s%s  (%s · kira %s/hf)" % [_yer_ad(o, i), _bolge_ad(o, b), " · devren" if dv else "", o.para(o.devren_fiyat(i) if dv else o.ilan_fiyat(i)), o.para(o.ilan_kira(i))],
			func(): ui.sokak.bina_git(ii); ui.kapat(), not er)
	ui._lbl(ic, "Tıkla: oraya yürü. İlanı içeride incele. Ayağın olmayan mahalleler soluk.", 12, R["soluk"])

static func portfoy(ui: Node, o: Node) -> void:
	var ic: Node = ui._ic
	var E: RefCounted = o.eml_k
	var l: Array = E.portfoy()
	var top := 0.0
	var borc := 0.0
	var kira := 0.0
	for i in l:
		var r: Dictionary = o.isy[i]
		if r.get("bos", false):
			continue
		top += E.deger(i)
		borc += float(r.get("ipotek", {}).get("kalan", 0.0))
		if r.has("kiraci"):
			kira += float(r["kiraci"]["kira"])
	ui._satir(ic, "Portföy değeri", o.para(top), R["altin"])
	if borc > 0.0:
		ui._satir(ic, "İpotek borcu", o.para(borc), R["warn"])
	ui._satir(ic, "Haftalık kira geliri", o.para(kira), R["good"] if kira > 0.0 else R["soluk"])
	ui._satir(ic, "Aylık emlak vergisi", o.para(E.vergi_tutar()))
	if float(o.eml["vergi_borc"]) > 0.0:
		ui._satir(ic, "Ödenmemiş vergi", "%s (%d ay)" % [o.para(o.eml["vergi_borc"]), int(o.eml["vergi_gecik"])], R["bad"])
	ui._satir(ic, "Toplanan kira", o.para(o.eml["kira_gelir"]))
	ui._satir(ic, "Alım-satım kârı", o.para(o.eml["satis_kar"]), _trend_renk(float(o.eml["satis_kar"])))
	ui._bolum(ic, "Mülklerin (%d)" % l.size())
	if l.is_empty():
		ui._lbl(ic, "Henüz mülkün yok. Dükkânlara gir: satın al, ya da ilandaki boş yerleri kirala.", 13, R["soluk"])
	for i in l:
		var r: Dictionary = o.isy[i]
		var b: String = o.harita.yerler[i]["bolge"]
		var v: VBoxContainer = ui._kutu(ic)
		var h := _satir_h(ui, v)
		ui._lbl(h, "%s · %s" % [_yer_ad(o, i), _bolge_ad(o, b)], 15, R["altin"])
		var ii: int = i
		_kucuk_btn(ui, h, "Git", func(): ui.sokak.bina_git(ii); ui.kapat()).size_flags_horizontal = Control.SIZE_SHRINK_END
		var d: Array = []
		if r.get("bos", false):
			d.append("kurulumda" if not r.get("kurulum", {}).is_empty() else ("kiraladın, boş" if r.get("elde", "") == "kira" else "tapu sende, boş"))
		else:
			d.append(o.tur_ad(i))
			if r.get("kira_mi", false):
				d.append("kiracısın")
			if r.has("kiraci"):
				d.append("kirada: %s %s/hf" % [r["kiraci"]["ad"], o.para(r["kiraci"]["kira"])])
			elif o.t < int(r.get("tadilat_bitis", 0)):
				d.append("tadilatta")
			else:
				d.append("%d personel" % r.get("personel", []).size())
			if r.has("gizli"):
				d.append("arka oda: " + String(o.kc_k.GIZLI[r["gizli"]["tur"]]["ad"]).to_lower())
			if r.has("ipotek"):
				d.append("ipotekli")
		ui._lbl(v, " · ".join(d), 13, R["soluk"])
		if not r.get("bos", false):
			var h2 := _satir_h(ui, v)
			ui._lbl(h2, "değer %s" % o.para(E.deger(i)), 13)
			ui._lbl(h2, "bakım %d" % int(E.bakim(r)), 13, R["good"] if E.bakim(r) >= 60.0 else R["warn"])
			if not r.has("kiraci"):
				ui._lbl(h2, "itibar %d" % int(r.get("itibar", 50.0)), 13)
			var tk: int = 0
			for p in r.get("personel", []):
				if not p.get("talep", {}).is_empty():
					tk += 1
			if tk > 0:
				ui._lbl(v, "%d çalışanın seni bekliyor." % tk, 13, R["warn"])

static func kacak(ui: Node, o: Node) -> void:
	var ic: Node = ui._ic
	var K: RefCounted = o.kc_k
	var k: Dictionary = o.kc
	_yasak_satiri(ui, o)
	ui._satir(ic, "Havuz", "%d / %d şişe" % [K.toplam(), K.kapasite()])
	ui._satir(ic, "Dünkü kirli kazanç", o.para(k["dun"]))
	ui._satir(ic, "Toplam kâr", o.para(k["kar"]), R["altin"])
	if int(k["baskin"]) > 0:
		ui._satir(ic, "Baskın / el konan sevkiyat", str(k["baskin"]), R["bad"])
	if int(k["zehir"]) > 0:
		ui._satir(ic, "Zehirlenen", str(k["zehir"]), R["bad"])
	ui._bolum(ic, "Kaçakçı (iskele)")
	ui._lbl(ic, "Sipariş kirli parayla, ertesi gece gelir. Yolda yakalanabilir; iskele senin elindeyse risk düşer.", 12, R["soluk"])
	for m in K.ICKI:
		var mm: String = m
		var I: Dictionary = K.ICKI[mm]
		var v: VBoxContainer = ui._kutu(ic)
		var h := _satir_h(ui, v)
		var f: float = K.fiyat(mm)
		var tb: float = float(I["taban"])
		ui._lbl(h, "%s · stok %d" % [I["ad"], int(k["stok"][mm])], 15)
		ui._lbl(h, "$%.2f/şişe %s · satış ~$%.0f" % [f, "▲" if f > tb * 1.1 else ("▼" if f < tb * 0.9 else ""), float(I["satis"])], 13, R["bad"] if f > tb * 1.15 else R["soluk"])
		var h2 := _satir_h(ui, v)
		for n in [10, 50, 150]:
			var adet: int = n
			_kucuk_btn(ui, h2, "%d · %s" % [adet, o.para(ceil(f * adet))], func(): _ok(ui, K.siparis(mm, adet)), K.yasak_once())
		if mm == "banyo":
			ui._lbl(v, "Ucuz ama metil alkol riski: biri kör olursa gazeteler yazar.", 12, R["warn"])
	if not k["siparis"].is_empty():
		ui._bolum(ic, "Yoldaki sevkiyat")
		for sp in k["siparis"]:
			ui._lbl(ic, "%d şişe %s · yarın gece" % [int(sp["adet"]), String(K.ICKI[sp["mal"]]["ad"]).to_lower()], 13, R["info"])
	ui._bolum(ic, "Arka odalar")
	var var_mi := false
	for i in o.isy:
		var r: Dictionary = o.isy[i]
		if not r.has("gizli"):
			continue
		var_mi = true
		var g: Dictionary = r["gizli"]
		var v2: VBoxContainer = ui._kutu(ic)
		var h3 := _satir_h(ui, v2)
		ui._lbl(h3, "%s · %s" % [_yer_ad(o, i), K.GIZLI[g["tur"]]["uzun"]], 15, R["altin"])
		var ii: int = i
		_kucuk_btn(ui, h3, "Git", func(): ui.sokak.bina_git(ii); ui.kapat()).size_flags_horizontal = Control.SIZE_SHRINK_END
		ui._lbl(v2, String(g.get("son", "")), 13, R["info"] if K.acik(g) else R["bad"])
		var rk: float = K.risk(i)
		ui._lbl(v2, "toplam %s · iz %d · baskın riski %%%.1f/gece" % [o.para(g.get("toplam", 0.0)), int(g["iz"]), rk * 100.0], 12, R["bad"] if rk > 0.02 else R["soluk"])
	if not var_mi:
		ui._lbl(ic, "Arka oda yok. Kendi işletmene gir: Mülk › Arka oda. Bar ve lokantada speakeasy ya da kumarhane, atölyede imalathane, depoda kaçak depo, konut ve bakkalda numara oyunu.", 13, R["soluk"])
