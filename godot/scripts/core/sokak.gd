extends Node3D
# Ana sahne: haritayı, oyun kurallarını (oyun.gd) ve 2D arayüzü (arayuz.gd) bir araya getirir.
# Sol tık: git (binaya tıklarsan önüne gider, varınca panel açılır). Sağ tık: bina bilgisi. Boşluk: duraklat. 1/2/3: hız. B: mahalle. T: adamlar. F: defter.

var harita: Node3D
var oyun: Node
var arayuz: CanvasLayer
var oyuncu: Node3D
var gruplar: Node3D
var _oy_etiket: Label3D
var _oy_plaka: Sprite3D
var _oy_yz := ""
var kamera: Node3D
var _etiket: Label
var _fps: Label
var _ipucu: Label
var _hiz := 1.0
var _hud_kok: CanvasLayer
var takip_id := 0
var _takip_sure := 0.0
var gorus: Node3D
const Yukleme := preload("res://scripts/ui/yukleme.gd")
var _adam_gorsel := {}   # adam id -> Node3D (haritada yürüyen adam)

# Pencere arkadayken kare sayısı kısılır: fan boşuna dönmesin.
func _notification(n: int) -> void:
	if n == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Engine.max_fps = 15
	elif n == NOTIFICATION_APPLICATION_FOCUS_IN or n == NOTIFICATION_EXIT_TREE:
		Engine.max_fps = int(ProjectSettings.get_setting("application/run/max_fps", 60))

func _ready() -> void:
	for a in OS.get_cmdline_user_args():   # doğrulama: --profil=koken,aile,gecmis,yas,ad (menüyü atlar)
		if a.begins_with("--profil="):
			var q := a.substr(9).split(",")
			var pr := {"ad": q[4] if q.size() > 4 else "Test Adam", "yas": int(q[3]) if q.size() > 3 else 30,
				"cins": q[5] if q.size() > 5 else "e", "koken": q[0], "aile": q[1] if q.size() > 1 else "marchetti", "gecmis": q[2] if q.size() > 2 else "yok"}
			load("res://scripts/core/profil.gd").aktif = pr
	_cevre()
	Yukleme.nefes(0.05)
	harita = load("res://scenes/city/harita.tscn").instantiate()
	add_child(harita)
	Yukleme.nefes(0.45)
	oyun = load("res://scripts/core/oyun.gd").new()
	oyun.name = "Oyun"
	add_child(oyun)
	oyun.kur(harita)
	harita.meydan.oyun = oyun
	oyuncu = Node3D.new()
	oyuncu.set_script(load("res://scripts/characters/harita_oyuncu.gd"))
	oyuncu.harita = harita
	oyuncu.oyun = oyun
	add_child(oyuncu)
	oyuncu.global_position = oyun.baslangic_noktasi()   # köken ve eve göre
	Yukleme.nefes(0.52)
	harita._bilesen_kur()   # yol bulma ön hazırlığı (ilk tıkta takılmasın)
	load("res://scripts/ui/kagit_gorsel.gd").onisit()   # panel görsellerini arka planda işle
	Yukleme.nefes(0.7)
	kamera = Node3D.new()
	kamera.set_script(load("res://scripts/characters/ust_kamera.gd"))
	add_child(kamera)
	kamera.hedef = oyuncu
	efekt_uygula()
	_hava_kur()
	_oy_etiket = Label3D.new()
	_oy_etiket.font_size = 40
	_oy_etiket.pixel_size = 0.0006
	_oy_etiket.fixed_size = true   # yakınlaşınca plaka ekranı kaplamasın
	_oy_etiket.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_oy_etiket.no_depth_test = true
	_oy_etiket.outline_size = 0
	_oy_etiket.font = load("res://scripts/ui/tema.gd").yazi_tipi()
	_oy_etiket.modulate = Color("1c1710")
	_oy_etiket.render_priority = 2
	_oy_etiket.position.y = 4.5
	oyuncu.add_child(_oy_etiket)
	_oy_plaka = Sprite3D.new()
	_oy_plaka.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_oy_plaka.no_depth_test = true
	_oy_plaka.shaded = false
	_oy_plaka.render_priority = 1
	_oy_plaka.pixel_size = 0.0006
	_oy_plaka.fixed_size = true
	_oy_plaka.position.y = 4.5
	oyuncu.add_child(_oy_plaka)
	Yukleme.nefes(0.73)
	gruplar = load("res://scripts/core/gruplar.gd").new()
	gruplar.name = "Gruplar"
	add_child(gruplar)
	gruplar.kur(harita, oyun, oyuncu)
	Yukleme.nefes()
	gorus = load("res://scripts/core/gorus.gd").new()
	gorus.name = "Gorus"
	add_child(gorus)
	gorus.kur(harita, oyun, self)
	Yukleme.nefes(0.76)
	var bc: Node3D = load("res://scripts/core/bolge_cizgi.gd").new()
	bc.name = "BolgeCizgi"
	add_child(bc)
	bc.kur(oyun, harita, self)
	Yukleme.nefes(0.8)
	var yy: Node3D = load("res://scripts/core/yayalar.gd").new()
	yy.name = "Yayalar"
	add_child(yy)
	yy.kur(harita, oyuncu, oyun, kamera)
	_yy = yy
	Yukleme.nefes(0.82)
	var bs: Node3D = load("res://scripts/core/bina_simge.gd").new()
	bs.name = "BinaSimge"
	add_child(bs)
	bs.kur(oyun, harita, kamera)
	_bs = bs
	gruplar.yakinlasti.connect(_karsilasti)
	gruplar.temas.connect(func(g): arayuz.karsilasma_ac(g))
	Yukleme.nefes(0.92)
	arayuz = load("res://scripts/ui/arayuz.gd").new()
	add_child(arayuz)
	arayuz.kur(oyun, self)
	Yukleme.nefes(0.96)
	var hud := CanvasLayer.new()
	_hud_kok = hud
	_fps = Label.new()
	_fps.anchor_left = 1.0
	_fps.anchor_right = 1.0
	_fps.offset_left = -110
	_fps.offset_top = 76
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps.add_theme_font_size_override("font_size", 14)
	_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_fps.add_theme_constant_override("outline_size", 6)
	_fps.modulate = Color(1, 1, 1, 0.75)
	hud.add_child(_fps)
	_etiket = Label.new()
	_etiket.position = Vector2(14, 72)
	_etiket.add_theme_font_size_override("font_size", 17)
	_etiket.add_theme_color_override("font_outline_color", Color.BLACK)
	_etiket.add_theme_constant_override("outline_size", 8)
	hud.add_child(_etiket)
	_ipucu = Label.new()
	_ipucu.position = Vector2(135, 126)
	_ipucu.add_theme_font_size_override("font_size", 16)
	_ipucu.add_theme_color_override("font_outline_color", Color.BLACK)
	_ipucu.add_theme_constant_override("outline_size", 8)
	_ipucu.modulate = Color("d6c49c")
	hud.add_child(_ipucu)
	var yardim := Label.new()
	yardim.text = "Sol tık: git/binaya gir/kovala · Sağ tık: bina-adam bilgisi · Sağ tık sürükle: döndür · Tekerlek: yakınlaş · WASD: kaydır · C: ortala · Boşluk: duraklat · V: sis aç/kapa · 1/2/3: hız · B: mahalle · T: adamlar · F: defter · R: yazıhane · H: eve git · J: işe git · O: süreli işe git · F6: kaydet · F9: yükle · F11: tam ekran"
	yardim.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	yardim.offset_left = 205
	yardim.offset_top = -26
	yardim.add_theme_font_size_override("font_size", 12)
	yardim.modulate = Color(1, 1, 1, 0.5)
	hud.add_child(yardim)
	var ev_is := Control.new()
	ev_is.set_script(load("res://scripts/ui/ev_isaret.gd"))
	ev_is.oyun = oyun
	ev_is.sokak = self
	hud.add_child(ev_is)
	add_child(hud)
	Yukleme.nefes()
	Engine.time_scale = _hiz
	var PR := load("res://scripts/core/profil.gd")
	_yeni_oyun = not PR.yukle_basta and OS.get_cmdline_user_args().is_empty()
	if PR.yukle_basta:
		PR.yukle_basta = false
		yukle(PR.yukle_slot)
		PR.yukle_slot = ""
	_hava_efekt = load("res://scripts/core/hava_efekt.gd").new()
	add_child(_hava_efekt)
	_hava_efekt.kur(oyun)
	Yukleme.bitti()
	for a in OS.get_cmdline_user_args():   # doğrulama: --hedef=x,z  --bina=ad  --hizli
		if a.begins_with("--hedef="):
			var p := a.substr(8).split(",")
			oyuncu.git(Vector3(float(p[0]), 0, float(p[1])))
		elif a.begins_with("--diyalog="):
			_diyalog_testi(a.substr(10))
		elif a == "--kayit-testi":
			oyun.adam_tut()
			kaydet()
			oyun.adam_tut()
			print("once: ", oyun.adamlar.size())
			yukle()
			print("sonra: ", oyun.adamlar.size())
			for k in 400:
				oyun._gun()
			print("olaylar tamam, defter: ", oyun.defter.size())
		elif a.begins_with("--isin="):   # doğrulama: oyuncuyu doğrudan oraya koy
			var q := a.substr(7).split(",")
			oyuncu.global_position = Vector3(float(q[0]), harita.yuk(float(q[0]), float(q[1])), float(q[1]))
		elif a.begins_with("--saat="):
			oyun.t = float(a.substr(7)) * 60.0
		elif a == "--sinema":
			giris_sahnesi.call_deferred()
		elif a == "--ozet":
			arayuz.ozet_ac.call_deferred()
		elif a.begins_with("--hava="):
			oyun.hava_zorla = a.substr(7)
			_orttu_g = 0.9
			_yog_g = 1.0
			_hava_efekt.kar = 0.8 if oyun.hava_zorla == "kar" else 0.0
			_hava_efekt.islak = 0.8 if oyun.hava_zorla == "yagmur" else 0.0
		elif a.begins_with("--bolge="):   # doğrulama: mahalle merkezine koy
			oyuncu.global_position = harita.merkez(a.substr(8))
		elif a.begins_with("--mesafe="):
			kamera.mesafe = float(a.substr(9))
		elif a == "--sissiz":
			gorus.acik = false
			gorus.guncelle()
			gorus._gorunurluk()
		elif a == "--is-testi":
			var bi := -1
			for k in oyun.isy:
				if not oyun.isy[k]["sahip"]:
					bi = k
					break
			print("is: ", oyun.harita.yerler[bi]["ad"], " ucret ", oyun.ucret(bi), " temiz once ", oyun.temiz)
			print("calis: ", oyun.calis(bi))
			for k in 500:
				oyun.t += 1
				if oyun.t % 60 == 0:
					oyun._saat()
			print("temiz sonra ", oyun.temiz, " vardiya ", oyun.vardiya)
			for k in 10:
				oyun._gun()
			oyun._ay()
			print("ay sonu temiz ", oyun.temiz, " borc ", oyun.kira_borc, " ev ", oyun.harita.yerler[oyun._ev]["ad"], " konum ", oyuncu.global_position)
		elif a == "--arac-testi":
			oyun.temiz = 5000.0
			print(oyun.arac_k.al("ford")["msg"], " hiz x", oyun.arac_k.hiz_carpan())
			oyun.arac_k.adim(300.0)
			print("yakit ", oyun.arac["yakit"])
			print(oyun.arac_k.benzin_al()["msg"])
			arayuz.garaj_ac()
		elif a == "--meslek-testi":
			var K: RefCounted = oyun.meslek
			print("kabul taksi southside: ", K.kabul("taksi", "southside"))
			print(K.is_gir("taksi", "southside")["msg"])
			for i in 30:
				oyun.meslek.gun()
			print("beceri ", oyun.mes["beceri"]["taksi"], " yurume x", K.yurume_carpan())
			oyun.temiz = 5000.0
			print(K.isletme_al("taksi")["msg"], " x", K.yurume_carpan(), " gelir ", K.isletme_gelir("taksi"))
			oyun.temiz = 0.0
			for i in 3:
				oyun.borc_k.ay()
			print("borc ", oyun.borc, " son=", oyun.son)
			oyun.son = {}
			oyun.temiz = 2000.0
			oyun.temiz = 3000.0
			oyun.kirli = 2000.0
			oyun.yasal(1000.0)
			print("plan ", oyun.aklama_k.plan(), " camasir ", oyun.aklama_k.camasir_al()["ok"])
			oyun.akl["yuzde"] = 150
			oyun.aklama_k.ay()
			print("akl ", oyun.akl, " temiz ", oyun.temiz, " kirli ", oyun.kirli)
			arayuz.meslek_ac()
		elif a == "--polis-testi":
			oyun.kirli = 3000.0
			oyun.temiz = 1000.0
			oyun.adam_tut()
			print("adamlar ", oyun.adamlar.size())
			print(oyun.polis.kur()["msg"], oyun.polis.hacim_ayarla(60)["ok"])
			for i in 40:
				oyun.polis.gun()
				if oyun.arama >= 75:
					break
			print("gun ", oyun.t, " arama ", oyun.arama, " pol ", oyun.pol)
			oyun.arama = 80.0
			oyun.polis.gun()
			print("baskin planli ", oyun.pol["baskin"], " t ", oyun.t)
			oyun.t += 4 * 1440
			oyun.polis.gun()
			print("baskin sonrasi arama ", oyun.arama, " kurulu ", oyun.pol["kurulu"])
			print(oyun.polis.rusvet(300.0)["msg"])
			arayuz.polis_ac()
		elif a == "--ticari-testi":
			_ticari_testi()
		elif a == "--yoltest":
			harita.yaya_test(60)
			get_tree().quit()
		elif a.begins_with("--ekran="):
			_ekran_cek(a.substr(8))
		elif a == "--kart-testi":
			var kk: RefCounted = oyun.kart_k
			for id in kk.KARTLAR:
				if kk.KARTLAR[id][1] == 0 and id != "yol_sec":
					continue
				kk.hazirla(id)
				var ns: int = kk.secenekler(id).size()
				for n2 in ns:
					oyun.temiz = 1000.0
					oyun.kirli = 1000.0
					oyun.arama = 50.0
					oyun.borc["ana"] = 500.0
					var rr: Dictionary = kk._coz(id, n2)
					print(id, " ", n2, " -> ", rr["metin"])
			print("yol: ", oyun.yol["puan"], " ", oyun.yol_k.ozet_satiri())
			oyun.t += 25 * 1440
			oyun.yol_k.gun()
			print("donem: ", oyun.yol["donem"], " bekleyen: ", oyun.yol["bekleyen"])
			print("KAPAN")
			OS.kill(OS.get_process_id())
		elif a == "--kisisel-testi":
			var K: RefCounted = oyun.kis_k
			print("baslangic taninma ", K.taninma(), " fark ", K.fark_edildi(), " oz ", K.oz_liste())
			oyun.bekle(60 * 30)
			print("30 saat sonra: ", oyun.kis["aclik"], " ", oyun.kis["yorgun"], " ", oyun.kis["stres"], " ", oyun.kis["sikinti"], " form ", K.form(), " acil ", K.acil())
			var diner := -1
			var bar := -1
			for i in oyun.harita.yerler.size():
				var ad: String = String(oyun.harita.yerler[i]["ad"]).to_lower()
				if diner < 0 and ad.contains("diner"):
					diner = i
				if bar < 0 and oyun.pazar_k.site_mi(i):
					bar = i
			print("diner ", diner, " eylemler ", K.eylemler(diner), " bar ", bar, " eylemler ", K.eylemler(bar))
			print(K.yap("yemek"))
			print("yemekten sonra aclik ", oyun.kis["aclik"])
			print("adaylar: ", oyun.pazar_k.liste(bar))
			oyun.kirli = 500.0
			print(oyun.pazar_k.tut(bar, 0), " ekip ", oyun.adamlar.size())
			for n in 6:
				K.yap("sohbet")
			print("oz: ", K.oz_liste(), " cevre ", K.oz("cevre"))
			oyun.uyu()
			print("uyku sonrasi yorgun ", oyun.kis["yorgun"], " saat ", oyun.saat_yazi())
			get_tree().quit()
		elif a == "--gir-testi":
			oyuncu.gir(oyun._ev)
			arayuz.bina_ac(oyun._ev)
		elif a == "--gerg-testi":
			var gk: RefCounted = oyun.gerginlik
			gk.ekle("marchetti", "obrien", 6.0, "test")
			print("savasta (esik alti): ", gk.savasta("marchetti", "obrien"))
			gk.ekle("obrien", "marchetti", 5.0, "test")
			print("savasta: ", gk.savasta("marchetti", "obrien"), " puan ", gk.gerginlik("marchetti", "obrien"))
			var ci: int = oyun.isy.keys()[0]
			oyun.vardiya = {"bina": ci, "bitis": oyun.t + 480, "ucret": 10}
			var hb: String = oyun.harita.yerler[ci]["bolge"]
			print("is bolgesi ", gk.is_bolgesi(), " hakim ", oyun.hakim_of(hb), " ev sahibi ", gk.ev_sahibi())
			oyun.t += 21 * 1440
			gk.ay()
			print("21 gun sonra savasta: ", gk.savasta("marchetti", "obrien"))
			print("guvenli (evde): ", gruplar.guvenli_mi())
		elif a == "--zafer-testi":
			var n := 0
			for k in oyun.isy:
				if n < 4:
					oyun.isy[k]["sahip"] = true
					n += 1
			oyun.temiz = 20000.0
			oyun.arama = 0.0
			oyun.zafer.ay()
			print("1. ay: ", oyun.zf, " son=", oyun.son)
			oyun.zafer.ay()
			print("2. ay: ", oyun.zf, " son=", oyun.son)
			arayuz.zafer_ac()
		elif a == "--aile-testi":
			_aile_testi()
		elif a.begins_with("--isletme-testi"):
			_isletme_testi(a.ends_with("ss"))
		elif a.begins_with("--denge="):
			var dd := a.substr(8).split(",")
			load("res://scripts/core/denge_testi.gd").calistir(oyun, dd[0], int(dd[1]), self)
			get_tree().quit()
		elif a == "--yuru-film":
			_yuru_film()
		elif a.begins_with("--savas-film="):
			Engine.set_meta("savas_film", true)
			_savas_testi(a.substr(13), true)
		elif a.begins_with("--savas-demo="):
			Engine.set_meta("savas_demo", true)
			_savas_testi(a.substr(13), false)
		elif a.begins_with("--savas="):
			_savas_testi(a.substr(8))
		elif a == "--test":
			_otomatik_test()
		elif a == "--ist-testi":
			load("res://scripts/core/ist_testi.gd").calistir(oyun, self)

