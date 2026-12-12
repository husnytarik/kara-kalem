extends Control
# Ana menü ve karakter yaratma. Her şey kodla kuruluyor (arayuz.gd gibi).
# Komut satırı argümanı varsa (test/doğrulama) menü atlanır; --menu ana menüyü, --kur karakter ekranını açar.

const Profil := preload("res://scripts/core/profil.gd")
const Tema := preload("res://scripts/ui/tema.gd")
const ALTIN := Tema.VURGU
const SOLUK := Tema.SOLUK
const OYUN := "res://scenes/main.tscn"
const Yukleme := preload("res://scripts/ui/yukleme.gd")

var _ana: Control
var _kur: Control
var _p := {"ad": "", "cins": "e", "yas": 28, "koken": "havaalani", "aile": "marchetti", "gecmis": "yok"}
var _ad_giris: LineEdit
var _yas_etiket: Label
var _koken_acik: Label
var _gecmis_acik: Label
var _aile_satir: Control
var _ozet_kutu: VBoxContainer
var _t := 0.0
var _ekran_yol := ""

# ---------- ortak görünüm yardımcıları (duraklat.gd de kullanır; renkler tema.gd'den) ----------
static func panel_stil(arka: Color = Tema.ARKA) -> StyleBox:
	return Tema.stil(arka, Tema.KENAR, 16, 6)

static func _dugme_stil(c: Color, kenar: Color = Tema.KENAR) -> StyleBox:
	var sb := Tema.dugme_stil(c, kenar)
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

static func dugme_giydir(b: Button, boyut: int = 22) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", Tema.boyut(boyut))
	b.add_theme_stylebox_override("normal", _dugme_stil(Tema.DUGME))
	b.add_theme_stylebox_override("hover", _dugme_stil(Tema.DUGME_UZERI, Tema.VURGU))
	b.add_theme_stylebox_override("pressed", _dugme_stil(Tema.DUGME_BASILI, Tema.VURGU))
	b.add_theme_stylebox_override("disabled", _dugme_stil(Color(0.11, 0.12, 0.13), Color(0.18, 0.19, 0.21)))
	b.add_theme_color_override("font_color", Tema.YAZI)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.25))

static func dugme(ebeveyn: Node, metin: String, fn: Callable, boyut: int = 22) -> Button:
	var b := Button.new()
	b.text = metin
	b.custom_minimum_size = Vector2(0, 36)
	dugme_giydir(b, boyut)
	b.pressed.connect(fn)
	ebeveyn.add_child(b)
	return b

static func etiket(ebeveyn: Node, metin: String, boyut: int = 16, renk: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = metin
	l.add_theme_font_size_override("font_size", Tema.boyut(boyut))
	l.add_theme_color_override("font_color", renk)
	ebeveyn.add_child(l)
	return l

# ---------- kurulum ----------
# Pencere arkadayken kare sayısı kısılır: fan boşuna dönmesin.
func _notification(n: int) -> void:
	if n == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Engine.max_fps = 15
	elif n == NOTIFICATION_APPLICATION_FOCUS_IN or n == NOTIFICATION_EXIT_TREE:
		Engine.max_fps = int(ProjectSettings.get_setting("application/run/max_fps", 60))

func _ready() -> void:
	Engine.time_scale = 1.0
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--oda="):
			args.append("--menu")
		if a.begins_with("--menuekran="):
			_ekran_yol = a.substr(12).split(",")[0]
			if a.ends_with(",kur"):
				args.append("--kur")
			args.append("--menu")
	if args.size() > 0 and not args.has("--menu") and not args.has("--kur"):
		get_tree().change_scene_to_file.call_deferred(OYUN)   # doğrulama modu: doğrudan oyun
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_oda_kur(args)
	_ana_kur()
	_kur_kur()
	_kur.visible = args.has("--kur")
	_ana.visible = not _kur.visible
	_p["ad"] = Profil.rastgele_ad()
	_ad_giris.text = _p["ad"]
	_guncelle()

func _process(d: float) -> void:
	_t += d
	if _ekran_yol != "" and _t > 3.0:
		get_viewport().get_texture().get_image().save_png(_ekran_yol)
		get_tree().quit()

# Arka plan: oyundaki çalışma odası (3D, canlı). "Devam et" yuvasının durumuna göre dolar.
func _oda_kur(args: PackedStringArray) -> void:
	var Oda := preload("res://scripts/core/oda.gd")
	var ozet: Dictionary = Oda.varsayilan()
	var KY := load("res://scripts/core/kayitlar.gd")
	var slot: String = KY.en_yeni()
	if slot != "":
		ozet.merge(KY.meta(slot).get("oda", {}), true)
	for a in args:   # test: --oda=zengin|silahli|polis|hasta
		if a.begins_with("--oda="):
			ozet.merge(_oda_deneme(a.substr(6)), true)
	var kap := SubViewportContainer.new()
	kap.stretch = true
	kap.set_anchors_preset(Control.PRESET_FULL_RECT)
	kap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(kap)
	var vp := SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.handle_input_locally = false
	kap.add_child(vp)
	var oda: Node3D = load("res://scripts/ui/calisma_odasi.gd").new()
	vp.add_child(oda)
	oda.kur(ozet)
	# soldan koyulaştır (menü okunaklı olsun) + kenar vinyeti
	for k in 2:
		var g := Gradient.new()
		var gt := GradientTexture2D.new()
		if k == 0:
			g.colors = PackedColorArray([Color(0, 0, 0, 0.7), Color(0, 0, 0, 0.0)])
			gt.fill_from = Vector2(0, 0.5)
			gt.fill_to = Vector2(0.55, 0.5)
		else:
			g.colors = PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.55)])
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(1.05, 0.9)
		g.offsets = PackedFloat32Array([0.0, 1.0] if k == 0 else [0.55, 1.0])
		gt.gradient = g
		var tr := TextureRect.new()
		tr.texture = gt
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)

