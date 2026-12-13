extends RefCounted
const Tema := preload("res://scripts/ui/tema.gd")
# Yazıhane arayüzü: uzman kadro (muhasebeci, avukat, ticaret müdürü), adamlara görev (keşif, takip, bul, sabotaj),
# kayıp/tutsak adamlar ve istihbarat özeti. arayuz.gd yardımcılarını (ui._lbl, ui._btn…) kullanır.

const R := {"good": Tema.IYI, "bad": Tema.KOTU, "warn": Tema.UYARI, "info": Tema.BILGI, "altin": Tema.VURGU, "soluk": Tema.SOLUK}

static var _tur := {}     # adam id -> seçili görev türü
static var _hedef := {}   # adam id -> seçili hedef indeksi

# ---------- uzman kadro ----------
static func uzmanlar(ui: Node, oyun: Node) -> void:
	var B: RefCounted = oyun.buro_k
	var w: Label = ui._lbl(ui._ic, "Yetenekli uzman nadir bulunur ve pahalıdır. Adaylar birkaç günde bir değişir. Referans araştırması dürüstlüğünü ve kimin adamı olduğunu ortaya çıkarabilir.", 13, R["soluk"])
	w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for rol in B.ROL:
		var kv: VBoxContainer = ui._kutu(ui._ic, String(B.ROL[rol]["ad"]))
		var ac: Label = ui._lbl(kv, String(B.ROL[rol]["ac"]), 13, R["soluk"])
		ac.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var p: Dictionary = B.uzman(rol)
		if not p.is_empty():
			ui._lbl(kv, "%s  ·  aylık %s" % [p["ad"], oyun.para(p["maas"])], 16, R["good"])
			ui._bar(kv, "Yetenek", p["yet"], Tema.VURGU)
			ui._bar(kv, "Dürüstlük", p["dur"], Color("7fa386"), "" if p["ref"] else "?")
			ui._bar(kv, "Sadakat", p["sad"], Color("9a8fa8"))
			ui._lbl(kv, String(p["not"]), 12, R["soluk"])
			if p.get("ajan_bilinen", false):
				ui._lbl(kv, "KÖSTEBEK: %s için çalışıyor!" % oyun.hakim_ad(p["ajan"]), 14, R["bad"])
				var rr: String = rol
				ui._btn(kv, "Sorguya çek ve kapı dışarı et", func(): ui._sonuc_goster(B.kostebek_ele(rr)))
			if rol == "muhasebeci" and float(p.get("calinan", 0.0)) > 50.0 and p["ref"]:
				ui._lbl(kv, "Defterde açıklanamayan fark: ~%s" % oyun.para(p["calinan"]), 12, R["warn"])
			var r2: String = rol
			ui._btn(kv, "İşine son ver", func(): ui._sonuc_goster(B.kov(r2)))
		var l: Array = B.adaylar(rol)
		if l.is_empty():
			ui._lbl(kv, "Şu an aday yok. Birkaç gün sonra yine sor.", 13, R["soluk"])
			continue
		ui._lbl(kv, "Adaylar:", 14, R["altin"])
		for n in l.size():
			var c: Dictionary = l[n]
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 6)
			kv.add_child(h)
			var bl: Label = ui._lbl(h, "%s — yetenek %d · dürüstlük %s · %s/ay%s" % [c["ad"], c["yet"], B.dur_yazi(c), oyun.para(c["maas"]),
				"  ⚠ %s bağlantısı" % oyun.hakim_ad(c["ajan"]) if c.get("ajan_bilinen", false) else ""], 13, Tema.YAZI)
			bl.tooltip_text = String(c["not"])
			bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var rr: String = rol
			var nn: int = n
			ui._btn(h, "Referans ($%d)" % B.REF_UCRET, func(): ui._sonuc_goster(B.referans(rr, nn)), c["ref"])
			ui._btn(h, "İşe al", func(): ui._sonuc_goster(B.ise_al(rr, nn)))
	ui._sonuc_satiri()

# ---------- görev ----------
static func gorevler(ui: Node, oyun: Node) -> void:
	var I: RefCounted = oyun.ist_k
	var w: Label = ui._lbl(ui._ic, "Haber ancak adam dönünce gelir. Dönmeyenin ne olduğunu bilemezsin: yakalanmış, ölmüş ya da konuşuyor olabilir. Gizlilik, zekâ ve ağız sıkılığı belirleyicidir.", 13, R["soluk"])
	w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var suren: Array = oyun.adamlar.filter(func(a): return a["gorev"] in ["op", "kayip"])
	if not suren.is_empty():
		ui._bolum(ui._ic, "Sahadakiler")
		for a in suren:
			var l: Label = ui._lbl(ui._ic, "%s — %s" % [a["ad"], I.durum_yazi(a)], 13, R["warn"] if a["gorev"] == "op" else R["bad"])
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	kayiplar(ui, oyun)
	var bos: Array = oyun.bos_adamlar()
	ui._bolum(ui._ic, "Boştaki adamlar")
	if bos.is_empty():
		ui._lbl(ui._ic, "Boşta adamın yok.", 14, R["soluk"])
	for a in bos:
		gorev_satiri(ui, oyun, ui._ic, a)
	ui._sonuc_satiri()