func _karsilasti(g: Dictionary) -> void:
	match g["tur"]:
		"polis":
			oyun.kayit("%s yakınında (%d polis)." % [g["ad"], g["kisi"]], "warn")
		"rakip":
			oyun.kayit("%s yakınında (%d kişi)." % [g["ad"], g["kisi"]], "bad")

const KY := preload("res://scripts/core/kayitlar.gd")
var _son_oto := -1

func kaydet(slot: String = "") -> void:
	if slot == "":
		slot = KY.aktif
	var yil: int = oyun.t / 172800
	var meta := {"tarih": Time.get_datetime_string_from_system(false, true).substr(0, 16), "yil": 1920 + yil, "tip": oyun.un_k.tip()["ad"],
		"nesil": int(oyun.aile.get("nesil", 1)), "para": int(oyun.temiz), "oda": load("res://scripts/core/oda.gd").uret(oyun)}
	if not KY.yaz(KY.yol(slot), {"oyun": oyun.durum_al(), "oyuncu": oyuncu.global_position, "gorus": gorus.durum_al(), "surum": KY.SURUM, "meta": meta}):
		oyun.kayit("Kayıt yazılamadı.", "bad")
		return
	if slot != "oto":
		KY.aktif = slot
		oyun.kayit("Oyun kaydedildi (%s)." % KY.ad(slot), "good")

func yukle(slot: String = "") -> void:
	if slot == "":
		slot = KY.aktif if KY.var_mi(KY.aktif) else KY.en_yeni()
	var yol: String = KY.hangisi(slot) if slot != "" else ""
	if yol == "":
		oyun.kayit("Kayıt bulunamadı (F6 ile kaydet).", "bad")
		return
	var d: Dictionary = KY.oku(yol)
	if d.is_empty():
		oyun.kayit("Kayıt dosyası bozuk.", "bad")
		return
	if int(d.get("surum", 1)) > KY.SURUM:
		oyun.kayit("Bu kayıt oyunun daha yeni bir sürümünden. Oyunu güncelle.", "bad")
		return
	d = KY.guncelle(d)
	if d.has("yedekten"):
		oyun.kayit("Kayıt bozuktu, bir önceki yedek açıldı.", "warn")
	oyun.durum_yukle(d["oyun"])
	gruplar.hq_yenile()
	oyuncu.global_position = d["oyuncu"]
	oyuncu._yol = PackedVector3Array()
	if d.has("gorus"):
		gorus.durum_yukle(d["gorus"])
	takip_birak()
	if slot != "oto":
		KY.aktif = slot
	_son_oto = int(oyun.t / (oyun.DAY * 10))
	oyun.kayit("Kayıt yüklendi (%s)." % KY.ad(slot), "good")

# Her oyun ayında (10 gün) otomatik kayıt; kart/panel açıkken veya öldüyken yazılmaz.
func _oto_kayit() -> void:
	var ay: int = int(oyun.t / (oyun.DAY * 10))
	if _son_oto < 0:
		_son_oto = ay
		return
	if ay != _son_oto and not arayuz.modal and oyun.son.is_empty():
		_son_oto = ay
		kaydet("oto")

func takip_ver(g: Dictionary) -> void:
	takip_id = g["id"]
	gruplar.takip_id = g["id"]
	oyun.kayit("%s kovalanıyor." % g["ad"], "info")

# Binaya yürü; varınca içeri girip paneli aç.
func bina_git(i: int) -> void:
	if _kilitli_uyar(-1):
		return
	takip_birak()
	oyuncu.git(harita.kapi_nokta(i, oyuncu.global_position))
	_gir_bina = i
	_mesai_hedef = -1

var _mesai_hedef := -1   # varınca mesaisi kendiliğinden başlayacak iş yeri
var _firsat_sira := 0

# O: süreli işlerin yerine yürü (bastıkça sıradaki).
func firsata_git() -> void:
	var l: Array = oyun.firsat_k.liste().duplicate()
	if l.is_empty():
		oyun.kayit("Şu an süreli bir iş yok.", "info")
		return
	l.sort_custom(func(a, b): return a["son"] < b["son"])
	firsat_git(l[_firsat_sira % l.size()])
	_firsat_sira += 1

func firsat_git(e: Dictionary) -> void:
	var i: int = e["bina"]
	if oyuncu.iceride == i:
		arayuz.bina_ac(i)
		return
	if _kilitli_uyar(-1):
		return
	bina_git(i)   # önce binadan çık, sonra paneli kapat (yoksa kapat bulunduğun binanın paneline döner)
	arayuz.kapat()
	hiz_ayarla(_hiz)
	oyun.kayit("%s için yola çıktın (%s, yol ~%s)." % [oyun.firsat_k.ad(e), harita.yerler[i]["ad"], _yol_suresi(harita.yerler[i]["pos"])], "info")

# İş yerine yürü (J). Mesai saatinde yola çıktıysan varınca mesai başlar; zaten içerideysen hemen.
func ise_git() -> Dictionary:
	var I: Dictionary = oyun.mes["is"]
	if I.is_empty() or int(I.get("bina", -1)) < 0:
		return oyun.hata("Gidecek bir iş yerin yok.")
	var engel: String = oyun.meslek.mesai_engeli()
	var i: int = I["bina"]
	if oyuncu.iceride == i:
		if engel != "":
			arayuz.bina_ac(i)
			return oyun.hata(engel)
		return oyun.meslek.mesai_baslat(i)
	if _kilitli_uyar(-1):
		return oyun.tamam()
	bina_git(i)
	arayuz.kapat()
	if engel == "":
		_mesai_hedef = i
	hiz_ayarla(_hiz)
	var sonra: String = "varınca mesai başlar." if engel == "" else engel
	oyun.kayit("İş yerine gidiyorsun (%s, yol ~%s); %s" % [harita.yerler[i]["ad"], _yol_suresi(harita.yerler[i]["pos"]), sonra], "info")
	return oyun.tamam()

# Yürüyüşün oyun saatiyle yaklaşık süresi.
func _yol_suresi(hedef: Vector3) -> String:
	var y: PackedVector3Array = harita.yol_bul(oyuncu.global_position, hedef)
	var uz := 0.0
	for k in range(1, y.size()):
		uz += y[k - 1].distance_to(y[k])
	var dk: float = uz / (oyuncu.hiz * oyun.arac_k.hiz_carpan() * oyun.meslek.yurume_carpan()) * oyun.DK_SN
	return "%d dk" % int(dk) if dk < 90.0 else "%.1f saat" % (dk / 60.0)

func takip_birak() -> void:
	takip_id = 0
	gruplar.takip_id = 0

func _exit_tree() -> void:
	load("res://scripts/ui/kagit_gorsel.gd").durdur()

func modal_duraklat(ac: bool) -> void:
	if ac:
		Engine.time_scale = 0.0
	else:
		hiz_uygula()   # iç içe modallarda (diyalog + duraklat menüsü) sonuncusu kapanana dek durur

# Zaman hızının tek kaynağı: modal/menü açıksa 0, oyuncu durdurduysa 0, uyku/beklemede UYKU_HIZ, yoksa seçili hız.
var _durduruldu := false
func hedef_hiz() -> float:
	if arayuz.modal or _dur != null or _durduruldu:
		return 0.0
	if oyun.uyku_hedef >= 0:
		return UYKU_HIZ
	return _hiz

func hiz_uygula() -> void:
	if not savas_aktif:
		Engine.time_scale = hedef_hiz()

var savas_aktif := false

# 3D TPS savaşı başlat: dünya gizlenir, en yakın savaş alanı kurulur, bitince geri dönülür.
func savas_baslat(g: Dictionary, ceza: float, geri: Callable, tur_zorla: String = "", oto: bool = false) -> void:
	var veri: Dictionary = arayuz._kars.savas_verisi(g, ceza)
	if tur_zorla != "":
		veri["tur"] = tur_zorla
		veri["sahne"] = ""
	savas_aktif = true
	var onceki_kam: Camera3D = kamera.kamera()
	harita.visible = false
	oyuncu.visible = false
	gruplar.visible = false
	gruplar.set_process(false)
	arayuz.visible = false
	_hud_kok.visible = false
	Engine.time_scale = 1.0
	var s: Node3D = load("res://scripts/battle/savas.gd").new()
	add_child(s)
	s.baslat(oyun, veri, oto)
	s.bitti.connect(func(sonuc: Dictionary):
		s.queue_free()
		savas_aktif = false
		harita.visible = true
		oyuncu.visible = true
		gruplar.visible = true
		gruplar.set_process(true)
		arayuz.visible = true
		_hud_kok.visible = true
		onceki_kam.make_current()
		hiz_uygula()
		print("savas sonucu: ", sonuc)
		ruh_olay(str(sonuc.get("sonuc", "")))
		oyun.gaz_k.catisma_haber(sonuc)
		geri.call(sonuc))

