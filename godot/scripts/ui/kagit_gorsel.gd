extends Control
# Panel başlığındaki çerçeveli fotoğraf (gazete şablonu). assets/ui/panel/<anahtar>.png|jpg|webp dosyasını okur,
# gri tona çevirip kâğıda sepya mürekkep gibi basar. Anahtar sırası: [özel ad, tür, genel]; ilk bulunan kullanılır.
# Hiçbiri yoksa ayarla() false döner ve başlık görselsiz çizilir.

const KLASOR := "res://assets/ui/panel/"
const UZANTILAR := ["png", "jpg", "jpeg", "webp"]
const GEN := 760
const YUK := 760                          # 3:2 yatay çerçeve
const MUREKKEP := Color(0.22, 0.14, 0.07) # sepya toner
const YOGUNLUK := 0.92

static var _onb := {}
static var _kilit := Mutex.new()
static var _gorev := -1     # arka plandaki ön işleme
static var _iptal := false  # çıkışta yarıda kesilir, yoksa oyun kapanırken dakikalarca bekler
var _tex: ImageTexture

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	self_modulate = Color(1, 1, 1, 0.42)

static func slug(s: String) -> String:
	var t := s.to_lower()
	for p in [["'", ""], ["ı", "i"], ["ğ", "g"], ["ü", "u"], ["ş", "s"], ["ö", "o"], ["ç", "c"], ["â", "a"], ["î", "i"], ["û", "u"]]:
		t = t.replace(p[0], p[1])
	var r := ""
	for ch in t:
		r += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while r.contains("__"):
		r = r.replace("__", "_")
	return r.trim_prefix("_").trim_suffix("_")

func ayarla(anahtarlar: Array) -> bool:
	_tex = null
	for k in anahtarlar:
		var t := _yukle(str(k))
		if t != null:
			_tex = t
			break
	queue_redraw()
	return _tex != null

static func _yukle(k: String) -> ImageTexture:
	if k == "":
		return null
	_kilit.lock()
	var var_mi: bool = _onb.has(k)
	var hazir: ImageTexture = _onb[k] if var_mi else null
	_kilit.unlock()
	if var_mi:
		return hazir
	var sonuc: ImageTexture = null
	for u in UZANTILAR:
		var yol: String = KLASOR + k + "." + u
		if ResourceLoader.exists(yol):
			var kaynak = load(yol)
			if kaynak is Texture2D:
				sonuc = _fotokopi((kaynak as Texture2D).get_image())
			break
	if _iptal and sonuc == null:
		return null   # yarıda kaldı: önbelleğe yazma
	_kilit.lock()
	_onb[k] = sonuc
	_kilit.unlock()
	return sonuc

# Tüm panel görsellerini arka plan iş parçacığında önceden işler (ilk açılışta takılmayı önler).
static func onisit() -> void:
	if _gorev != -1:
		return
	var adlar: Array = []
	for f in DirAccess.get_files_at(KLASOR):
		var ad: String = f.trim_suffix(".import").trim_suffix(".remap")
		if ad.get_extension() in UZANTILAR and not adlar.has(ad.get_basename()):
			adlar.append(ad.get_basename())
	_gorev = WorkerThreadPool.add_task(func():
		for a in adlar:
			if _iptal:
				break
			_yukle(a))

static func durdur() -> void:
	if _gorev == -1:
		return
	_iptal = true
	WorkerThreadPool.wait_for_task_completion(_gorev)
	_gorev = -1
	_iptal = false

# Kaynak görseli kırp (yatay, üstten ~%30) -> gri -> kontrast aç -> hafif toner dokusu; sepya + alfa döndürür.
static func _fotokopi(kaynak: Image) -> ImageTexture:
	if kaynak == null:
		return null
	var img := kaynak.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	# Kırpma yok: görselin TAMAMI, oranı korunarak GEN x YUK kutusuna sığdırılır.
	var kw := img.get_width()
	var kh := img.get_height()
	var olcek := minf(float(GEN) / kw, float(YUK) / kh)
	var gw := maxi(8, int(round(kw * olcek)))
	var gh := maxi(8, int(round(kh * olcek)))
	img.resize(gw, gh, Image.INTERPOLATE_LANCZOS)
	var gri := PackedFloat32Array()
	gri.resize(gw * gh)
	var hist := PackedInt32Array()
	hist.resize(256)
	for y in gh:
		if _iptal:
			return null
		for x in gw:
			var c := img.get_pixel(x, y)
			var l := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			l = lerpf(1.0, l, c.a)
			gri[y * gw + x] = l
			hist[clampi(int(l * 255.0), 0, 255)] += 1
	var topla := 0
	var alt := 0.0
	var ust := 1.0
	var esik_a := int(gw * gh * 0.02)
	var esik_u := int(gw * gh * 0.98)
	var bulundu_a := false
	for i in 256:
		topla += hist[i]
		if not bulundu_a and topla >= esik_a:
			alt = i / 255.0
			bulundu_a = true
		if topla >= esik_u:
			ust = i / 255.0
			break
	if ust - alt < 0.1:
		ust = alt + 0.1
	var gur := FastNoiseLite.new()
	gur.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	gur.frequency = 0.09
	var cikti := Image.create(gw, gh, false, Image.FORMAT_RGBA8)
	for y in gh:
		if _iptal:
			return null
		for x in gw:
			var l := clampf((gri[y * gw + x] - alt) / (ust - alt), 0.0, 1.0)
			var mur := pow(1.0 - l, 1.1)
			var doku := 0.88 + 0.12 * gur.get_noise_2d(x, y)
			var a := clampf(mur * doku, 0.0, 1.0) * YOGUNLUK
			cikti.set_pixel(x, y, Color(MUREKKEP.r, MUREKKEP.g, MUREKKEP.b, a))
	return ImageTexture.create_from_image(cikti)

func _draw() -> void:
	if _tex == null or size.x < 8.0:
		return
	# Panelin tamamını kaplar (cover): oran korunur, taşan kısım kırpılır; üstten hizalı.
	var ts := _tex.get_size()
	var o := maxf(size.x / ts.x, size.y / ts.y)
	var d := ts * o
	draw_texture_rect(_tex, Rect2(Vector2((size.x - d.x) * 0.5, 0), d), false)
