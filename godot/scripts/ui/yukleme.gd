extends CanvasLayer
# Yükleme ekranı: şehir resmi, süzülen bina parçaları, silik kâğıt dokusu, rastgele ipuçları.
# Oyun sahnesi ana iş parçacığında kurulduğu için ekran kendiliğinden yenilenmez; ağır döngüler
# ara ara nefes() çağırır, ekran orada elle çizilir. Hareket yalnız dönüşüm ve saydamlıkla yapılır
# (bunlar yeniden çizim beklemeden ekrana yansır), bu yüzden bütün yazılar baştan hazır durur.

const Tema := preload("res://scripts/ui/tema.gd")
const KLASOR := "res://assets/ui/yukleme/"
const OYUN := "res://scenes/main.tscn"
const EN_AZ := 7.0          # sn: ipucu okunabilsin
const IPUCU_SURE := 4.2     # sn
const KARE_ARA := 30        # ms
const CUBUK_EN := 520.0

const IPUCLARI := [
	"Boşluk tuşu zamanı durdurur. Zaman dururken de binalara tıklayabilirsin.",
	"1, 2 ve 3 tuşları oyunun hızını değiştirir.",
	"H tuşu seni evine götürür.",
	"İşe kabul edildiysen J tuşuyla mesaiye gidersin.",
	"İş ilanları gazetede. Kira ödeyen adamın düzenli paraya ihtiyacı var.",
	"Bir binaya ya da adama sağ tıkla: kim olduğunu öğren.",
	"F tuşu kara defteri açar. Kime ne borcun, kimle ne derdin var, orada yazar.",
	"Deftere düşman yazdıkların, çalışma odandaki panoya asılır.",
	"T tuşu adamlarını, B tuşu mahalleyi gösterir.",
	"Aileler boş durmaz: büyür, adam kaybeder, yenisini alır. Gözün üstlerinde olsun.",
	"Birinin hakkında elinde koz varsa, silahtan önce onu düşün.",
	"Temiz para ile kirli para aynı cep değildir.",
	"F6 oyunu kaydeder, F9 kaydı geri yükler.",
	"V tuşu sisi açıp kapatır.",
	"Sağ tuşu basılı tutup sürükleyerek şehri döndür, tekerlekle yaklaş.",
	"C tuşu kamerayı yeniden karakterine ortalar.",
	"Deden bu şehirde tanınan biriydi. Soyadın bazı kapıları açar, bazılarını kapatır.",
]

static var aktif: CanvasLayer = null

var _kok: Control
var _sahne: Node2D
var _parcalar: Array = []
var _yazilar: Array[Label] = []
var _dolgu: Polygon2D          # Node2D: ölçeği kurulum sırasında da hemen yansır
var _bas_ms := 0
var _son_ms := 0
var _hedef := 0.1
var _ilerleme := 0.0
var _boyut := Vector2(1376, 768)
var _hazir := false
var _hazir_ms := 0
var _kapaniyor := 0
var _eski_hiz := 1.0
var _ilk_ipucu := 0

# Menüden çağrılır: ekranı açar, sonra oyun sahnesine geçer.
static func ac(tree: SceneTree) -> void:
	if aktif != null:
		return
	var y: CanvasLayer = load("res://scripts/ui/yukleme.gd").new()
	aktif = y
	tree.root.add_child(y)
	y._gec()

# Ağır kurulum döngülerinden çağrılır; yükleme ekranı yoksa hiçbir şey yapmaz.
static func nefes(asama: float = -1.0) -> void:
	if aktif != null:
		aktif._nefes(asama)

# Oyun sahnesi kurulunca çağrılır.
static func bitti() -> void:
	if aktif != null:
		aktif._bitti()