var _dur: Node
var _env: Environment
var _gunes: DirectionalLight3D
var _hover_sure := 0.0
var _gh: Dictionary = {}
var _hi := -1
var _bs: Node3D   # bina simgeleri (simge tıklama + bina vurgusu)

func _duraklat_menu() -> void:
	if _dur != null:
		return
	_dur = load("res://scripts/ui/duraklat.gd").new()
	add_child(_dur)
	modal_duraklat(true)
	_dur.kur(self)
	_dur.tree_exited.connect(func():
		_dur = null
		modal_duraklat(false))

# Uyurken/beklerken/çalışırken yürünemez. Kendi bulunduğun binaya tıklamak (paneli açmak) serbest.
var _kilit_uyari_t := 0
func _kilitli_uyar(i: int) -> bool:
	if oyun.uyku_hedef < 0 and oyun.vardiya.is_empty():
		return false
	if i >= 0 and i == oyuncu.iceride:
		return false
	var simdi := Time.get_ticks_msec()
	if simdi - _kilit_uyari_t > 2500:
		_kilit_uyari_t = simdi
		var ne: String = "Uyuyorsun" if oyun.kis.get("uyuyor", false) else ("Çalışıyorsun" if not oyun.vardiya.is_empty() else "Bekliyorsun")
		oyun.kayit("%s; şimdi dışarı çıkamazsın. (Bina panelinden kesebilirsin.)" % ne, "info")
	return true

func hiz_ayarla(v: float) -> void:
	_durduruldu = v <= 0.0
	if v > 0.0:
		_hiz = v   # uyku/beklemede seçilen hız saklanır, uyku bitince geçer
	hiz_uygula()

var _yy: Node3D

func _unhandled_input(e: InputEvent) -> void:
	if arayuz.modal or savas_aktif:
		return
	if _harita_modu and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var bid := _bolge_altinda(e.position)
		if bid != "":
			arayuz.bolge_ac(bid)
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_mesai_hedef = -1   # başka yere tıklamak işe gidişi iptal eder
		var k: Camera3D = kamera.kamera()
		var o := k.project_ray_origin(e.position)
		var n := k.project_ray_normal(e.position)
		if _yy != null and _yy.gazeteci_isinla(o, n):
			arayuz.gazete_ac()
			return
		var ik: int = _bs.ikon_isinla(e.position)   # bina simgesine tıklamak binaya tıklamakla aynı
		var gt: Dictionary = gruplar.isinla(o, n) if ik < 0 else {}
		if not gt.is_empty():
			if _kilitli_uyar(-1):
				return
			_gir_bina = -1
			takip_ver(gt)   # gruba tıkla: kovala, yetişince karşılaşma diyaloğu açılır
			return
		var i: int = ik if ik >= 0 else harita.yer_isinla(o, n)
		if _kilitli_uyar(i):
			return
		takip_birak()
		if i >= 0:
			if oyuncu.iceride == i:
				arayuz.bina_ac(i)
			else:
				oyuncu.git(harita.kapi_nokta(i, oyuncu.global_position))   # binaya tıkla: önüne git, varınca içeri gir
				_gir_bina = i
		else:
			_gir_bina = -1
			var nokta = harita.arazi_isinla(o, n)
			if nokta != null:
				oyuncu.git(nokta)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		# sağ tık (sürüklemeden): binanın bilgilerini aç; sürükleme kamerayı döndürür
		if e.pressed:
			_sag_basla = e.position
		elif e.position.distance_to(_sag_basla) < 6.0:
			var k2: Camera3D = kamera.kamera()
			var ik2: int = _bs.ikon_isinla(e.position)
			var g2: Dictionary = gruplar.isinla(k2.project_ray_origin(e.position), k2.project_ray_normal(e.position)) if ik2 < 0 else {}
			if not g2.is_empty() and not g2.has("sakin"):
				arayuz.grup_ac(g2)
				return
			var i2: int = ik2 if ik2 >= 0 else harita.yer_isinla(k2.project_ray_origin(e.position), k2.project_ray_normal(e.position))
			if i2 >= 0:
				arayuz.bina_ac(i2)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE:
				_durduruldu = not _durduruldu
				hiz_uygula()
			KEY_1: hiz_ayarla(1.0)
			KEY_2: hiz_ayarla(2.0)
			KEY_3: hiz_ayarla(4.0)
			KEY_H:
				if oyun._ev >= 0 and not _kilitli_uyar(-1):
					oyuncu.git(harita.kapi_nokta(oyun._ev, oyuncu.global_position))
					_gir_bina = oyun._ev
					_mesai_hedef = -1
			KEY_O:
				firsata_git()
			KEY_J:
				var r: Dictionary = ise_git()
				if not r["ok"]:
					oyun.kayit(r["msg"], "info")
			KEY_ENTER, KEY_KP_ENTER: arayuz.hile_ac()
			KEY_B: arayuz._bolge_dugmesi()
			KEY_T: arayuz.adamlar_ac()
			KEY_F: arayuz.defter_ac()
			KEY_G: arayuz.silah_ac()
			KEY_Y: arayuz.yetenek_ac()
			KEY_R: arayuz.oda_ac()
			KEY_M: arayuz.ticaret_ac()
			KEY_V:
				gorus.acik = not gorus.acik
				gorus.guncelle()
				gorus._gorunurluk()
			KEY_K: arayuz.aile_ac()
			KEY_P: arayuz.durum_ac()
			KEY_ESCAPE:
				if oyun.uyku_hedef >= 0 or not oyun.vardiya.is_empty():
					if arayuz._sag.visible and oyun.uyku_hedef < 0:
						arayuz.kapat()   # çalışırken panel kapanır ama binadan çıkılmaz
					else:
						_duraklat_menu()
				elif arayuz._sag.visible:
					arayuz.kapat()   # başka panel → bulunduğun binanın paneli → dışarı
				elif oyuncu.iceride >= 0:
					oyuncu.cik()
				else:
					_duraklat_menu()
			KEY_F11:
				var tam := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if tam else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_F8:
				if get_tree().root.get_node_or_null("AnimGaleri") == null:
					var gl: CanvasLayer = load("res://scripts/ui/animasyon_galeri.gd").new()
					gl.name = "AnimGaleri"
					get_tree().root.add_child(gl)
			KEY_F6: kaydet()
			KEY_F9: yukle()
			KEY_F10:
				_efekt_panel_ac()

var _gir_bina := -1
var _sag_basla := Vector2.ZERO

var _harita_modu := false
var _bulut: Node3D
var _bolge_ipucu: PanelContainer
var _bolge_yazi: Label
var _bolge_hover := ""
var _bolge_yazi_t := 0.0

func harita_modu_ayarla(a: bool) -> void:
	if a == _harita_modu:
		return
	_harita_modu = a
	kamera.harita_modu_ayarla(a)
	if _bulut == null:
		_bulut = load("res://scripts/core/bulut.gd").new()
		_bulut.name = "Bulut"
		add_child(_bulut)
		var x0 := 1e9
		var x1 := -1e9
		var z0 := 1e9
		var z1 := -1e9
		for id in harita.bolgeler:
			var b: Dictionary = harita.bolgeler[id]
			x0 = minf(x0, b["x0"])
			x1 = maxf(x1, b["x1"])
			z0 = minf(z0, b["z0"])
			z1 = maxf(z1, b["z1"])
		_bulut.harita_siniri(x0, x1, z0, z1)
	_bulut.goster(a)
	if not a:
		_bolge_hover = ""
		if _bolge_ipucu != null:
			_bolge_ipucu.visible = false

func _bolge_altinda(fp: Vector2) -> String:
	var k: Camera3D = kamera.kamera()
	var nokta = harita.arazi_isinla(k.project_ray_origin(fp), k.project_ray_normal(fp))
	if nokta == null:
		return ""
	return harita.bolge_at(nokta)

func _bolge_ipucu_yaz(id: String) -> String:
	var b: Dictionary = oyun.bolge[id]
	var hk: String = oyun.ist_k.hakim_gor(id)
	var oz: Dictionary = oyun.bolge_ozet(id)
	var s: String = "%s\nHakim: %s\n" % [harita.bolgeler[id]["ad"].to_upper(), "bilinmiyor" if hk == "?" else oyun.hakim_ad(hk)]
	if oyun.ist_k.seviye(id) < 2:
		oz["diger"] = {}
	s += "Yer: %d  (dükkân %d · konut %d · boş ilan %d)\n" % [oz["toplam"], oz["esnaf"], oz["konut"], oz["ilan"]]
	var p: Array = []
	if oz["sen"] > 0:
		p.append("Senin %d" % oz["sen"])
	if oz["haraci"] > 0:
		p.append("Haraç %d" % oz["haraci"])
	for f in oz["diger"]:
		p.append("%s %d" % [oyun.FAK[f]["ad"], oz["diger"][f]])
	if oz["bagimsiz"] > 0:
		p.append("Bağımsız %d" % oz["bagimsiz"])
	if oz["sahipsiz"] > 0:
		p.append("Sahipsiz %d" % oz["sahipsiz"])
	s += " · ".join(p) + "\n"
	s += "Servet %s  Huzur %d" % ["★".repeat(b["servet"]), int(b["huzur"])]
	return s

func _harita_modu_hover() -> void:
	if _bolge_ipucu == null:
		_bolge_ipucu = PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.05, 0.035, 0.94)
		sb.border_color = Color(0.78, 0.6, 0.28)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(4)
		sb.set_content_margin_all(10)
		_bolge_ipucu.add_theme_stylebox_override("panel", sb)
		_bolge_ipucu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bolge_yazi = Label.new()
		_bolge_yazi.add_theme_font_size_override("font_size", 15)
		_bolge_yazi.add_theme_color_override("font_color", Color("e6d7b0"))
		_bolge_yazi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bolge_ipucu.add_child(_bolge_yazi)
		_hud_kok.add_child(_bolge_ipucu)
	var fp := get_viewport().get_mouse_position()
	var id := _bolge_altinda(fp)
	var bc: Node = get_node_or_null("BolgeCizgi")
	if bc != null:
		bc.hover = id
	if id == "" or fp.x > get_viewport().get_visible_rect().size.x - 520.0 and arayuz._sag.visible:
		_bolge_ipucu.visible = false
		_bolge_hover = id
		return
	if id != _bolge_hover or _bolge_yazi_t > 1.0:
		_bolge_hover = id
		_bolge_yazi_t = 0.0
		_bolge_yazi.text = _bolge_ipucu_yaz(id)
	_bolge_ipucu.visible = true
	_bolge_ipucu.position = fp + Vector2(22, 18)

const UYKU_HIZ := 24.0
const GIR_PAY := 3.0   # binaya girmek için duvara en fazla bu kadar yaklaşmak gerekir (m)
var _uyku_acik := false
var _bina_dur := false   # binadayken oyun duraklatılır (mesai sürerken hariç)

const Sinema := preload("res://scripts/ui/sinema.gd")
var _yeni_oyun := false        # menüden yeni oyun: giriş sahnesi oynar
var _sahip := {}               # mahalle id -> senin mi (ele geçirme sahnesi için)
var _olay_say := 0.0

# Giriş sahnesi, mahalle ele geçirme sahnesi ve sabah gün özeti. Başka pencere açıkken bekler.
func _sahne_kontrol(delta: float) -> void:
	_olay_say -= delta
	if _olay_say > 0.0 or arayuz.modal or savas_aktif or Yukleme.aktif != null or not oyun.son.is_empty():
		return
	_olay_say = 0.5
	if _yeni_oyun:
		_yeni_oyun = false
		giris_sahnesi()
		return
	for id in oyun.bolge:
		var benim: bool = oyun.hakim_of(id) == "oyuncu"
		var yeni: bool = benim and _sahip.has(id) and not _sahip[id]
		_sahip[id] = benim
		if yeni:
			mahalle_sahnesi(id)
			return
	var g: int = oyun.t / oyun.DAY
	if not oyun.kasa_def.has("ozet_gun"):
		oyun.kasa_def["ozet_gun"] = g
	if g > int(oyun.kasa_def["ozet_gun"]) and (oyun.t % oyun.DAY) >= 7 * 60 and oyun.uyku_hedef < 0 and oyun.vardiya.is_empty():
		if oyun.kasa_def.get("ozet_kapali", false) or not OS.get_cmdline_user_args().is_empty():
			oyun.kasa_def["ozet_gun"] = g
			oyun.ozet_sifirla()
		else:
			arayuz.ozet_ac()

func giris_sahnesi() -> void:
	var bas: Vector3 = oyuncu.global_position
	var ev: Vector3 = harita.yerler[oyun._ev]["pos"] if oyun._ev >= 0 else bas
	Sinema.oynat(self, [
		{"poz": harita.merkez("downtown"), "mesafe": 230.0, "yaw": 0.6, "pitch": -0.55, "sure": 5.0, "yazi": "Chicago, %s. Şehir kimsenin değil — ya da herkesin." % oyun.tarih_yazi()},
		{"poz": ev, "mesafe": 55.0, "yaw": -0.5, "pitch": -0.7, "sure": 5.0, "yazi": "Dedenden kalan daire. Elindeki tek sağlam şey bu."},
		{"poz": bas, "mesafe": 45.0, "yaw": 0.2, "pitch": -0.8, "sure": 4.5, "yazi": "Gerisi sana kalmış."},
	])