func _dd(ad: String, neden: String, agirlik: int, renk: String) -> Dictionary:
	return {"ad": ad, "neden": neden, "agirlik": agirlik, "renk": renk}

func _oda_deneme(ad: String) -> Dictionary:
	match ad:
		"zengin":
			return {"para": 180000, "silah": ["kisa", "uzun", "uzun", "kisa", "yakin", "uzun"], "ozel": 1, "adam": 8, "mahalle": 7, "nesil": 2, "saat": 21.5,
				"dusman": [_dd("Salvatore Marchetti", "Kan", 3, "c2506b"), _dd("Patrick Doyle", "İhanet", 3, "58a866"), _dd("Angelo Genna", "Borç", 2, "d4743a"), _dd("Bugs Moran", "Hakaret", 2, "9a7ad0"), _dd("Wong Li", "İhbar", 1, "3fb6b0"), _dd("Frank Nolan", "Borç", 1, "5f8fc4"), _dd("Tony Rizzo", "Borç", 1, "c2506b")]}
		"silahli":
			return {"para": 4000, "silah": ["kisa", "uzun", "kisa"], "ozel": 0, "adam": 3, "mahalle": 2, "dusman": [_dd("Sean O'Banion", "Hakaret", 2, "58a866")]}
		"polis":
			return {"para": 900, "arama": 80, "stres": 85, "hasta": true, "adam": 2, "silah": ["kisa"]}
	return {}

func _ana_kur() -> void:
	_ana = Control.new()
	_ana.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_ana)
	var vp := get_viewport_rect().size
	var kutu := VBoxContainer.new()
	kutu.position = Vector2(vp.x * 0.07, vp.y * 0.13)
	kutu.custom_minimum_size = Vector2(400, 0)
	kutu.add_theme_constant_override("separation", 12)
	_ana.add_child(kutu)
	_sus(kutu)
	var bas := etiket(kutu, "KARA KALEM", 64, ALTIN)
	bas.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	bas.add_theme_constant_override("outline_size", 12)
	_sus(kutu)
	etiket(kutu, "Şehir seninle büyür. Ya da seni yutar.", 18, Color(0.85, 0.78, 0.65))
	var bosluk := Control.new()
	bosluk.custom_minimum_size = Vector2(0, 30)
	kutu.add_child(bosluk)
	var d1 := dugme(kutu, "Yeni oyun", _yeni, 26)
	var dev := dugme(kutu, "Devam et", _devam, 26)
	dev.disabled = not load("res://scripts/core/kayitlar.gd").hicbiri_var()
	var d3 := dugme(kutu, "Çıkış", func(): get_tree().quit(), 26)
	for d in [d1, dev, d3]:
		d.custom_minimum_size = Vector2(320, 44)
		d.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var alt := etiket(_ana, "CHICAGO  ·  1920  ·  YASAK DÖNEMİ", 14, Color(1, 0.85, 0.55, 0.55))
	alt.position = Vector2(vp.x * 0.07, vp.y - 48.0)

