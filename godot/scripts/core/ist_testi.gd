extends RefCounted
# Geliştirici testi: --ist-testi. Yazıhane, uzmanlar, görevler, istihbarat ve rakip dengesi 60 gün boyunca.

static func calistir(oyun: Node, sokak: Node) -> void:
	var I: RefCounted = oyun.ist_k
	var B: RefCounted = oyun.buro_k
	oyun.temiz = 50000.0
	oyun.kirli = 50000.0
	# bir dükkân al, yazıhaneye çevir
	var dk := -1
	for i in oyun.isy:
		var r: Dictionary = oyun.isy[i]
		if i != oyun._ev and r["tur"] != "konut" and not r.get("bos", false) and oyun.kontrol(i) == "":
			dk = i
			break
	if dk < 0:
		for i in oyun.isy:
			if i != oyun._ev and oyun.isy[i]["tur"] != "konut":
				dk = i
				break
	oyun.isy[dk]["sahip"] = true
	oyun.isl.baslat(dk)
	var dk2 := -1   # ikinci dükkân: gelir kasada birikmeli
	for i in oyun.isy:
		if i != dk and i != oyun._ev and oyun.isy[i]["tur"] != "konut" and not oyun.isy[i].get("bos", false) and oyun.kontrol(i) == "":
			dk2 = i
			break
	if dk2 >= 0:
		oyun.isy[dk2]["sahip"] = true
		oyun.isl.baslat(dk2)
	print("yazihane kur: ", B.yazihane_kur(dk))
	print("seviyeler: ", oyun.ist["bolge"])
	# ekip
	for n in 5:
		oyun.adam_tut()
	for a in oyun.adamlar:
		I.hazirla(a)
		print("adam ", a["ad"], " gizlilik ", a["gizlilik"], " agiz ", a["agiz"], " oz ", I.ozellik_yazi(a))
	# uzmanlar
	for rol in B.ROL:
		var ad: Array = B.adaylar(rol)
		print(rol, " adaylari: ", ad.size())
		if not ad.is_empty():
			print("  referans: ", B.referans(rol, 0))
			print("  ise al: ", B.ise_al(rol, 0))
	# görevler
	var turler := ["kesif", "takip", "bul", "sabotaj"]
	var k := 0
	for a in oyun.adamlar:
		var tur: String = turler[k % turler.size()]
		var h: Array = I.hedefler(tur)
		if h.is_empty():
			print("hedef yok: ", tur)
			continue
		print("gorev ", tur, " -> ", h[0][1], " sans ", I.sans(a, tur, h[0][0]), " : ", I.gorev_ver(a["id"], tur, h[0][0]))
		k += 1
	var gunler := 60
	for a2 in OS.get_cmdline_user_args():
		if a2.begins_with("--ist-gun="):
			gunler = int(a2.substr(10))
	for g in gunler:
		for h2 in 24:
			oyun.kis.merge(oyun.kis_k.yeni(), true)   # test: karakter ihtiyaçtan ölmesin
			oyun.bekle(60)
		if g % 6 == 5:
			for a in oyun.adamlar:
				if a["gorev"] == "":
					var tur: String = turler[randi() % 4]
					var h: Array = I.hedefler(tur)
					if not h.is_empty():
						I.gorev_ver(a["id"], tur, h[randi() % h.size()][0])
		if g % 10 == 9:
			var s := ""
			for f in oyun.NPC:
				s += "%s:%d(kasa %d) " % [f, int(oyun.kudret(f)), int(oyun.rakip_k.fk(f)["kasa"])]
			print("gun ", g + 1, " ", s, " | ekip ", oyun.adamlar.size(), " kayip ", oyun.ist["kayip"].keys(), " hq ", oyun.ist["hq"], " kasa ", oyun.ist["kasa"], " kb ", int(B.kasa_toplam()))
	print("bolge bilgisi: ", oyun.ist["bolge"])
	var hk := {}
	for id in oyun.bolge:
		var h: String = oyun.hakim_of(id)
		hk[h] = hk.get(h, 0) + 1
	print("hakimler: ", hk)
	# panelleri çiz
	var ui: Node = sokak.arayuz
	ui.adamlar_ac()
	ui.aile_ac()
	ui.bolge_ac(oyun.bolge.keys()[0])
	sokak.oyuncu.gir(dk)
	ui.bina_ac(dk)
	ui._sayfa("buro").call()
	ui._sayfa("gorev").call()
	for a3 in OS.get_cmdline_user_args():
		if a3.begins_with("--ist-bolge="):
			ui.bolge_ac(a3.substr(12))
	print("IST TEST BITTI")