func mahalle_sahnesi(id: String) -> void:
	var m: Vector3 = harita.merkez(id)
	var ad: String = harita.bolgeler[id]["ad"]
	Sinema.oynat(self, [
		{"poz": m, "mesafe": 200.0, "yaw": -0.4, "pitch": -0.9, "sure": 3.5, "yazi": ad},
		{"poz": m, "mesafe": 70.0, "yaw": 0.5, "pitch": -0.6, "sure": 4.5, "donme": 0.1, "yazi": "%s artık senin sözünü dinliyor." % ad},
	])

var _isik_son := 0

# Karakterden uzağı karart; ışık, ağaç ve direklerden yalnızca yakındakileri/görülenleri çiz (saniyede 3 kez).
func _isik_guncelle() -> void:
	if gorus == null or not harita.has_meta("dekor"):
		return
	var gece: float = clampf((0.8 - float(_gunes.light_energy)) / 0.55, 0.0, 1.0)
	var sinemada: bool = not kamera.sinema.is_empty()
	gorus.karanlik_ayarla(oyuncu.global_position, 0.0 if _harita_modu or sinemada else 1.0, gece)
	if harita.has_meta("bina_model"):
		harita.get_meta("bina_model").gece_ayarla(gece)
	var km: float = kamera.sinema["mesafe"] if sinemada else kamera._mes
	var yakin: float = 1.0 - 0.6 * _sis_g   # sisli havada pus yaklaşır
	var gunduz: float = 1.0 - gece          # gündüz pus çok daha uzakta başlar
	gorus.pus_ayarla(_ufuk, 0.0 if _harita_modu else 1.0, (km + 120.0 + 130.0 * gunduz) * yakin, (km + 420.0 + 380.0 * gunduz) * yakin)
	harita.get_meta("dekor").kirp(gorus.cizilir, gorus.r_oyuncu, gorus.R_DEKOR * gorus.r_oyuncu / gorus.R_OYUNCU, gece > 0.01)   # kendi içinde karelere yayılır
	var simdi := Time.get_ticks_msec()   # gerçek süre: oyun duraklasa da güncellenir
	if simdi - _isik_son < 330:
		return
	_isik_son = simdi
	if not harita.has_meta("isik_gorur"):
		harita.set_meta("isik_gorur", gorus.isik_yanar)
	if harita.has_meta("bina_model"):
		# mesafe kameranın baktığı yerden: sinematik ve kaydırılan kamera karakterden uzakta olabilir
		harita.get_meta("bina_model").guncelle(kamera.global_position, gorus.cizilir, 420.0 if sinemada else lerpf(260.0, 180.0, gece))

func _process(delta: float) -> void:
	_isik_guncelle()
	_oto_kayit()
	_sahne_kontrol(delta)
	_ruh_guncelle(delta)
	# Binadayken oyun saati ve dünya (gruplar, trafik, yayalar) durur; arayüz/fare/kamera canlı kalır.
	var uy: bool = oyun.uyku_hedef >= 0
	if uy != _uyku_acik:
		_uyku_acik = uy
		hiz_uygula()
	var bd: bool = oyuncu.iceride >= 0 and oyun.vardiya.is_empty() and not savas_aktif and not uy
	if bd != _bina_dur:
		_bina_dur = bd
		for n in [gruplar, gorus, get_node_or_null("Yayalar"), get_node("Yayalar").trafik]:
			if n != null:
				n.set_process(not bd)
	# kapıya varınca gir: binaya 3 m kala ya da yürüyüş bittiğinde (kapı noktası biraz uzakta kalabilir)
	if _gir_bina >= 0 and oyuncu.iceride < 0 and (arayuz.yakin_bina(_gir_bina, GIR_PAY) or (oyuncu.vardi() and arayuz.yakin_bina(_gir_bina))):
		oyuncu.gir(_gir_bina)
		arayuz.bina_ac(_gir_bina)
		if _gir_bina == _mesai_hedef:
			arayuz._sonuc_goster(oyun.meslek.mesai_baslat(_gir_bina, true), "Mesaiye başladın.")
		_mesai_hedef = -1
		_gir_bina = -1
	_fps.text = "%d FPS" % Engine.get_frames_per_second()
	# Hızlı oynatmada fizik adımı sayısı time_scale ile çarpılır; adım sıklığını düşürerek gerçek adım/sn'yi 60'ta tut.
	var tps := clampi(roundi(60.0 / maxf(Engine.time_scale, 1.0)), 15, 60)
	if Engine.physics_ticks_per_second != tps:
		Engine.physics_ticks_per_second = tps
	if savas_aktif:
		return
	if not _bina_dur:
		oyun.ilerle(delta)
	if oyun.uyku_hedef >= 0 and oyun.t >= oyun.uyku_hedef:
		oyun.uyku_bitir()
	if takip_id != 0:
		_takip_sure -= delta
		if _takip_sure <= 0.0:
			_takip_sure = 0.5
			var hedef := {}
			for g in gruplar.liste:
				if g["id"] == takip_id:
					hedef = g
			if hedef.is_empty():
				takip_birak()
			else:
				oyuncu.git(hedef["pos"])
	_adamlari_guncelle()
	var id: String = harita.bolge_at(oyuncu.global_position)
	_etiket.text = harita.bolgeler[id]["ad"] if id != "" else "Yollar"
	oyun.oyuncu_bolge = id
	# kalite: uzaktan bakarken SSAO ve gölge gereksiz (ve pahalı)
	_hava_guncelle(delta)
	_atmosfer()
	var uz: float = kamera.mesafe
	_env.ssao_enabled = false
	_gunes.shadow_enabled = uz < 260.0
	_gunes.directional_shadow_max_distance = clampf(uz * 2.2, 120.0, 400.0)
	# fare altındakini bulmak (1000 bina üstünde ışın testi) her karede değil, kısa aralıkla
	_hover_sure -= delta / Engine.time_scale if Engine.time_scale > 0.0 else 0.03   # duraklatılmışken de gerçek zamanla
	if _hover_sure <= 0.0:
		_hover_sure = 0.08
		var k: Camera3D = kamera.kamera()
		var fp := get_viewport().get_mouse_position()
		_gh = gruplar.isinla(k.project_ray_origin(fp), k.project_ray_normal(fp))
		_hi = harita.yer_isinla(k.project_ray_origin(fp), k.project_ray_normal(fp))
	var gh: Dictionary = _gh
	var i: int = _hi
	if _bs.hover_i >= 0:
		i = _bs.hover_i   # fare bir simgenin üstündeyse o bina
		gh = {}
	if _harita_modu:
		_bolge_yazi_t += delta
		_harita_modu_hover()
		_hi = -1
		_gh = {}
		gh = {}
		i = -1
	if get_viewport().gui_get_hovered_control() != null:   # fare bir panelin/düğmenin üstünde: arkadaki bina/grup sayılmaz
		gh = {}
		i = -1
	# tıklanabilir şeyin üstünde: bina hattı + el imleci
	var tikla_i: int = -1 if (arayuz.modal or savas_aktif) else (i if gh.is_empty() else -1)
	_bs.vurgula(tikla_i)
	_bs.dis_i = tikla_i
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if (tikla_i >= 0 or (not gh.is_empty() and not arayuz.modal)) else Input.CURSOR_ARROW)
	_oy_etiket.visible = oyuncu.iceride < 0
	oyun.ic_mekan = oyuncu.iceride
	oyun.oyuncu_pos = oyun.harita.yerler[oyuncu.iceride]["pos"] if oyuncu.iceride >= 0 else oyuncu.global_position
	if oyun.ic_mekan >= 0 and oyun.isy.has(oyun.ic_mekan):
		oyun.isl.ugra(oyun.ic_mekan)
	var yz := "%s · %d kişi" % [oyun.profil.get("ad", "Sen"), 1 + oyun.bos_adamlar().size()]
	if yz != _oy_yz:
		_oy_yz = yz
		_oy_etiket.text = yz
		var w: float = load("res://scripts/ui/tema.gd").yazi_tipi().get_string_size(yz, HORIZONTAL_ALIGNMENT_LEFT, -1, _oy_etiket.font_size).x
		_oy_plaka.texture = load("res://scripts/core/gruplar.gd")._plaka_tex(int(w) + 40, int(_oy_etiket.font_size * 1.55), Color("c9a14a"))
	oyuncu.kilitli = not oyun.vardiya.is_empty() or oyun.uyku_hedef >= 0   # çalışırken/uyurken/beklerken yürüyemezsin
	if not gh.is_empty():
		_ipucu.text = "%s — %s" % [gruplar.etiket_yazi(gh), gh["durum"]]
	elif i >= 0:
		var y: Dictionary = harita.yerler[i]
		_ipucu.text = "%s  (%s)" % [y["ad"], harita.bolgeler[y["bolge"]]["ad"]]
		if oyun.isy.has(i) and oyun.isy[i].get("bos", false):
			_ipucu.text += "  — " + ("SATILIK EV" if oyun.isy[i]["tur"] == "konut" else ("DEVREN SATILIK İŞ YERİ" if oyun.isy[i].get("devren", false) else "KİRALIK / SATILIK"))
	else:
		_ipucu.text = ""

# Görevdeki adamlar haritada yürür (yol_bul ile bulunan yoldan).
func _adamlari_guncelle() -> void:
	var canlilar := {}
	for g in oyun.gorevler:
		if g["gorev"] == "tutuklu":
			continue
		var aid: int = g["adam"]
		canlilar[aid] = true
		if not _adam_gorsel.has(aid):
			_adam_gorsel[aid] = _adam_olustur(oyun.adam_bul(aid).get("ad", "?"))
		var yol: PackedVector3Array = g["yolu"]
		var f := clampf(float(oyun.t - g["basla"]) / maxf(1.0, g["yol"]), 0.0, 1.0)
		(_adam_gorsel[aid] as Node3D).global_position = _yol_noktasi(yol, f)
	for aid in _adam_gorsel.keys():
		if not canlilar.has(aid):
			(_adam_gorsel[aid] as Node3D).queue_free()
			_adam_gorsel.erase(aid)

func _yol_noktasi(yol: PackedVector3Array, f: float) -> Vector3:
	if yol.size() == 0:
		return Vector3.ZERO
	var toplam := 0.0
	for k in range(1, yol.size()):
		toplam += yol[k - 1].distance_to(yol[k])
	var kalan := toplam * f
	for k in range(1, yol.size()):
		var d := yol[k - 1].distance_to(yol[k])
		if kalan <= d and d > 0.0:
			return yol[k - 1].lerp(yol[k], kalan / d)
		kalan -= d
	return yol[yol.size() - 1]

func _adam_olustur(ad: String) -> Node3D:
	var n := Node3D.new()
	var m: Node3D = load("res://scripts/characters/sakin.gd").olustur()
	n.add_child(m)
	m.yone_don = true
	m.giydir({"sapka": "fotr", "sapka_renk": "141c30", "ceket": "2c4478", "gomlek": "d6d0c0", "pantolon": "1a2445"})
	var l := Label3D.new()
	l.text = ad
	l.font_size = 36
	l.pixel_size = 0.02
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 10
	l.modulate = Color(0.6, 0.8, 1.0)
	l.position.y = 3.0
	n.add_child(l)
	add_child(n)
	return n

# Komut satırı doğrulaması: adam tut, haraç bağla, hızlı ilerlet, sonucu yazdır.
func _otomatik_test() -> void:
	print("TEST başladı")
	print(oyun.adam_tut())
	var hedef := -1
	for i in harita.yerler.size():
		if harita.yerler[i]["bolge"] == "southside" and oyun.isy.has(i):
			hedef = i
			break
	print("hedef: ", harita.yerler[hedef]["ad"])
	print(oyun.gorev_ver(hedef, "haraclan"))
	arayuz.bina_ac(hedef)
	Engine.time_scale = 4.0
	_hiz = 4.0

# Doğrulama: verilen türden bir grubu yanına getirir, diyaloğu açar ve tüm seçenekleri dener.
# Video: oyuncu haritada üç farklı binaya sırayla yürür, sonra kapanır.
func _yuru_film() -> void:
	await get_tree().create_timer(2.0).timeout
	for i in 3:
		var aday: Array = []
		for k in harita.yerler.size():
			var m: Vector3 = harita.yerler[k]["aabb"].get_center()
			var d := Vector2(m.x - oyuncu.global_position.x, m.z - oyuncu.global_position.z).length()
			if d > 90.0 and d < 200.0:
				aday.append(k)
		if aday.is_empty():
			break
		var kk: int = aday[randi() % aday.size()]
		oyuncu.git(harita.kapi_nokta(kk, oyuncu.global_position))
		var t := 0.0
		while t < 25.0 and oyuncu._yol.size() > 0:
			await get_tree().process_frame
			t += get_process_delta_time()
		await get_tree().create_timer(1.5).timeout
	get_tree().quit()

func _savas_testi(tur: String, oto: bool = true) -> void:
	oyun.adam_tut()
	oyun.adam_tut()
	var g: Dictionary = {}
	for x in gruplar.liste:
		if x["tur"] == "rakip":
			g = x
			break
	g["kisi"] = 5
	await get_tree().process_frame
	savas_baslat(g, 1.0, func(s): print("TEST sonuc: ", s), tur, oto)