func _gec() -> void:
	var t := get_tree()
	for i in 3:
		await t.process_frame
	t.root.disable_3d = true            # yarım kurulan şehir boşuna çizilmesin
	t.root.set_disable_input(true)      # yarım kurulan sahneye tuş/tık gitmesin
	t.change_scene_to_file(OYUN)

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bas_ms = Time.get_ticks_msec()
	_son_ms = _bas_ms
	var ekran := get_viewport().get_visible_rect().size
	_kok = Control.new()
	_kok.set_anchors_preset(Control.PRESET_FULL_RECT)
	_kok.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_kok)
	var zemin := ColorRect.new()
	zemin.color = Color("e9e2cf")
	zemin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_kok.add_child(zemin)
	_sahne = Node2D.new()
	_kok.add_child(_sahne)
	_resim_kur()
	var kagit := TextureRect.new()
	kagit.texture = load(KLASOR + "kagit.jpg")
	kagit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	kagit.stretch_mode = TextureRect.STRETCH_SCALE
	var km := CanvasItemMaterial.new()
	km.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	kagit.material = km
	kagit.position = Vector2.ZERO
	kagit.size = ekran
	_kok.add_child(kagit)
	_alt_kur(ekran)
	_guncelle(0.0)

func _resim_kur() -> void:
	var arka := Sprite2D.new()
	arka.texture = load(KLASOR + "arka.jpg")
	arka.centered = false
	arka.position = -_boyut / 2.0
	arka.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sahne.add_child(arka)
	var veri: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KLASOR + "parcalar.json"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1923
	for d in veri["parcalar"]:
		var s := Sprite2D.new()
		s.texture = load(KLASOR + "%s.png" % d["ad"])
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var merkez := Vector2(d["x"] + d["w"] / 2.0, d["y"] + d["h"] / 2.0) - _boyut / 2.0
		s.position = merkez
		_sahne.add_child(s)
		var kucuk := clampf(1.0 - float(d["alan"]) / 5000.0, 0.0, 1.0)   # küçük parça daha oynak
		_parcalar.append({"n": s, "m": merkez,
			"gy": 3.5 + 5.0 * kucuk + rng.randf() * 1.5, "gx": 1.0 + 3.0 * kucuk,
			"hy": rng.randf_range(0.7, 1.15), "hx": rng.randf_range(0.35, 0.7),
			"d": 0.012 + 0.05 * kucuk, "hd": rng.randf_range(0.4, 0.8),
			"f": rng.randf() * TAU, "f2": rng.randf() * TAU})

func _yazi(metin: String, punto: int, renk: Color) -> Label:
	var l := Label.new()
	l.text = metin
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", Tema.yazi_tipi())
	l.add_theme_font_size_override("font_size", punto)
	l.add_theme_color_override("font_color", renk)
	return l

func _alt_kur(ekran: Vector2) -> void:
	var murekkep := Color("2a1f14")
	var kutu := Panel.new()
	kutu.add_theme_stylebox_override("panel", Tema.hud_panel("panel_parsomen", 56, 0))
	kutu.size = Vector2(760, 132)
	kutu.position = Vector2((ekran.x - 760.0) / 2.0, ekran.y - 152.0)
	_kok.add_child(kutu)
	var baslik := _yazi("— BİLİYOR MUYDUN? —", 13, Color("7a5a2e"))
	baslik.position = Vector2(0, 16)
	baslik.size = Vector2(760, 20)
	kutu.add_child(baslik)
	var sira := range(IPUCLARI.size())
	sira.shuffle()
	for i in sira:
		var l := _yazi(IPUCLARI[i], 19, murekkep)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.position = Vector2(60, 36)
		l.size = Vector2(640, 60)
		l.modulate.a = 0.0
		kutu.add_child(l)
		_yazilar.append(l)
	var ray := ColorRect.new()
	ray.color = Color(0.16, 0.12, 0.08, 0.25)
	ray.position = Vector2((760.0 - CUBUK_EN) / 2.0, 104)
	ray.size = Vector2(CUBUK_EN, 5)
	kutu.add_child(ray)
	_dolgu = Polygon2D.new()
	_dolgu.color = Color("7d2a1d")
	_dolgu.position = ray.position
	_dolgu.polygon = PackedVector2Array([Vector2.ZERO, Vector2(CUBUK_EN, 0), Vector2(CUBUK_EN, 5), Vector2(0, 5)])
	_dolgu.scale.x = 0.0
	kutu.add_child(_dolgu)
	var ust := _yazi("Şehir kuruluyor…", 22, murekkep)
	ust.position = Vector2(0, 18)
	ust.size = Vector2(ekran.x, 30)
	ust.add_theme_color_override("font_outline_color", Color(0.93, 0.9, 0.82, 0.9))
	ust.add_theme_constant_override("outline_size", 8)
	_kok.add_child(ust)