# Başlık altı/üstü: ince altın çizgi, ortada baklava.
func _sus(ebeveyn: Node) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.custom_minimum_size = Vector2(380, 10)
	ebeveyn.add_child(h)
	for i in 3:
		if i == 1:
			var l := etiket(h, "◆", 11, ALTIN)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		else:
			var c := ColorRect.new()
			c.color = Color(ALTIN.r, ALTIN.g, ALTIN.b, 0.7)
			c.custom_minimum_size = Vector2(0, 1.5)
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(c)

func _kur_kur() -> void:
	_kur = Control.new()
	_kur.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_kur)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", panel_stil())
	pc.position = Vector2(140, 50)
	pc.custom_minimum_size = Vector2(1000, 600)
	pc.size = Vector2(1000, 600)
	_kur.add_child(pc)
	var dis := VBoxContainer.new()
	dis.add_theme_constant_override("separation", 10)
	pc.add_child(dis)
	etiket(dis, "YENİ OYUN", 30, ALTIN)
	var orta := HBoxContainer.new()
	orta.add_theme_constant_override("separation", 28)
	orta.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dis.add_child(orta)
	# sol: seçimler
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(600, 0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	orta.add_child(sc)
	var sol := VBoxContainer.new()
	sol.custom_minimum_size = Vector2(590, 0)
	sol.add_theme_constant_override("separation", 8)
	sc.add_child(sol)
	var cins_satir := HBoxContainer.new()
	cins_satir.add_theme_constant_override("separation", 12)
	sol.add_child(cins_satir)
	etiket(cins_satir, "Cinsiyet", 18, ALTIN)
	var grup := ButtonGroup.new()
	for c in [["e", "Erkek"], ["k", "Kadın"]]:
		var kod: String = c[0]
		_secim_dugmesi(cins_satir, c[1], grup, _p.get("cins", "e") == kod, func(): _cins_sec(kod)).custom_minimum_size = Vector2(120, 34)
	etiket(sol, "Adın", 18, ALTIN)
	var satir := HBoxContainer.new()
	sol.add_child(satir)
	_ad_giris = LineEdit.new()
	_ad_giris.custom_minimum_size = Vector2(320, 34)
	_ad_giris.max_length = 28
	_ad_giris.add_theme_font_size_override("font_size", Tema.boyut(20))
	_ad_giris.text_changed.connect(func(m: String):
		_p["ad"] = m
		_guncelle())
	satir.add_child(_ad_giris)
	var zar := dugme(satir, "Rastgele", _zar, 16)
	zar.custom_minimum_size = Vector2(110, 34)
	etiket(sol, "Ailenin adı (boş bırakırsan soyadından türer)", 18, ALTIN)
	var aile_giris := LineEdit.new()
	aile_giris.custom_minimum_size = Vector2(320, 34)
	aile_giris.max_length = 28
	aile_giris.placeholder_text = "ör. Romano Ailesi"
	aile_giris.add_theme_font_size_override("font_size", Tema.boyut(20))
	aile_giris.text_changed.connect(func(m: String):
		_p["aile_ad"] = m
		_guncelle())
	sol.add_child(aile_giris)
	var yas_satir := HBoxContainer.new()
	yas_satir.add_theme_constant_override("separation", 12)
	sol.add_child(yas_satir)
	etiket(yas_satir, "Yaşın", 18, ALTIN)
	var sl := HSlider.new()
	sl.min_value = 18
	sl.max_value = 60
	sl.step = 1
	sl.value = _p["yas"]
	sl.custom_minimum_size = Vector2(260, 24)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.focus_mode = Control.FOCUS_NONE
	sl.value_changed.connect(func(v: float):
		_p["yas"] = int(v)
		_guncelle())
	yas_satir.add_child(sl)
	_yas_etiket = etiket(yas_satir, "", 20)
	var giris := etiket(sol, "Havaalanına indin. Elinde dedenden kalan bir daire ve birkaç yüz dolar var. Mafya, esnaf, tüccar ya da bambaşka biri: kim olacağına şehirde vereceğin kararlar karar verir.", 17, SOLUK)
	giris.custom_minimum_size = Vector2(580, 90)
	giris.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# sağ: özet
	var sag := PanelContainer.new()
	sag.add_theme_stylebox_override("panel", panel_stil(Tema.ARKA2))
	sag.custom_minimum_size = Vector2(330, 0)
	orta.add_child(sag)
	_ozet_kutu = VBoxContainer.new()
	_ozet_kutu.add_theme_constant_override("separation", 6)
	sag.add_child(_ozet_kutu)
	# alt: düğmeler
	var alt := HBoxContainer.new()
	alt.add_theme_constant_override("separation", 14)
	dis.add_child(alt)
	var geri := dugme(alt, "Geri", _geri, 20)
	geri.custom_minimum_size = Vector2(140, 38)
	var bos := Control.new()
	bos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	alt.add_child(bos)
	var basla := dugme(alt, "Oyuna başla", _basla, 24)
	basla.custom_minimum_size = Vector2(220, 42)

func _yeni() -> void:
	_ana.visible = false
	_kur.visible = true

func _geri() -> void:
	_kur.visible = false
	_ana.visible = true

func _devam() -> void:
	var kp: CanvasLayer = load("res://scripts/ui/kayit_paneli.gd").new()
	add_child(kp)
	kp.kur("yukle", func(s: String):
		Profil.yukle_slot = s
		Profil.yukle_basta = true
		Yukleme.ac(get_tree()))

# Ad rastgele üretilmişse cinsiyete uyanıyla değişir; elle yazılan ada dokunulmaz.
func _cins_sec(c: String) -> void:
	_p["cins"] = c
	var ilk: String = str(_p["ad"]).get_slice(" ", 0)
	if ilk == "" or Profil.ISIMLER_AD.has(ilk) or Profil.ISIMLER_KADIN.has(ilk):
		_zar()
	else:
		_guncelle()

func _zar() -> void:
	_p["ad"] = Profil.rastgele_ad(_p.get("cins", "e"))
	_ad_giris.text = _p["ad"]
	_guncelle()

func _secim_dugmesi(ebeveyn: Node, metin: String, grup: ButtonGroup, acik: bool, fn: Callable) -> Button:
	var b := Button.new()
	b.text = metin
	b.toggle_mode = true
	b.button_group = grup
	b.button_pressed = acik
	dugme_giydir(b, 18)
	b.add_theme_stylebox_override("pressed", _dugme_stil(Tema.DUGME_BASILI, ALTIN))
	b.add_theme_stylebox_override("hover_pressed", _dugme_stil(Tema.DUGME_BASILI, ALTIN))
	b.pressed.connect(fn)
	ebeveyn.add_child(b)
	return b

func _guncelle() -> void:
	var p := _p.duplicate()
	var o := Profil.ozet(p)
	_yas_etiket.text = "%d" % p["yas"]
	for c in _ozet_kutu.get_children():
		c.queue_free()
	var ad: String = p["ad"].strip_edges()
	etiket(_ozet_kutu, ad if ad != "" else "(adsız)", 26, ALTIN)
	etiket(_ozet_kutu, "%d yaşında · havaalanından gelen" % p["yas"], 16, SOLUK)
	etiket(_ozet_kutu, Profil.aile_adi(p), 16, ALTIN)
	etiket(_ozet_kutu, "", 6)
	var s: Dictionary = o["stat"]
	for st in [["guc", "Güç"], ["nisan", "Nişan"], ["zeka", "Zekâ"], ["karizma", "Karizma"]]:
		var h := HBoxContainer.new()
		_ozet_kutu.add_child(h)
		var l := etiket(h, st[1], 17)
		l.custom_minimum_size = Vector2(90, 0)
		var bar := ProgressBar.new()
		bar.min_value = 0
		bar.max_value = 10
		bar.value = s[st[0]]
		bar.show_percentage = false
		bar.add_theme_stylebox_override("fill", _dugme_stil(Color(0.55, 0.56, 0.6), Color(0.55, 0.56, 0.6)))
		bar.add_theme_stylebox_override("background", _dugme_stil(Color(0.16, 0.17, 0.19), Color(0.16, 0.17, 0.19)))
		bar.custom_minimum_size = Vector2(170, 12)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(bar)
		etiket(h, " %d" % s[st[0]], 17, ALTIN)
	etiket(_ozet_kutu, "", 6)
	etiket(_ozet_kutu, "Başlangıç", 18, ALTIN)
	etiket(_ozet_kutu, "Yer: %s" % o["konum"], 16)
	etiket(_ozet_kutu, "Para: $%d temiz · $%d kirli" % [o["temiz"], o["kirli"]], 16)
	if o["kira"] > 0:
		etiket(_ozet_kutu, "Oda kirası: $%d / ay (iş bulmalısın)" % o["kira"], 16, Tema.UYARI)
	etiket(_ozet_kutu, "Dedenden kalan daire: kira yok", 16, Tema.IYI)
	etiket(_ozet_kutu, "Can: %d" % int(o["hp"]), 16, SOLUK)

func _basla() -> void:
	var ad: String = _p["ad"].strip_edges()
	if ad == "":
		ad = Profil.rastgele_ad(_p.get("cins", "e"))
	var p := _p.duplicate()
	p["ad"] = ad
	Profil.aktif = p
	Yukleme.ac(get_tree())