func _ticari_testi() -> void:
	oyun.temiz = 50000.0
	oyun.kirli = 20000.0
	var bul := func(tur: String) -> int:
		for k in oyun.isy:
			var r: Dictionary = oyun.isy[k]
			if r["tur"] == tur and not r["sahip"] and not r.get("bos", false):
				return k
		return -1
	var e: int = bul.call("eglence")
	var s: int = bul.call("esnaf")
	var d: int = bul.call("depo")
	for k in [e, s, d]:
		if k < 0:
			continue
		oyun.isy[k]["sahip"] = true
		oyun.isy[k]["haracli"] = false
		oyun.isl.baslat(k)
	print("yasak ", oyun.kc_k.yasak(), " once ", oyun.kc_k.yasak_once(), " tarih ", oyun.tarih())
	print("deger e ", oyun.eml_k.deger(e), " bina ", oyun.eml_k.bina_degeri(e), " is ", oyun.eml_k.is_degeri(e))
	var ad: Array = oyun.isl.adaylar(e)
	print("aday sayisi ", ad.size(), " ilk ", ad[0] if ad.size() > 0 else {})
	for k in 3:
		print("ise al: ", oyun.isl.ise_al(e, 0)["msg"])
	print("personel ", oyun.isy[e]["personel"].size(), " max ", oyun.isl.personel_max(e), " bordro ", oyun.isl.bordro(e))
	print("kur kumar: ", oyun.kc_k.kur(e, "kumar")["msg"])
	print("kur depo: ", oyun.kc_k.kur(d, "kacak_depo")["msg"])
	var ka: Array = oyun.eml_k.kiraci_adaylari(s)
	print("kiraci adaylari ", ka.size(), " -> ", oyun.eml_k.kiraya_ver(s, 0)["msg"])
	print("ipotek: ", oyun.eml_k.ipotek_al(d)["msg"])
	print("tadilat: ", oyun.eml_k.tadilat(e)["msg"])
	for g in 45:
		oyun.t += oyun.DAY
		oyun._gun()
		if g % 10 == 9:
			oyun._ay()
		for p in oyun.isy[e].get("personel", []):
			if not p.get("talep", {}).is_empty():
				var sc: Array = oyun.isl.talep_secenekleri(p)
				print("talep ", p["ad"], ": ", oyun.isl.talep_metin(p), " secenek ", sc)
				print("  -> ", oyun.isl.talep_cevap(e, p["pid"], sc[0][0])["msg"])
	print("gizli e ", oyun.isy[e].get("gizli", {}))
	print("kc ", oyun.kc)
	print("eml endeks ", oyun.eml["endeks"])
	print("kiraci ", oyun.isy[s].get("kiraci", {}))
	print("portfoy ", oyun.eml_k.portfoy())
	for p in oyun.isy[e].get("personel", []):
		print("  ", p["ad"], " ", p["rol"], " moral ", p["moral"], " sad ", p["sadakat"], " oz ", p["oz"], " maas ", p["maas"])
	print("satis: ", oyun.eml_k.sat(d)["msg"])
	print("temiz ", oyun.temiz, " kirli ", oyun.kirli)
	kaydet()
	yukle()
	print("kayit sonrasi kc ", oyun.kc.has("stok"), " eml ", oyun.eml.has("endeks"))
	get_tree().quit()

func _diyalog_testi(tur: String) -> void:
	for g in gruplar.liste:
		if g["tur"] == tur:
			g["pos"] = oyuncu.global_position + Vector3(4, 0, 0)
			if tur == "rakip":
				g["mod"] = "kovala"
			elif tur == "polis":
				oyun.arama = 50.0
			print("DIYALOG ", tur, " ", g["ad"])
			var kars: RefCounted = load("res://scripts/core/karsilasma.gd").new(oyun, gruplar)
			for sec in kars.secenekler(g):
				var kopya: Dictionary = g.duplicate()
				print("  ", sec["id"], " -> ", kars.uygula(kopya, sec["id"])["metin"])
			arayuz.karsilasma_ac(g)
			return

const GOKYUZU_SHADER := """
shader_type sky;
uniform vec3 ust : source_color = vec3(0.3, 0.5, 0.8);
uniform vec3 ufuk : source_color = vec3(0.8, 0.85, 0.9);
uniform vec3 bulut : source_color = vec3(1.0);
uniform float orttu = 0.4;
uniform float koyu = 0.0;
uniform vec2 kayma = vec2(0.0);
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y); }
float fbm(vec2 p){ float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++) { v += a * n(p); p = p * 2.03 + vec2(7.1, 3.3); a *= 0.5; } return v; }
void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	vec3 col = mix(ufuk, ust, smoothstep(0.0, 0.55, y));
	if (y < 0.0) col = mix(ufuk, ufuk * 0.45, clamp(-y * 3.0, 0.0, 1.0));
	if (y > 0.0) {
		vec2 uv = d.xz / (y + 0.22) * 1.3 + kayma;
		float c = fbm(uv);
		float esik = 1.0 - orttu;
		float m = smoothstep(esik - 0.05, esik + 0.28, c);
		m *= smoothstep(0.0, 0.16, y);
		vec3 bc = bulut * (1.0 - koyu * 0.6);
		float alt = smoothstep(esik, esik + 0.4, c);
		bc = mix(bc, bc * 0.62, alt * (0.35 + koyu * 0.5));
		col = mix(col, bc, m * 0.92);
	}
	COLOR = col;
}
""";

var _hava_yag: GPUParticles3D
var _hava_tur := ""
var _bulut_x := 0.0
var _orttu_g := 0.4
var _yog_g := 0.0
var _sis_g := 0.0
var _ufuk := Color(0.7, 0.72, 0.75)
var _hava_efekt: Node

func _hava_kur() -> void:
	_hava_yag = GPUParticles3D.new()
	_hava_yag.amount = 4000
	_hava_yag.lifetime = 1.3
	_hava_yag.visibility_aabb = AABB(Vector3(-120, -80, -120), Vector3(240, 160, 240))
	_hava_yag.local_coords = false
	_hava_yag.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(70, 1, 70)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 55.0
	pm.initial_velocity_max = 70.0
	pm.gravity = Vector3.ZERO
	_hava_yag.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 1.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.82, 0.95, 0.5)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = mat
	_hava_yag.draw_pass_1 = q
	kamera.add_child(_hava_yag)
	_hava_yag.top_level = true

func _hava_guncelle(dt: float) -> void:
	var hv: Dictionary = oyun.hava()
	_orttu_g = lerpf(_orttu_g, float(hv["orttu"]), 1.0 - exp(-0.4 * dt))
	_yog_g = lerpf(_yog_g, float(hv["yog"]), 1.0 - exp(-0.6 * dt))
	_bulut_x += dt * 0.004
	var sky: ShaderMaterial = _env.sky.sky_material
	sky.set_shader_parameter("orttu", _orttu_g)
	sky.set_shader_parameter("koyu", clampf(_orttu_g - 0.4, 0.0, 1.0) * (1.0 if hv["tur"] != "bulutlu" else 0.5) + _yog_g * 0.3)
	sky.set_shader_parameter("kayma", Vector2(_bulut_x, _bulut_x * 0.3))
	var tur: String = hv["tur"]
	var yagiyor: bool = (tur == "yagmur" or tur == "kar") and _yog_g > 0.05
	if _hava_yag != null:
		if tur != _hava_tur:
			_hava_tur = tur
			var pm: ParticleProcessMaterial = _hava_yag.process_material
			var q: QuadMesh = _hava_yag.draw_pass_1
			if tur == "kar":
				pm.initial_velocity_min = 5.0
				pm.initial_velocity_max = 9.0
				pm.direction = Vector3(0.1, -1, 0.1)
				pm.spread = 25.0
				q.size = Vector2(0.28, 0.28)
				_hava_yag.lifetime = 9.0
				_hava_yag.amount = 5000
			else:
				pm.initial_velocity_min = 55.0
				pm.initial_velocity_max = 70.0
				pm.direction = Vector3(0.12, -1, 0.05)
				pm.spread = 3.0
				q.size = Vector2(0.07, 1.6)
				_hava_yag.lifetime = 1.3
				_hava_yag.amount = 4000
		_hava_yag.emitting = yagiyor and kamera.mesafe < 220.0
		_hava_yag.global_position = kamera.global_position + Vector3(0, 70 if tur == "yagmur" else 60, 0)
		_hava_yag.amount_ratio = clampf(_yog_g, 0.1, 1.0)

func _cevre() -> void:
	var sky := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GOKYUZU_SHADER
	sky.shader = sh
	var s := Sky.new()
	s.radiance_size = Sky.RADIANCE_SIZE_64
	s.sky_material = sky
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = false
	env.fog_enabled = true
	env.fog_density = 0.0004
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.86   # 1.15 idi; ~%25 düşük
	env.adjustment_contrast = 1.08
	_env = env
	_efekt_yukle()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 400.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # 4 bölme sahneyi 4 kez daha çizdiriyordu
	_gunes = sun
	add_child(sun)

# Günün saatine göre gökyüzü/ışık/sis rengi: şafak turuncu, öğle soluk, akşam kızıl, gece lacivert + sıcak lamba parıltısı.
const _ANAHTAR := [
	# saat, gökyüzü üstü, ufuk, güneş rengi, güneş gücü, sis, ortam gücü
	[0.0, Color("0b1226"), Color("1b2440"), Color("6f86c8"), 0.25, Color("141c33"), 0.55],
	[5.0, Color("1c2a4a"), Color("7a5a5a"), Color("ffb070"), 0.5, Color("5a4a56"), 0.6],
	[7.0, Color("5d86b8"), Color("e6b98a"), Color("ffd2a0"), 1.0, Color("b9a58f"), 0.8],
	[12.0, Color("5f93c9"), Color("c9d6dc"), Color("fff0d8"), 1.25, Color("b7c3c8"), 0.95],
	[17.0, Color("486a99"), Color("e69a62"), Color("ffb060"), 1.0, Color("c08f6a"), 0.8],
	[19.5, Color("1e2748"), Color("a24f3c"), Color("ff7a48"), 0.5, Color("5a3a40"), 0.6],
	[21.5, Color("0b1226"), Color("1b2440"), Color("6f86c8"), 0.25, Color("141c33"), 0.55],
	[24.0, Color("0b1226"), Color("1b2440"), Color("6f86c8"), 0.25, Color("141c33"), 0.55],
]
var _atm_sure := 0.0
var _palet := 0
# F10 ile değişen renk paletleri: ad, ton, doygunluk, kontrast, güneş tonu, [gölge→ışık degrade], etki gücü
const _PALETLER := [
	["Varsayılan", Color(1, 1, 1), 0.86, 1.08, Color(1, 1, 1), [], 0.0],
	["A · Duman ve Pirinç (viski barı)", Color(1.0, 0.9, 0.75), 0.9, 1.12, Color(1.0, 0.9, 0.7),
		[Color("140c08"), Color("3b2418"), Color("8a5a30"), Color("d9b26f"), Color("f3e4be")], 0.72],
	["B · Yasak Yeşili (şişe yeşili, kan kırmızısı)", Color(0.85, 1.0, 0.9), 0.95, 1.12, Color(1.0, 0.93, 0.78),
		[Color("07140f"), Color("173a2c"), Color("3d6b4f"), Color("c9b98a"), Color("efe3c4")], 0.65],
	["C · Art Deco (petrol mavisi ve altın)", Color(0.9, 0.97, 1.0), 0.95, 1.18, Color(1.0, 0.86, 0.55),
		[Color("06090d"), Color("1b2c36"), Color("2f5d62"), Color("c8a455"), Color("f6ecd0")], 0.7],
	["D · Soluk Sepya (eski fotoğraf)", Color(1.0, 0.94, 0.84), 1.0, 1.04, Color(1.0, 0.93, 0.82),
		[Color("231a14"), Color("4d4034"), Color("8b7a66"), Color("c9baa0"), Color("eadfc6")], 0.92],
]
var _kroki: MeshInstance3D
var _efekt_panel: Node

# F10 efekt ayarları (kalıcı: user://efekt.cfg). Panel: efekt_ayar.gd
const EFEKT_VARSAYILAN := {
	"palet": 0, "palet_guc": 0.7, "doygunluk": 0.86, "kontrast": 1.08, "parlaklik": 1.0,
	"parilti": 0.8, "bloom": 0.12, "sis": 1.0, "ton": 1.0,
	"cizgi": false, "kalinlik": 1.5, "d_esik": 0.012, "r_esik": 0.18, "koyuluk": 0.92, "tane": 0.22,
	"ruh_acik": true, "ruh_elle": false,
	"r_servet": 1.0, "r_yas": 1.0, "r_stres": 1.0, "r_yenilgi": 1.0,
	"o_servet": 0.5, "o_yas": 0.2, "o_stres": 0.1, "o_yenilgi": 0.0,
}
var efekt := EFEKT_VARSAYILAN.duplicate()

func _efekt_yukle() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://efekt.cfg") == OK:
		for k in efekt:
			efekt[k] = cf.get_value("efekt", k, efekt[k])
	_palet = int(efekt["palet"])

func efekt_kaydet() -> void:
	var cf := ConfigFile.new()
	for k in efekt:
		cf.set_value("efekt", k, efekt[k])
	cf.save("user://efekt.cfg")

# Paleti seç: o paletin varsayılan doygunluk/kontrast/etki değerlerini kaydırıcılara yükler.
func _palet_sec(i: int) -> void:
	var pl: Array = _PALETLER[i]
	efekt["palet"] = i
	efekt["doygunluk"] = pl[2]
	efekt["kontrast"] = pl[3]
	efekt["palet_guc"] = pl[6]
	efekt_uygula()

func _palet_uygula(i: int) -> void:   # eski test kancası uyumu
	_palet_sec(i)

# --- Renk ruhu: kariyerin gidişatı renkleri kaydırır (servet→parlaklık, yaş→doygunluk, stres→kasvet, yenilgi→kırmızı) ---
var _ruh := {"servet": 0.5, "yas": 0.0, "stres": 0.0, "yenilgi": 0.0}   # yumuşatılmış anlık değerler
var _yenilgi_g := 0.0
var _ruh_t := -1
var _vinyet: ColorRect