func _guncelle(dt: float) -> void:
	var t := (Time.get_ticks_msec() - _bas_ms) / 1000.0
	var ekran := get_viewport().get_visible_rect().size
	var olcek := maxf(ekran.x / _boyut.x, ekran.y / _boyut.y) * (1.015 + 0.05 * (1.0 - exp(-t / 14.0)))
	_sahne.position = ekran / 2.0
	_sahne.scale = Vector2(olcek, olcek)
	for p in _parcalar:
		var n: Sprite2D = p["n"]
		n.position = p["m"] + Vector2(sin(t * p["hx"] + p["f2"]) * p["gx"], sin(t * p["hy"] + p["f"]) * p["gy"])
		n.rotation = sin(t * p["hd"] + p["f2"]) * p["d"]
	var no := int(t / IPUCU_SURE)
	var ic := fmod(t, IPUCU_SURE)
	var a := clampf(minf(ic, IPUCU_SURE - ic) / 0.45, 0.0, 1.0)
	if no == 0 and ic < IPUCU_SURE / 2.0:
		a = 1.0
	for i in _yazilar.size():
		_yazilar[i].modulate.a = a if i == no % _yazilar.size() else 0.0
	_hedef = minf(_hedef + dt * 0.012, 0.99)
	if _hazir:
		_hedef = 1.0 if t >= EN_AZ else maxf(_hedef, 0.9 + 0.1 * t / EN_AZ)
	_ilerleme = move_toward(_ilerleme, _hedef, dt * (0.04 + absf(_hedef - _ilerleme) * 1.8))
	_dolgu.scale.x = _ilerleme

func _nefes(asama: float) -> void:
	if asama >= 0.0:
		_hedef = maxf(_hedef, asama)
	var simdi := Time.get_ticks_msec()
	if simdi - _son_ms < KARE_ARA or DisplayServer.get_name() == "headless":
		return
	var dt := minf((simdi - _son_ms) / 1000.0, 0.1)
	_son_ms = simdi
	_guncelle(dt)
	DisplayServer.process_events()   # Windows "yanıt vermiyor" demesin
	RenderingServer.force_draw()

func _bitti() -> void:
	_hazir = true
	_eski_hiz = Engine.time_scale
	Engine.time_scale = 0.0          # ekran kalkana dek oyun saati işlemesin
	var t := get_tree()
	t.root.disable_3d = false        # şehir perdenin arkasında ısınsın
	get_parent().move_child.call_deferred(self, -1)

func _process(_delta: float) -> void:
	var simdi := Time.get_ticks_msec()
	var dt := minf((simdi - _son_ms) / 1000.0, 0.1)
	_son_ms = simdi
	_guncelle(dt)
	if not _hazir:
		return
	var t := (simdi - _bas_ms) / 1000.0
	if _kapaniyor == 0:
		if t >= EN_AZ and _ilerleme > 0.995:
			_kapaniyor = simdi
			get_tree().root.set_disable_input(false)
			Engine.time_scale = _eski_hiz
		return
	var k := (simdi - _kapaniyor) / 700.0
	_kok.modulate.a = clampf(1.0 - k, 0.0, 1.0)
	_kok.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if k >= 1.0:
		aktif = null
		queue_free()
