extends Node3D
# Animasyonlu karakter modeli (glb). Modeli yükler, hedef boya ölçekler, içindeki AnimationPlayer'ı bulur,
# ek animasyon dosyalarını (assets/characters/animations/**/*.glb) aynı oynatıcıya katar ve
# "idle / yuru / kos / ..." gibi genel adlarla çağrılmasını sağlar.
#
#   var k := KarakterModel.new(); k.kur("res://assets/characters/base/adam.glb", 1.8)
#   k.hareket(hiz_m_sn)        # her karede: durma/yürüme/koşma kliplerini seçer, hıza göre oynatma hızını ayarlar
#   k.oynat("ates")            # tek seferlik/özel animasyon (alias ile bulunur), bitince hareket kliplerine döner
#
# Klip adı eşleştirme: küçük harfe çevrilip alias listesindeki parçalardan biri geçiyorsa o klip kullanılır.

const ALIAS := {
	"idle": ["stand_idle_none", "idle_none", "idle", "bekle", "stand"],
	"yuru": ["stand_walk_none", "walk_none", "walk", "yuru", "yürü"],
	"kos": ["run_none", "run", "jog", "sprint", "kos", "koş"],
	"comel": ["fullcrouch_idle_none", "crouch_idle_none", "crouch", "comel", "çömel"],
	"ates": ["fire", "shoot", "ates", "ateş"],
	"vurul": ["hit", "hurt", "vurul"],
	"ol": ["death", "die", "dead"],
	"konus": ["talk", "speak", "konus", "konuş"],
	"selam": ["wave", "greet", "selam"],
	"otur": ["sit", "otur"],
}
const DONGU := ["idle", "yuru", "kos", "comel", "konus", "otur"]   # sürekli döngü klipleri
const KOK_YOL := "BC_GR/Skeleton3D:DEF-spine"
const ROOT_EKSEN := Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))   # kemik yereli (Y ileri, Z yukarı) -> model (-Z ileri, Y yukarı)
const ANIM_KLASOR := "res://assets/characters/animations/"
const YURU_HIZ := 1.3        # yürüme klibinin doğal yer hızı (m/s); klibi buna göre hızlandırır/yavaşlatır
const KOS_HIZ := 2.75
const DUR_ESIK := 0.15
const KOS_ESIK := 3.0

var oynatici: AnimationPlayer
var model: Node3D
var kok_hareketi := false     # true: konumu animasyon sürer (kok_delta); kur'dan ÖNCE ayarla
var silahli := false          # true: varsa "_shotgun" kliplerini (silah tutan duruşlar) tercih et
var yuz_donus := PI           # BaseCharacter +Z'ye bakıyor; oyun -Z ileri kabul eder
var _klip := {}               # genel ad -> gerçek klip adı
var _ozel := ""               # oynayan özel (tek seferlik) klip
var _simdi := ""
var _silah: Node3D

# Modeli yükler. boy: metre cinsinden hedef boy (0 = ölçekleme). Başarılıysa true.
func kur(yol: String, boy: float = 1.8, ek_klasor: bool = true) -> bool:
	var ps := load(yol) as PackedScene
	if ps == null:
		return false
	model = ps.instantiate()
	add_child(model)
	if boy > 0.0:
		var kafa := model.find_child("Vucut_Kafa", true, false) as MeshInstance3D
		var goz := _goz_yuksekligi(model)
		if kafa != null:   # low-poly karakter: göz kemiği yok, boy başın tepesinden (şapka hariç)
			model.scale = Vector3.ONE * (boy / kafa.get_aabb().end.y)
		elif goz > 0.01:   # iskeletten ölç: gizli silah mesh'leri kutuyu bozuyordu (karakter büyük ve havada çıkıyordu)
			model.scale = Vector3.ONE * (boy / (goz * 1.07))
		else:
			var a: Variant = _kutu(model, Transform3D.IDENTITY)
			if a != null and (a as AABB).size.y > 0.01:
				model.scale = Vector3.ONE * (boy / (a as AABB).size.y)
				model.position.y = -(a as AABB).position.y * model.scale.y
	model.rotation.y = yuz_donus
	oynatici = _bul_oynatici(model)
	if oynatici == null:
		oynatici = AnimationPlayer.new()
		model.add_child(oynatici)
		oynatici.root_node = oynatici.get_path_to(model)
	if ek_klasor:
		_ek_animasyonlar(ps)
	if kok_hareketi:
		oynatici.root_motion_track = NodePath(KOK_YOL)
		oynatici.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	else:
		_kok_hareketi_sil()
	_esle()
	_silah = model.find_child("WP_*", true, false)
	preload("res://scripts/core/kiyafet.gd").uygula(model, {})   # varsayılan kıyafet
	return true