func ruh_gercek() -> Dictionary:
	var net: float = oyun.un_k.net_servet()
	var servet := clampf(log(maxf(net, 1.0) / 1000.0) / log(10.0) / 3.0, 0.0, 1.0)   # 1.000$ → 0, 1.000.000$ → 1
	var yas: float = float(oyun.profil.get("yas", 30)) + float(oyun.tarih()["yil"] - 1)
	return {"servet": servet, "yas": clampf((yas - 20.0) / 60.0, 0.0, 1.0),
		"stres": clampf(float(oyun.kis.get("stres", 0.0)) / 100.0, 0.0, 1.0), "yenilgi": _yenilgi_g}

func ruh_olay(sonuc: String) -> void:
	if sonuc == "yenilgi":
		_yenilgi_g = 1.0
	elif sonuc == "zafer":
		_yenilgi_g = maxf(0.0, _yenilgi_g - 0.35)

func _ruh_guncelle(delta: float) -> void:
	if oyun == null or _env == null:
		return
	if _ruh_t >= 0 and oyun.t > _ruh_t:
		_yenilgi_g = maxf(0.0, _yenilgi_g - float(oyun.t - _ruh_t) / (14.0 * 1440.0))   # ~14 günde silinir
	_ruh_t = oyun.t
	if not bool(efekt["ruh_acik"]):
		return
	var h: Dictionary = {"servet": efekt["o_servet"], "yas": efekt["o_yas"], "stres": efekt["o_stres"],
		"yenilgi": efekt["o_yenilgi"]} if bool(efekt["ruh_elle"]) else ruh_gercek()
	var k := 1.0 - exp(-maxf(delta, 0.016) * 3.0)
	for a in _ruh:
		_ruh[a] = lerpf(float(_ruh[a]), float(h[a]), k)
	_ruh_env()

func _ruh_kirmizi() -> float:
	return float(_ruh["yenilgi"]) * float(efekt["r_yenilgi"]) if bool(efekt["ruh_acik"]) else 0.0

func _ruh_env() -> void:
	var sat: float = efekt["doygunluk"]
	var par: float = efekt["parlaklik"]
	var kon: float = efekt["kontrast"]
	_env.adjustment_saturation = sat
	_env.adjustment_brightness = par
	_env.adjustment_contrast = kon
	# Renk ruhu yalnızca ekranın kenarlarında bir vinyet: sahnenin kendisi değişmez.
	var vr := Color(0, 0, 0, 0)
	if bool(efekt["ruh_acik"]):
		var se: float = maxf(0.0, (float(_ruh["servet"]) - 0.5) * 2.0) * float(efekt["r_servet"])
		var ya: float = float(_ruh["yas"]) * float(efekt["r_yas"])
		var st: float = float(_ruh["stres"]) * float(efekt["r_stres"])
		var ye: float = float(_ruh["yenilgi"]) * float(efekt["r_yenilgi"])
		var kat: Array = [[Color(0.95, 0.74, 0.3), 0.22 * se], [Color(0.5, 0.46, 0.4), 0.3 * ya], [Color(0.03, 0.03, 0.05), 0.5 * st], [Color(0.55, 0.03, 0.03), 0.55 * ye]]
		var top := 0.0
		var rgb := Vector3.ZERO
		for q in kat:
			var c: Color = q[0]
			rgb += Vector3(c.r, c.g, c.b) * float(q[1])
			top += float(q[1])
		if top > 0.001:
			rgb /= top
			vr = Color(rgb.x, rgb.y, rgb.z, minf(0.7, top))
	var kr := vr.a
	if kr > 0.01 and _vinyet == null:
		var cl := CanvasLayer.new()
		cl.layer = 0
		add_child(cl)
		_vinyet = ColorRect.new()
		_vinyet.set_anchors_preset(Control.PRESET_FULL_RECT)
		_vinyet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;
uniform vec4 renk : source_color = vec4(0.0);
void fragment(){ vec2 d = UV - 0.5; float v = smoothstep(0.55, 0.95, length(d) * 1.3); COLOR = vec4(renk.rgb, v * renk.a); }"
		var m := ShaderMaterial.new()
		m.shader = sh
		_vinyet.material = m
		cl.add_child(_vinyet)
	if _vinyet != null:
		(_vinyet.material as ShaderMaterial).set_shader_parameter("renk", vr)

func efekt_sifirla() -> void:
	efekt = EFEKT_VARSAYILAN.duplicate()
	efekt_uygula()

func efekt_uygula() -> void:
	if _env == null:
		return
	_palet = int(efekt["palet"])
	var pl: Array = _PALETLER[_palet]
	_ruh_env()
	_env.glow_intensity = efekt["parilti"]
	_env.glow_bloom = efekt["bloom"]
	var guc: float = efekt["palet_guc"]
	_env.adjustment_color_correction = _lut_yap(_palet, guc) if (guc > 0.0 and (pl[5] as Array).size() > 1) else null
	if kamera != null:
		if _kroki == null:
			_kroki = MeshInstance3D.new()
			_kroki.set_script(load("res://scripts/core/kroki_stil.gd"))
			kamera.add_child(_kroki)
			_kroki.kur()
		_kroki.visible = bool(efekt["cizgi"])
		_kroki.ayarla(efekt)
	_atmosfer()

# Bölünmüş tonlama LUT'u: parlaklık → palet degradesi, orijinal renkle karıştırılır (kırmızı/mavi vurgular tamamen kaybolmaz).
func _lut_yap(i: int, guc: float) -> Texture3D:
	var dg: Array = _PALETLER[i][5]
	var n := 16
	var katlar: Array[Image] = []
	for bz in n:
		var im := Image.create(n, n, false, Image.FORMAT_RGB8)
		for gy in n:
			for rx in n:
				var c := Color(rx / float(n - 1), gy / float(n - 1), bz / float(n - 1))
				var l: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				var f: float = clampf(l, 0.0, 1.0) * (dg.size() - 1)
				var k0: int = mini(int(f), dg.size() - 2)
				var m: Color = (dg[k0] as Color).lerp(dg[k0 + 1], f - k0)
				im.set_pixel(rx, gy, c.lerp(m, guc))
		katlar.append(im)
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGB8, n, n, n, false, katlar)
	return t

func _efekt_panel_ac() -> void:
	if _efekt_panel == null:
		_efekt_panel = load("res://scripts/ui/efekt_ayar.gd").new()
		_efekt_panel.sokak = self
		add_child(_efekt_panel)
	_efekt_panel.degistir()

func _atmosfer() -> void:
	if oyun == null:
		return
	var h: float = fmod(float(oyun.t), float(oyun.DAY)) / 60.0
	var a: Array = _ANAHTAR[0]
	var b: Array = _ANAHTAR[1]
	for i in _ANAHTAR.size() - 1:
		if h >= _ANAHTAR[i][0] and h <= _ANAHTAR[i + 1][0]:
			a = _ANAHTAR[i]
			b = _ANAHTAR[i + 1]
			break
	var k: float = (h - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0]))
	var sky: ShaderMaterial = _env.sky.sky_material
	var ust: Color = (a[1] as Color).lerp(b[1], k)
	var ufuk: Color = (a[2] as Color).lerp(b[2], k)
	var kapali: float = clampf((_orttu_g - 0.4) / 0.5, 0.0, 1.0)   # bulutlu/yağışlı: gök gri, güneş zayıf
	var gri: Color = Color(0.5, 0.54, 0.6) * clampf(float(a[4]) * 0.6 + 0.15, 0.2, 0.9)
	var ton: Color = Color(1, 1, 1).lerp(_PALETLER[_palet][1], float(efekt["ton"]))
	var krm := 0.0   # renk ruhu artık gökyüzünü boyamaz
	ton *= Color(1.0, 1.0 - 0.35 * clampf(krm, 0.0, 1.0), 1.0 - 0.45 * clampf(krm, 0.0, 1.0))
	ust *= ton
	ufuk *= ton
	ust = ust.lerp(gri.lerp(ust, 0.25), kapali * 0.75)
	ufuk = ufuk.lerp(gri.lerp(ufuk, 0.3), kapali * 0.75)
	sky.set_shader_parameter("ust", ust)
	sky.set_shader_parameter("ufuk", ufuk)
	_ufuk = ufuk
	var gunes_g: float = lerpf(float(a[4]), float(b[4]), k)
	sky.set_shader_parameter("bulut", Color(0.25, 0.27, 0.32).lerp(Color(1.0, 0.97, 0.94), clampf(gunes_g / 1.1, 0.0, 1.0)).lerp(ufuk, 0.25))
	_gunes.light_color = ((a[3] as Color).lerp(b[3], k)) * (_PALETLER[_palet][4] as Color)
	_gunes.light_energy = gunes_g * (1.0 - 0.6 * kapali)
	_env.fog_light_color = (((a[5] as Color).lerp(b[5], k)) * ton).lerp(ufuk, kapali * 0.5)
	var hv_t: String = oyun.hava()["tur"]
	_sis_g = lerpf(_sis_g, _yog_g if hv_t == "sis" else 0.0, 0.02)
	var aydinlik: float = clampf(gunes_g / 1.1, 0.0, 1.0)   # gündüz hava daha berrak: sis uzaklaşır
	_env.fog_density = (0.0004 * (1.0 - 0.55 * aydinlik) + 0.0009 * _yog_g + 0.0055 * _sis_g) * float(efekt["sis"])
	if _hava_efekt != null:
		_gunes.light_energy += _hava_efekt.simsek
	_env.ambient_light_color = ust.lerp(ufuk, 0.5)
	_env.ambient_light_energy = lerpf(float(a[6]), float(b[6]), k)
	# gece lamba havuzları: güneş zayıfladıkça belirir
	var gece: float = clampf((0.8 - float(_gunes.light_energy)) / 0.55, 0.0, 1.0)
	if harita.has_meta("lamba_mat"):
		var lm: Array = harita.get_meta("lamba_mat")
		(lm[0] as StandardMaterial3D).albedo_color = Color(1, 1, 1, gece * 0.28)
		(lm[1] as StandardMaterial3D).albedo_color = Color(1, 1, 1, gece * 0.6)
	# güneş alçak: sabah/akşam uzun gölge
	_gunes.rotation_degrees.x = -lerpf(25.0, 60.0, clampf(float(_gunes.light_energy) / 1.25, 0.0, 1.0))

func _aile_testi() -> void:
	for f in oyun.NPC:
		print(f, ": ", oyun.aile_uyeleri(f).map(func(u): return oyun.uye_ad(u)))
	var don: Dictionary = oyun.aile_uyeleri("marchetti")[0]
	print("don oluyor: ", oyun.uye_oldu(don["uid"]))
	await get_tree().create_timer(1.0).timeout
	print("yeni: ", oyun.aile_uyeleri("marchetti").map(func(u): return oyun.uye_ad(u)))
	print("gruplar: ", gruplar.liste.filter(func(g): return g["tur"] == "rakip").map(func(g): return g["ad"]))
	arayuz.aile_ac()

func _isletme_testi(ekran: bool) -> void:
	oyun.temiz = 20000.0
	oyun.kirli = 5000.0
	for f in oyun.NPC:
		oyun.ofke[f] = 60.0
	var sec := -1
	for i in oyun.isy:
		if oyun.isy[i]["tur"] == "eglence":
			sec = i
			break
	oyun.bolge[oyun.harita.yerler[sec]["bolge"]]["inf"]["oyuncu"] = 50.0
	print("satin al: ", oyun.satin_al(sec))
	for k in 2:
		print("tut: ", oyun.isl.tut(sec, true))
	oyun.isy[sec]["personel"][0]["ajan"] = "marchetti"
	oyun.isl.muhbir_ayarla("marchetti", 2)
	oyun.isl.muhbir_ayarla("obrien", 1)
	for g in 300:
		oyun.t += oyun.DAY
		oyun._gun()
		if g % 10 == 9:
			oyun._ay()
		var r: Dictionary = oyun.isy[sec]
		if r["personel"].size() < 2:
			oyun.isl.tut(sec, true)
	print("itibar ", oyun.isy[sec]["itibar"], " gelir ", oyun.isl.gelir_yazi(sec), " temiz ", int(oyun.temiz))
	for e in oyun.defter:
		print(e["metin"])
	if ekran:
		oyun.isy[sec]["personel"][0]["supheli"] = 80
		arayuz.bina_ac(sec)