static func gorev_satiri(ui: Node, oyun: Node, ebeveyn: Node, a: Dictionary) -> void:
	var I: RefCounted = oyun.ist_k
	I.hazirla(a)
	var id: int = a["id"]
	var kv: VBoxContainer = ui._kutu(ebeveyn)
	ui._lbl(kv, "%s  ·  gizlilik %d · ağız %d · zekâ %d · %s" % [a["ad"], a["gizlilik"], a["agiz"], a["zeka"], I.ozellik_yazi(a)], 14, Tema.YAZI)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	kv.add_child(h)
	var turler: Array = I.OP.keys()
	var tur: String = _tur.get(id, "kesif")
	var ob := OptionButton.new()
	ob.focus_mode = Control.FOCUS_NONE
	for k in turler.size():
		ob.add_item(String(I.OP[turler[k]]["ad"]))
		if turler[k] == tur:
			ob.selected = k
	ob.tooltip_text = String(I.OP[tur]["ac"])
	ob.item_selected.connect(func(n: int): _tur[id] = turler[n]; _hedef[id] = 0; ui._yenile(true))
	h.add_child(ob)
	var hed: Array = I.hedefler(tur)
	if hed.is_empty():
		ui._lbl(h, "Uygun hedef yok.", 13, R["soluk"])
		return
	var hi: int = clampi(_hedef.get(id, 0), 0, hed.size() - 1)
	var ob2 := OptionButton.new()
	ob2.focus_mode = Control.FOCUS_NONE
	ob2.fit_to_longest_item = false
	ob2.custom_minimum_size = Vector2(260, 0)
	ob2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for e in hed:
		ob2.add_item(String(e[1]))
	ob2.selected = hi
	ob2.item_selected.connect(func(n: int): _hedef[id] = n; ui._yenile(true))
	h.add_child(ob2)
	var hedef: String = hed[hi][0]
	var p: float = I.sans(a, tur, hedef)
	var tahmin: String = "iyi" if p >= 0.7 else ("makul" if p >= 0.5 else ("riskli" if p >= 0.3 else "çok riskli"))
	ui._lbl(h, "Şans: %s" % tahmin, 13, R["good"] if p >= 0.6 else (R["warn"] if p >= 0.35 else R["bad"]))
	ui._btn(h, "Gönder", func(): ui._sonuc_goster(I.gorev_ver(id, tur, hedef)), not oyun.buro_k.yazihane_var())

static func kayiplar(ui: Node, oyun: Node) -> void:
	var I: RefCounted = oyun.ist_k
	var K: Dictionary = oyun.ist.get("kayip", {})
	if K.is_empty():
		return
	ui._bolum(ui._ic, "Kayıplar")
	for k in K:
		var kp: Dictionary = K[k]
		var a: Dictionary = oyun.adam_bul(int(k))
		if a.is_empty():
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		ui._ic.add_child(h)
		var l: Label = ui._lbl(h, "%s — %s" % [kp["ad"], I.durum_yazi(a)], 13, R["bad"])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var kk: String = k
		if int(kp.get("fidye", 0)) > 0 and kp["durum"] == "tutsak":
			ui._btn(h, "Fidye öde (%s)" % oyun.para(kp["fidye"]), func(): ui._sonuc_goster(I.fidye_ode(kk)))
		ui._btn(h, "Defterden sil", func(): ui._sonuc_goster(I.ekipten_sil(kk)))

# ---------- adam paneline ek ----------
static func adam_ek(ui: Node, oyun: Node, v: Node, a: Dictionary) -> void:
	var I: RefCounted = oyun.ist_k
	I.hazirla(a)
	ui._bar(v, "Gizlilik", a["gizlilik"], Color("6f7f8f"))
	ui._bar(v, "Ağız sıkılığı", a["agiz"], Color("8f7f5f"))
	var oz: Array = a["ozellik"]
	if not oz.is_empty():
		var t: Array = []
		for k in oz:
			t.append("%s (%s)" % [I.OZELLIK[k][0], I.OZELLIK[k][1]])
		var l: Label = ui._lbl(v, "Özellik: " + "; ".join(t), 13, Color(0.3, 0.25, 0.2))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

# ---------- istihbarat özeti (aile paneli) ----------
static func aile_ozet(ui: Node, oyun: Node, f: String) -> void:
	var I: RefCounted = oyun.ist_k
	var hq: int = I.hq_bilinir(f)
	var y: String = "bilinmiyor"
	if hq >= 2 and oyun.hq_yer(f) >= 0:
		y = "%s (%s)" % [oyun.harita.yerler[oyun.hq_yer(f)]["ad"], oyun.harita.bolgeler[oyun.hqb[f]]["ad"]]
	elif hq >= 1:
		y = "%s'da bir yerde" % oyun.harita.bolgeler[oyun.hqb[f]]["ad"]
	ui._lbl(ui._ic, "Karargâh: " + y, 14, R["good"] if hq >= 2 else (R["warn"] if hq == 1 else R["soluk"]))
	var ks: int = I.kasa_bilinen(f)
	if ks >= 0:
		ui._lbl(ui._ic, "Kasası (en çok kazandığı yer): %s" % oyun.harita.yerler[ks]["ad"], 14, R["altin"])
	var bil: Array = []
	for id in oyun.bolge:
		if oyun.hakim_of(id) == f and I.seviye(id) >= 1:
			bil.append(oyun.harita.bolgeler[id]["ad"])
	ui._lbl(ui._ic, "Bilinen mahalleleri: %s" % (", ".join(bil) if not bil.is_empty() else "yok — keşif gerek"), 13, R["soluk"])
