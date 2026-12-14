extends Node
# Portreler gerçek karakter modelinden çekilir: ayrı bir dünyada (SubViewport) kişi giydirilir, kafa-omuz kadrajı
# bir kez render edilip ada göre önbelleğe alınır. Aynı ad her zaman aynı kılığı alır (ad tohumlu); oyuncu kendi giysisiyle çıkar.
# Kullanım: PortreCizer.iste(ad, func(tex): ...). Kare başına bir portre çekilir, panel açılırken takılma olmasın.

const Sakin := preload("res://scripts/characters/sakin.gd")
const Kiyafet := preload("res://scripts/core/kiyafet.gd")
const Stil := preload("res://scripts/core/mahalle_stil.gd")
const BOYUT := Vector2i(220, 260)

static var _ben: Node
static var _onbellek := {}      # anahtar -> ImageTexture
static var bilinen := {}         # ad -> {kilik, cins}: sokakta görülen isimli kişiler (portre aynı kılıkla çıksın)

var _kuyruk: Array = []          # [anahtar, ad, [geri çağrılar]]
var _bekleyen := {}              # anahtar -> geri çağrı listesi
var _vp: SubViewport
var _kok: Node3D
var _kam: Camera3D
var _calisiyor := false

static func iste(ad: String, geri: Callable) -> void:
	var anahtar := _anahtar(ad)
	if _onbellek.has(anahtar):
		geri.call(_onbellek[anahtar])
		return
	if _ben == null or not is_instance_valid(_ben):
		_ben = load("res://scripts/ui/portre_cizer.gd").new()
		_ben.name = "PortreCizer"
		(Engine.get_main_loop() as SceneTree).root.add_child(_ben)
	_ben._ekle(anahtar, ad, geri)

# Oyuncunun portresi giysi değişince yenilenir.
static func _anahtar(ad: String) -> String:
	var o = _oyun()
	if o != null and ad == String(o.profil.get("ad", "")):
		return "ben|%s|%d" % [o.profil.get("cins", "e"), o.giysi.hash()]
	return ad

static var oyun: Node            # arayüz kurulurken verilir (oyuncunun adı/giysisi için)

static func _oyun():
	return oyun if oyun != null and is_instance_valid(oyun) else null

func _ekle(anahtar: String, ad: String, geri: Callable) -> void:
	if _bekleyen.has(anahtar):
		_bekleyen[anahtar].append(geri)
		return
	_bekleyen[anahtar] = [geri]
	_kuyruk.append([anahtar, ad])
	if not _calisiyor:
		_isle()

func _sahne_kur() -> void:
	_vp = SubViewport.new()
	_vp.size = BOYUT
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var ortam := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2a2118")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8a7a66")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	ortam.environment = env
	_vp.add_child(ortam)
	var ana := DirectionalLight3D.new()     # sıcak ana ışık, soldan-yukarıdan
	ana.light_color = Color("ffe2b8")
	ana.light_energy = 1.25
	ana.rotation_degrees = Vector3(-30, -35, 0)
	_vp.add_child(ana)
	var arka := DirectionalLight3D.new()    # soğuk kenar ışığı, arkadan
	arka.light_color = Color("9fb4d6")
	arka.light_energy = 0.6
	arka.rotation_degrees = Vector3(-20, 160, 0)
	_vp.add_child(arka)
	_kam = Camera3D.new()
	_kam.fov = 24.0
	_vp.add_child(_kam)
	_kok = Node3D.new()
	_vp.add_child(_kok)

func _isle() -> void:
	_calisiyor = true
	if _vp == null:
		_sahne_kur()
	while not _kuyruk.is_empty():
		var is_: Array = _kuyruk.pop_front()
		var anahtar: String = is_[0]
		var ad: String = is_[1]
		var cins := _kur(ad)
		var y: float = float(Kiyafet.BOY[cins]) * 0.86
		_kam.position = Vector3(0.12, y + 0.04, 1.75)
		_kam.look_at(Vector3(0, y - 0.04, 0))
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		var tex := ImageTexture.create_from_image(img)
		_onbellek[anahtar] = tex
		for c in _bekleyen.get(anahtar, []):
			if (c as Callable).is_valid():
				c.call(tex)
		_bekleyen.erase(anahtar)
	for c in _kok.get_children():
		c.queue_free()
	_calisiyor = false

# Kişiyi kurar ve giydirir; cinsi döner.
func _kur(ad: String) -> String:
	for c in _kok.get_children():
		_kok.remove_child(c)
		c.queue_free()
	var o = _oyun()
	var ben: bool = o != null and ad == String(o.profil.get("ad", ""))
	var cins := "e"
	var kilik := {}
	if ben:
		cins = String(o.profil.get("cins", "e"))
	elif bilinen.has(ad):
		cins = bilinen[ad]["cins"]
		kilik = bilinen[ad]["kilik"]
	else:
		cins = "k" if Sakin.kadin_mi(ad) else "e"
	seed(hash("portre|" + ad))     # ten, saç ve (bilinmiyorsa) kılık ada bağlı
	var n: Node3D = Sakin.olustur(cins)
	_kok.add_child(n)
	if kilik.is_empty():
		kilik = Stil.kadin_kilik("") if cins == "k" else Stil.kilik("")
	kilik = kilik.duplicate()
	kilik["boy"] = 1.0
	n.giydir(kilik)
	if ben:
		Kiyafet.uygula(n._model, o.giysi)
	randomize()
	n.set_process(false)
	var ap: AnimationPlayer = n._ap
	ap.play("Idle")
	ap.seek(0.4, true)
	ap.pause()
	n.rotation.y = deg_to_rad(-12.0)   # hafif üç çeyrek
	return cins