# Test: --ekran=yol.png[,ben|bina] -> 7 sn sonra oyun görüntüsünü kaydeder ve kapanır (isteğe bağlı panel açar).
func _ekran_cek(arg: String) -> void:
	var p := arg.split(",")
	await get_tree().create_timer(7.0, true, false, true).timeout
	if p.size() > 1:
		if p[1] == "ruh":
			efekt["ruh_acik"] = true
			efekt["ruh_elle"] = true
			for q in ["servet", "yas", "stres", "yenilgi"].size():
				var an: String = ["servet", "yas", "stres", "yenilgi"][q]
				efekt["o_" + an] = float(p[2 + q])
				_ruh[an] = float(p[2 + q])
			efekt_uygula()
		elif p[1] == "efekt":
			_palet_sec(int(p[2]))
			efekt["cizgi"] = true
			efekt_uygula()
			_efekt_panel_ac()
		elif p[1] == "palet":
			_palet_uygula(int(p[2]))
		elif p[1] == "harita":   # --ekran=x.png,harita[,yakin]
			arayuz.kapat()
			if p.size() > 2:   # test: oyuncunun çevresini gezilmiş say
				var o3 := oyuncu.global_position
				for z in range(-150, 151, 2):
					for x in range(-150, 151, 2):
						if x * x + z * z < 22500:
							var k: int = gorus._idx(o3 + Vector3(x, 0, z))
							if k >= 0: gorus.kesif[k] = 1
			arayuz.harita_ac()
			if p.size() > 2 and arayuz._harita_p != null:
				await get_tree().process_frame
				var hp: Control = arayuz._harita_p
				var op := oyuncu.global_position
				hp._merkez = Vector2(op.x, op.z)
				hp._zoom *= float(p[2]) if p[2].is_valid_float() else 4.0
				hp._ilk = false
				hp._yeniden()
		elif p[1] == "pazar":
			var ti := -1
			for i in oyun.isy:
				if oyun.tic_k.ticaret_dukkani(i):
					ti = i
					break
			oyun.temiz = 500.0
			oyuncu.gir(ti)
			print(oyun.tic_k.tanis_ol(ti)["msg"])
			print(oyun.tic_k.dukkandan_al(ti, 5)["msg"])
			if p.size() > 2 and p[2] == "defter":
				arayuz.ticaret_ac()
			else:
				arayuz.bina_ac(ti)
				if p.size() > 3 and p[3] == "uyari":
					arayuz._sonuc_goster(oyun.satin_al(ti), "")
				elif p.size() > 3:
					arayuz._bina_sekme = p[3]
					arayuz._yenile(true)
		elif p[1] == "isletme":   # --ekran=x.png,isletme,personel|emlak|gizli|ana|defter:piyasa
			oyun.temiz = 20000.0
			oyun.kirli = 8000.0
			var ei := -1
			for i in oyun.isy:
				if oyun.isy[i]["tur"] == "eglence" and not oyun.isy[i]["sahip"] and not oyun.isy[i].get("bos", false):
					ei = i
					break
			oyun.isy[ei]["sahip"] = true
			oyun.isy[ei]["haracli"] = false
			oyun.isl.baslat(ei)
			for k in 3:
				oyun.isl.ise_al(ei, 0)
			while oyun.kc_k.yasak_once():
				oyun.t += oyun.DAY
				oyun._gun()
			oyun.kirli = 8000.0
			oyun.kc_k.kur(ei, "speakeasy")
			for k in 12:
				oyun.t += oyun.DAY
				oyun._gun()
			oyun.kc_k.siparis("yerli", 50)
			if not oyun.isy[ei]["personel"].is_empty():
				oyun.isy[ei]["personel"][0]["talep"] = {"tur": "borc", "bitis": oyun.t + 2 * oyun.DAY}
			var hedef: String = p[2] if p.size() > 2 else "ana"
			if hedef.begins_with("defter"):
				arayuz._tic_sekme = hedef.split(":")[1]
				arayuz.ticaret_ac()
			else:
				oyuncu.gir(ei)
				arayuz.bina_ac(ei)
				arayuz._bina_sekme = hedef
				arayuz._yenile(true)
		elif p[1] == "ben":
			arayuz.ben_ac()
		elif p[1] == "oda":   # --ekran=x.png,oda,masa=yazi,koltuk=club
			for i in range(2, p.size()):
				var kv := p[i].split("=")
				oyun.oda_mob[kv[0]] = kv[1]
			oyuncu.gir(oyun._ev)
			arayuz.oda_ac()
		elif p[1] == "giysi":   # --ekran=x.png,giysi,sapka=kasket
			for i in range(2, p.size()):
				var kv := p[i].split("=")
				oyun.giysi[kv[0]] = kv[1]
			oyuncu.gir(oyun._ev)
			arayuz.giysi_ac()
		elif p[1] == "adam":
			oyun.adamlar.append({"id": 91, "ad": "Joe Moretti", "yumruk": 70, "bicak": 55, "zeka": 60, "gorev": "", "silah": "bicak", "sadakat": 75})
			arayuz.adamlar_ac()
		elif p[1] == "aile":
			oyun.miras_k.tanin_ekle(45.0)
			arayuz.aile_ac()
		elif p[1] == "adamlar":
			oyun.kirli = 3000.0
			for i in 4:
				oyun.adam_tut()
			oyun.adamlar[0]["sabika"] = 3
			oyun.adamlar[0]["gecmis"] = ["Cinayet şüphesi", "Kavga ve yaralama"]
			oyun.adamlar[1]["bag"] = "obrien"
			oyun.adamlar[1]["sabika"] = 1
			oyun.adamlar[1]["gecmis"] = ["Ufak hırsızlık"]
			oyun.adamlar[2]["muhbir"] = "polis"
			oyun.adamlar[2]["sizinti"] = 2
			oyun.adamlar[2]["ifsa"] = true
			oyun.adamlar[3]["sizinti"] = 1
			var hb := -1
			for k in oyun.isy:
				hb = k
				break
			if hb < 0:
				hb = 0
			oyun.adamlar[0]["gorev"] = "tutuklu"
			oyun.gorevler.append({"adam": oyun.adamlar[0]["id"], "hedef": -1, "gorev": "tutuklu", "basla": oyun.t, "yol": 0, "bitis": oyun.t + 3 * 1440, "yolu": PackedVector3Array()})
			oyun.adamlar[1]["gorev"] = "koru"
			oyun.gorevler.append({"adam": oyun.adamlar[1]["id"], "hedef": hb, "gorev": "koru", "basla": oyun.t, "yol": 30, "bitis": oyun.t + 70, "yolu": PackedVector3Array()})
			arayuz.adamlar_ac()
		elif p[1] == "durum":
			oyun.temiz = 4200.0
			oyun.kirli = 650.0
			oyun.arama = 35.0
			oyun.kis["aclik"] = 62.0
			oyun.kis["yorgun"] = 48.0
			oyun.kis["stres"] = 41.0
			arayuz.durum_ac()
		elif p[1] == "sureli" or p[1] == "sureli_ic" or p[1] == "kart":
			if p[1] == "kart":
				oyun.yol["bekleyen"] = "dolan"
				oyun.yol["acilis"] = oyun.t
				oyun.yol["son_cevap"] = oyun.t + oyun.DAY
				arayuz.kart_ac("dolan")
			else:
				var si: int = oyun.firsat_k.yakin_isyeri()
				oyun.isy[si]["sahip"] = true
				oyun.isy[si]["bos"] = false
				oyun.isl.baslat(si)
				oyun.isy[si]["stok"] = 22.0
				oyun.ilgi_k.talep("mafya")
				oyun.firsat_k.uret()
				oyun.firsat_k.ekle({"tip": "firsat", "tur": "mal", "bina": si, "bas": oyun.t, "son": oyun.t + 170, "olcek": 1.0})
				oyun.yol["bekleyen"] = "dolan"
				oyun.yol["ertele"] = true
				oyun.yol["acilis"] = oyun.t
				oyun.yol["son_cevap"] = oyun.t + oyun.DAY
				oyun.temiz = 400.0
				if p[1] == "sureli_ic":
					oyuncu.gir(si)
					arayuz.bina_ac(si)
		elif p[1] == "ev":
			oyuncu.gir(oyun._ev)
			arayuz.bina_ac(oyun._ev)
		elif p[1] == "dis":
			arayuz.bina_ac(oyun._ev)
		elif p[1] == "ekip":
			oyun.temiz = 2000.0
			for _q in 3:
				oyun.adam_tut()
			oyuncu.gir(97)
			arayuz.bina_ac(97)
			arayuz._is_sec = {"i": 97, "idx": 0, "ids": [oyun.adamlar[0]["id"]], "yak": "sert"}
			arayuz._yenile(true)
		elif p[1] == "bar":
			oyun.temiz = 500.0
			oyuncu.gir(97)
			arayuz.bina_ac(97)
		elif p[1] == "pie":
			for c in arayuz.get_children():
				if c.has_method("hepsini_ac"):
					c.hepsini_ac()
		elif p[1] == "harac":
			var hb := -1
			for ii in oyun.isy:
				if not oyun.isy[ii].get("bos", false) and not oyun.isy[ii]["sahip"] and oyun.TURLER[oyun.isy[ii]["tur"]]["gelir"] > 0 and oyun.erisim(oyun.harita.yerler[ii]["bolge"]):
					hb = ii
					break
			if hb >= 0:
				oyun.isy[hb]["haracli"] = true
				oyun.isy[hb]["birikim"] = 137.0
				arayuz.bina_ac(hb)
		elif p[1] == "bina":
			oyun.temiz = 500.0
			arayuz.bina_ac(97)
		elif p[1] == "meslek":
			arayuz.meslek_ac()
		elif p[1] == "polis":
			arayuz.polis_ac()
		elif p[1] == "garaj":
			arayuz.garaj_ac()
		elif p[1] == "silah":
			oyun.sil_k.ver("tommy", "ganimet", "Vito'nun Tommy'si", "Vito Marchetti'yi yendiğinin kanıtı.", 30.0, "marchetti")
			oyun.sil_k.al("pompali")
			arayuz._sil_acik = 1
			arayuz.silah_ac()
		elif p[1] == "yetenek":
			arayuz.yetenek_ac()
		elif p[1] == "kotu":
			oyun.kirli += 800.0
			oyun.kotu_k.tefeci_al(500.0)
			for i in 4:
				print(oyun.kotu_k.kumar(50.0))
			print(oyun.kotu_k.soygun())
			oyun.kotu_k.hapis(35, "Test")
			print(oyun.kotu, oyun.nuf, oyun.t)
			arayuz.nufuz_ac()
		elif p[1] == "nufuz":
			oyun.kirli += 5000.0
			oyun.temiz += 15000.0
			oyun.nuf["fed"] = 40.0
			oyun.nuf_k.rusvet_ver("polis")
			oyun.nuf_k.mal_al()
			oyun.adamlar.append({"id": 99, "ad": "Test Adam", "yumruk": 5, "bicak": 5, "zeka": 5, "gorev": "", "sadakat": 20.0})
			arayuz.nufuz_ac()
		elif p[1] == "miras2":
			oyun.kisi_k.test_hazirla()
			oyun.ol("Test")
			print(oyun.kisi_k.miras_al(int(oyun.kisi_k.cocuklar()[0]["id"])))
			arayuz.ailem_ac()
		elif p[1] == "senaryo":
			var U: RefCounted = oyun.un_k
			# 1) Baba: zengin, korkulan, sayılan
			oyun.temiz = 30000.0
			oyun.yol["puan"]["korku"] = 60.0
			oyun.un["saygi"] = 50.0
			print("BABA: ", U.tip()["ad"], " servet=", int(U.deger("servet")))
			# 2) Saygın iş adamı: zengin, sevilen, korkusuz
			oyun.yol["puan"]["korku"] = 0.0
			oyun.un["sevgi"] = 60.0
			print("IS ADAMI: ", U.tip()["ad"])
			# 3) Rezil haraççı: fakir, haraçlı, saygısız, dikkat çekiyor
			oyun.temiz = 150.0
			oyun.un["sevgi"] = 0.0
			oyun.un["saygi"] = -20.0
			oyun.arama = 40.0
			var n := 0
			for i in oyun.isy:
				if n < 2:
					oyun.isy[i]["haracli"] = true
					n += 1
			print("REZIL: ", U.tip()["ad"], " saygi=", int(U.deger("saygi")), " dikkat=", int(U.deger("dikkat")))
		elif p[1] == "kaz":
			oyun.arama = 99.0
			oyun.polis.kanit(5.0, "t")
			oyun.nuf["fed"] = 100.0
			oyun.borc["taksit"] = 150.0
			oyun.kirli = 1000.0
			oyun.nuf_k.gun()
			oyun.borc["ana"] = 100.0
			oyun.temiz = 0.0
			for i in 3:
				oyun.borc_k.ay()
			print("SON=", oyun.son, " KAZ=", oyun.kaz.keys())
			arayuz.kazanim_ac()
		elif p[1] == "oynat":
			var KK = oyun.kart_k
			var say: Dictionary = {}
			var sv_say: Dictionary = {}
			var bn2 := 0
			var yilmax := 12
			var dip: bool = p.size() > 2 and p[2] == "dip"
			var zinc: Dictionary = {}
			if dip:
				oyun.temiz = 100.0
				oyun.kotu["rezil"] = 30.0
				oyun.kotu["tef"] = 400.0
				oyun.un["saygi"] = -10.0
				yilmax = 6
			for adm in 360 * yilmax:
				oyun.ilerle(60.0)
				var yil: int = oyun.t / 172800
				if adm % 6 == 0:
					oyun.kis["agir"] = 0.0
					oyun.kis["hasta"] = 0
					oyun.kis["aclik"] = 20.0
					oyun.kis["yorgun"] = 20.0
				if not oyun.son.is_empty():
					print("OLUM yil=", yil, " ", str(oyun.son.get("metin", "")).substr(0, 60))
					break
				if not oyun.yol.get("zincir", []).is_empty() and adm % 360 == 0:
					print("ZINCIR_BEKLEYEN ", oyun.yol["zincir"])
				# kademeli ilerleme (elle oynayan oyuncu yerine)
				if adm % 360 == 0:
					if yil == 3:
						oyun.temiz += 3000.0
						for bid in oyun.bolge:
							if bn2 < 1:
								oyun.add_inf(oyun.bolge[bid], "oyuncu", 100.0)
								bn2 += 1
					if yil == 6:
						oyun.temiz += 20000.0
						for bid in oyun.bolge:
							if bn2 < 3:
								oyun.add_inf(oyun.bolge[bid], "oyuncu", 100.0)
								bn2 += 1
					if yil == 9:
						oyun.temiz += 40000.0
						for bid in oyun.bolge:
							if bn2 < 5:
								oyun.add_inf(oyun.bolge[bid], "oyuncu", 100.0)
								bn2 += 1
				var bk: String = oyun.yol["bekleyen"]
				if bk != "" and oyun.t >= oyun.yol.get("acilis", 0):
					KK.hazirla(bk)
					var opts: Array = KK.secenekler(bk)
					var ok_i: Array = []
					for oi in opts.size():
						if opts[oi]["can"]:
							ok_i.append(oi)
					var sec: int = ok_i[oyun.rng.randi() % ok_i.size()] if not ok_i.is_empty() else 0
					KK.uygula(bk, sec)
					say[bk] = say.get(bk, 0) + 1
					if bk.begins_with("z"):
						print("ZINCIR_GELDI ", bk, " yil=", yil)
					var lvk := "L" + str(KK.seviye())
					sv_say[lvk] = sv_say.get(lvk, 0) + 1
					if not KK.OL.var_mi(bk) and false:
						pass
				if adm % 360 == 359:
					print("YIL ", yil, " L", KK.seviye(), " temiz=", int(oyun.temiz), " arama=", int(oyun.arama), " olay_toplam=", say.size())
			var yeni: Array = []
			var eski: Array = []
			for id in say:
				if KK.OL.var_mi(id):
					yeni.append(id + "x" + str(say[id]))
				else:
					eski.append(id + "x" + str(say[id]))
			print("SEVIYE_DAGILIM ", sv_say)
			print("YENI ", yeni)
			print("ESKI ", eski)
			print("OYNAT_BITTI")
		elif p[1] == "kayit":
			kaydet("2")
			oyun.t += 172800 * 3
			oyun.temiz = 8200.0
			kaydet("4")
			oyun.t += 14400
			var kpn: CanvasLayer = load("res://scripts/ui/kayit_paneli.gd").new()
			add_child(kpn)
			kpn.kur("yukle", func(sl: String): pass)
			print("OTO_VAR=", FileAccess.file_exists("user://oto.dat"))
		elif p[1] == "kimler":
			var bi := -1
			for k in oyun.isy:
				if oyun.kontrol(k) in ["marchetti", "obrien", "tammany"]:
					bi = k
					break
			if bi < 0:
				bi = oyun.isy.keys()[0]
			gorus.acik = false
			arayuz.bina_ac(bi)
		elif p[1] == "rakipsim":
			oyun.mesaj.connect(func(m: String, _t: String): print("  [", oyun.t / 17280, "ay] ", m))
			for ay in 120:
				oyun.t += oyun.DAY * 10
				oyun._ay()
				if ay % 24 == 23:
					print("=== ", ay / 12 + 1, ". yil")
					for f in oyun.NPC:
						print(f, ": ", oyun.rakip_k.ozet(f), " | ", oyun.aile_uyeleri(f).map(func(u): return oyun.uye_ad(u)))
		elif p[1] == "ilan":
			var bi2 := -1
			for k in oyun.isy:
				if oyun.isy[k].get("bos", false):
					bi2 = k
					break
			var nb := 0
			for k in oyun.isy:
				if oyun.isy[k].get("bos", false):
					nb += 1
			print("ILAN ", bi2, " toplam=", nb)
			if bi2 >= 0:
				arayuz.bina_ac(bi2)
		elif p[1] == "ilan2":
			var bi3 := -1
			for k in oyun.isy:
				if oyun.isy[k].get("bos", false):
					bi3 = k
					break
			oyun.temiz = 5000.0
			for id in oyun.bolge:
				oyun.add_inf(oyun.bolge[id], "oyuncu", 100.0)
			print("ILAN2 fiyat=", oyun.ilan_fiyat(bi3), " kira=", oyun.ilan_kira(bi3), " tur=", oyun.isy[bi3]["tur"])
			print("kirala ", oyun.bos_edin(bi3, "kira"))
			print("don ", oyun.donustur(bi3, "esnaf"))
			arayuz.bina_ac(bi3)
			for d in 6:
				oyun.t += oyun.DAY
				oyun._gun()
			print("sonra sahip=", oyun.isy[bi3]["sahip"], " tur=", oyun.isy[bi3]["tur"], " bos=", oyun.isy[bi3]["bos"], " kira_mi=", oyun.isy[bi3].get("kira_mi"))
			oyun.temiz = 0.0
			oyun.kirli = 0.0
			for d in 20:
				oyun.t += oyun.DAY
				oyun._gun()
			print("kirasiz sahip=", oyun.isy[bi3]["sahip"], " bos=", oyun.isy[bi3]["bos"])
		elif p[1] == "yolsay2":
			var bo2 := 0
			for k in harita.yerler.size():
				var ga: Vector2i = harita._acik(harita._hucre(oyuncu.global_position))
				var gb: Vector2i = harita._acik(harita._hucre(harita.yerler[k]["pos"]))
				if ga != gb and harita._izgara.get_id_path(ga, gb).is_empty():
					bo2 += 1
					print("ESKI_YOLYOK ", harita.yerler[k]["ad"])
			print("ESKI yolsuz=", bo2)
		elif p[1] == "mahalle":
			arayuz.bolge_ac("eastside")
		elif p[1] == "zaman":
			var t0 := Time.get_ticks_msec()
			harita._bilesen_kur()
			print("ZAMAN bilesen ms=", Time.get_ticks_msec() - t0, " boyut=", harita._izgara.region.size)
			var mx := 0
			var toplam := 0
			for k in harita.yerler.size():
				var t1 := Time.get_ticks_msec()
				harita.yol_bul(harita.yerler[oyun._ev]["pos"], harita.yerler[k]["pos"])
				var dt := Time.get_ticks_msec() - t1
				toplam += dt
				mx = maxi(mx, dt)
			print("ZAMAN yol max=", mx, " ort=", toplam / harita.yerler.size())
			var t2 := Time.get_ticks_msec()
			arayuz.bina_ac(oyun._ev)
			print("ZAMAN panel ms=", Time.get_ticks_msec() - t2)
		elif p[1] == "yolsay":
			var kt := 0
			var bo := 0
			for k in harita.yerler.size():
				kt += 1
				if harita.yol_bul(oyuncu.global_position, harita.yerler[k]["pos"]).size() < 2 and not arayuz.yakin_bina(k):
					bo += 1
					print("YOLYOK ", harita.yerler[k]["ad"])
			print("YOLSAY ", kt, " yolsuz=", bo)
		elif p[1] == "kadro":
			for u in oyun.uyeler:
				print("KADRO ", oyun.uye_ad(u))
		elif p[1] == "olay2":
			var OLY = oyun.kart_k.OL
			var bn := 0
			for bid in oyun.bolge:
				if bn < 4:
					oyun.add_inf(oyun.bolge[bid], "oyuncu", 100.0)
					bn += 1
			oyun.temiz = 40000.0
			oyun.un["saygi"] = 60.0
			oyun.yol["puan"]["korku"] = 60.0
			print("DON seviye=", oyun.kart_k.seviye())
			var sat2: Array = []
			for id in OLY.liste:
				var w2: float = OLY.agirlik(id)
				if w2 > 0.0:
					sat2.append(id + ":" + str(snappedf(w2, 0.1)))
			print("DON uygun=", sat2.size(), " ", sat2)
			arayuz.kart_ac("d04")
		elif p[1] == "olay":
			var OLX = oyun.kart_k.OL
			print("OLAY_SAYI=", OLX.liste.size())
			for sen in ["cocuk", "don"]:
				if sen == "don":
					oyun.kisi_k.test_hazirla()
					oyun.temiz = 30000.0
					oyun.un["saygi"] = 60.0
				var sat: Array = []
				for id in OLX.liste:
					var w: float = OLX.agirlik(id)
					if w > 0.0:
						sat.append(id + ":" + str(snappedf(w, 0.1)))
				print("SEN ", sen, " uygun=", sat.size(), " ", sat)
		elif p[1] == "ozet2":
			oyun.kisi_k.test_hazirla()
			oyun.aile["gecmis"] = [{"ad": "Vito", "tip": "Sokak haraççısı", "yas": 58}, {"ad": "Enzo", "tip": "Baba", "yas": 66}]
			oyun.aile["nesil"] = 3
			oyun.t = 172800 * 41
			oyun.temiz = 38000.0
			oyun.yol["puan"]["korku"] = 62.0
			oyun.un["saygi"] = 55.0
			oyun.un["sevgi"] = 20.0
			oyun.arama = 30.0
			oyun.kotu["hapis_say"] = 2
			for kid in ["baskan", "hakim", "hapis", "evlilik", "cocuk", "malikane", "nesil", "nesil3", "baba", "dava", "federal"]:
				oyun.kaz[kid] = 1
			oyun.kisi_k.cocuklar().clear()
			for k in oyun.aile["kisiler"]:
				k["olu"] = true
			oyun.ol("Yetmiş yaşında, malikânesinin bahçesinde kalbi durdu.")
		elif p[1] == "ozet":
			oyun.kisi_k.test_hazirla()
			oyun.kisi_k.cocuklar().clear()
			for k in oyun.aile["kisiler"]:
				k["olu"] = true
			oyun.ol("Test: uykunda gitti.")
		elif p[1] == "miras":
			oyun.kisi_k.test_hazirla()
			oyun.ol("Test: yıllara yenik düştün.")
		elif p[1] == "ailem":
			oyun.aile_k.koken_sec("italyan")
			oyun.aile_k.inanc_sec("dindar")
			oyun.aile_k.deger_sec("sert_merhamet", "sol")
			oyun.aile_k.gelenek_sec(0, "kan_bagi")
			oyun.aile_k.gelenek_sec(1, "omerta")
			arayuz.ailem_ac()
		elif p[1] == "kumar":
			arayuz.kumar_ac()
			if p.size() > 2 and p[2] == "at":   # test: zarı at ve animasyonun bitmesini bekle
				oyun.kirli = 500.0
				arayuz._kumar._zar_at()
			elif p.size() > 2 and (p[2] == "poker" or p[2] == "rulet"):
				oyun.kirli = 500.0
				arayuz._kumar._oyun_ad = p[2]
				arayuz._kumar._ciz()
				if p[2] == "poker":
					arayuz._kumar._poker_dagit()
				else:
					arayuz._kumar._rulet_cevir()
		elif p[1] == "gazete":
			for gi in 8:
				oyun.t += oyun.DAY
				oyun._gun()
			arayuz.gazete_ac()
		elif p[1].begins_with("meydan"):
			var mt: String = p[1].substr(7) if p[1].length() > 6 else "idam"
			oyun.gaz["etk"] = {}
			oyun.gaz_k._etk_kur(mt, oyun.tarih()["gun"], {"bas": "Test", "metin": "Test", "tarih": true})
			oyun.gaz["etk"]["bas_t"] = oyun.t
			oyun.gaz["etk"]["bit_t"] = oyun.t + 600
			oyun.gaz["etk"]["ad"] = "Test gösterisi"
			oyuncu.global_position = harita.meydan.global_position + Vector3(0, 0, 22)
			kamera.mesafe = 40.0
			kamera._pitch = -0.7
			await get_tree().create_timer(2.5).timeout
		elif p[1] == "defter":
			arayuz.defter_ac()
		elif p[1] == "zafer":
			arayuz.zafer_ac()
		elif p[1].begins_with("grup_"):
			var gt: String = p[1].substr(5)
			for g3 in gruplar.liste:
				if g3["tur"] == gt:
					arayuz.grup_ac(g3)
					break
		elif p[1] == "yaya" or p[1] == "araba":
			kamera.mesafe = 45.0
			for dn in 90:
				await get_tree().process_frame
				if dn > 20 and (get_node("Yayalar") as Node3D).test_hedef(p[1] == "araba"):
					break
		elif p[1] == "kavsak":
			var tr: Node = (get_node("Yayalar") as Node).trafik
			var en := 1e9
			for j in tr._kav:
				var dd: float = (j["p"] as Vector2).distance_to(Vector2(oyuncu.global_position.x, oyuncu.global_position.z))
				if dd < en:
					en = dd
					oyuncu.global_position = Vector3(j["p"].x, harita.yuk(j["p"].x, j["p"].y), j["p"].y)
			kamera.mesafe = 22.0
			kamera._pitch = -0.6
			await get_tree().create_timer(1.0, true, false, true).timeout
		elif p[1] == "binafoto":
			var yb: Dictionary = harita.yerler[0]
			for yy in harita.yerler:
				if yy["ad"] == OS.get_environment("BINA_AD") or (yy["ad"] == "Sailors Bar" and OS.get_environment("BINA_AD") == ""):
					yb = yy
			oyuncu.global_position = yb["pos"]
			kamera.rotation.y = float(p[2]) if p.size() > 2 else 0.0
			kamera.mesafe = 30.0
			kamera._pitch = float(OS.get_environment("BINA_PITCH")) if OS.get_environment("BINA_PITCH") != "" else -0.35
			await get_tree().create_timer(1.0, true, false, true).timeout
		elif p[1] == "savas":
			var gs: Dictionary = {}
			for x in gruplar.liste:
				if x["tur"] == "rakip":
					gs = x
					break
			gs["kisi"] = 4
			oyun.adam_tut()
			oyun.adam_tut()
			savas_baslat(gs, 1.0, func(_s): pass, p[2] if p.size() > 2 else "sokak", false)
			await get_tree().create_timer(1.0, true, false, true).timeout
		elif p[1] == "bolge":
			arayuz.bolge_ac("southside")
		await get_tree().create_timer(1.5, true, false, true).timeout
	for kare in 40:   # yükleme uzunsa sayaç ilk karede dolar: ekran güncellensin
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(p[0])
	get_tree().quit()