# En yüksek kemiğin (göz) ayak tabanından yüksekliği, model biriminde; iskelet yoksa 0.
func _goz_yuksekligi(kok: Node) -> float:
	var l := kok.find_children("*", "Skeleton3D", true, false)
	if l.is_empty():
		return 0.0
	var sk: Skeleton3D = l[0]
	var xf := Transform3D.IDENTITY
	var q: Node = sk
	while q != null and q != kok:
		if q is Node3D:
			xf = (q as Node3D).transform * xf
		q = q.get_parent()
	var en := 0.0
	for i in sk.get_bone_count():
		en = maxf(en, (xf * sk.get_bone_global_rest(i)).origin.y)
	return en

func _kutu(n: Node, xf: Transform3D) -> Variant:
	var sonuc: Variant = null
	if n is Node3D:
		xf = xf * (n as Node3D).transform
	if n is MeshInstance3D:
		sonuc = xf * (n as MeshInstance3D).get_aabb()
	for c in n.get_children():
		var b: Variant = _kutu(c, xf)
		if b != null:
			sonuc = b if sonuc == null else (sonuc as AABB).merge(b as AABB)
	return sonuc

func _bul_oynatici(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _bul_oynatici(c)
		if r != null:
			return r
	return null

# Ayrı animasyon dosyalarındaki klipleri ana oynatıcıya katar (aynı iskelet/kemik adları varsayılır).
func _ek_animasyonlar(model_ps: PackedScene) -> void:
	var lib: AnimationLibrary = oynatici.get_animation_library("") if oynatici.has_animation_library("") else null
	if lib == null:
		lib = AnimationLibrary.new()
		oynatici.add_animation_library("", lib)
	for dosya in _glb_ara(ANIM_KLASOR):
		var ps := load(dosya) as PackedScene
		if ps == null or ps == model_ps:
			continue
		var kok: Node = ps.instantiate()
		var ap := _bul_oynatici(kok)
		if ap != null:
			for ad in ap.get_animation_list():
				var yeni: String = ad if not lib.has_animation(ad) else dosya.get_file().get_basename() + "_" + ad
				if not lib.has_animation(yeni):
					lib.add_animation(yeni, ap.get_animation(ad).duplicate())
		kok.free()

func _glb_ara(klasor: String) -> Array:
	var cikti: Array = []
	for f in ResourceLoader.list_directory(klasor):   # dışa aktarılan oyunda da asıl adları verir
		if f.ends_with("/"):
			cikti.append_array(_glb_ara(klasor + f))
		elif f.ends_with(".glb") or f.ends_with(".fbx"):
			cikti.append(klasor + f)
	return cikti

func _esle() -> void:
	_klip.clear()
	var adlar: Array = []
	for ad in oynatici.get_animation_list():
		if ad != "RESET":
			adlar.append(ad)
	for genel in ALIAS:
		for p in ALIAS[genel]:      # alias sırası = öncelik
			for ad in adlar:
				if String(ad).to_lower().contains(p) and not (genel != "ates" and String(ad).to_lower().contains("aim")):
					_klip[genel] = ad
					break
			if _klip.has(genel):
				break
		if silahli and _klip.has(genel):
			var s: String = String(_klip[genel]).replace("_None", "_Shotgun")
			if oynatici.has_animation(s):
				_klip[genel] = s
		if _klip.has(genel) and DONGU.has(genel):
			oynatici.get_animation(_klip[genel]).loop_mode = Animation.LOOP_LINEAR

# Klipler gövdeyi (DEF-spine) ileri doğru kaydırıyor (root motion); oyun konumu kendisi yönettiği için kayma bileşenini sabitler.
func _kok_hareketi_sil() -> void:
	var eski := oynatici.get_animation_library("")
	var lib := AnimationLibrary.new()   # içe aktarılan kütüphane ve klipler örnekler arasında ORTAK: kopyasını değiştir
	for ad in eski.get_animation_list():
		lib.add_animation(ad, eski.get_animation(ad).duplicate())
	oynatici.remove_animation_library("")
	oynatici.add_animation_library("", lib)
	for ad in oynatici.get_animation_list():
		var a: Animation = oynatici.get_animation(ad)
		for i in a.get_track_count():
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D and String(a.track_get_path(i)).ends_with("DEF-spine"):
				var k0: Vector3 = a.track_get_key_value(i, 0)
				for j in a.track_get_key_count(i):
					var v: Vector3 = a.track_get_key_value(i, j)
					a.track_set_key_value(i, j, Vector3(v.x, k0.y, v.z))

# Bu fizik karesinde animasyonun yürüttüğü yer değiştirme (dünya uzayı, model yönü dahil). Sadece kok_hareketi açıkken.
func kok_delta() -> Vector3:
	return _kok_donusum() * oynatici.get_root_motion_position()

func _kok_donusum() -> Basis:
	return model.global_transform.basis * ROOT_EKSEN

func _oyna(ad: String, karisim: float, hiz: float = 1.0) -> void:
	oynatici.play(ad, karisim, hiz)
	if _silah != null:
		_silah.visible = ad.to_lower().contains("shotgun")

func var_mi(genel: String) -> bool:
	return _klip.has(genel) or oynatici.has_animation(genel)

func _ad(genel: String) -> String:
	return _klip.get(genel, genel if oynatici.has_animation(genel) else "")

# Özel animasyon: bir kez oynar, bitince hareket kliplerine döner. false: klip yok.
func oynat(genel: String, hiz: float = 1.0, karisim: float = 0.15) -> bool:
	var ad := _ad(genel)
	if ad == "":
		return false
	_ozel = genel
	_simdi = ad
	_oyna(ad, karisim, hiz)
	return true

# Her karede çağır: yer hızına göre durma / yürüme / koşma. Özel animasyon sürerken karışmaz.
func hareket(hiz: float) -> void:
	if _ozel != "":
		if oynatici.is_playing() and oynatici.current_animation == _simdi and not DONGU.has(_ozel):
			return
		_ozel = ""
	var genel := "idle"
	var oran := 1.0
	var s := model.scale.x if kok_hareketi else 1.0   # kök hareketinde hızlar dünya birimi (model ölçeğiyle)
	if hiz > KOS_ESIK and var_mi("kos"):
		genel = "kos"
		oran = hiz / (KOS_HIZ * s)
	elif hiz > DUR_ESIK and var_mi("yuru"):
		genel = "yuru"
		oran = hiz / (YURU_HIZ * s)
	var ad := _ad(genel)
	if ad == "":
		return
	if ad != _simdi or not oynatici.is_playing():
		_simdi = ad
		_oyna(ad, 0.2)
	oynatici.speed_scale = clampf(oran, 0.5, 1.8 if var_mi("kos") else 2.2) if genel != "idle" else 1.0

# Yüzü verilen yöne (dünya, xz) çevirir; -Z ileri kabul edilir.
func bak(yon: Vector3, delta: float, hiz: float = 10.0) -> void:
	if Vector2(yon.x, yon.z).length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-yon.x, -yon.z), hiz * delta)
