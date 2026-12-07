extends RefCounted
# Çoklu kayıt: 5 yuva + otomatik kayıt. Eski tek dosya (kayit.dat) 1. yuva olarak okunur.

const SLOTLAR := ["1", "2", "3", "4", "5", "oto"]
const ESKI := "user://kayit.dat"
static var aktif := "1"            # F6/F9'un kullandığı yuva

# Kayıt biçimi sürümü. Kaydın yapısı değişince artır; eski alanların dönüşümü guncelle()'ye eklenir.
const SURUM := 3
const ZORUNLU := ["t", "temiz", "kirli", "bolge", "ofke", "adamlar", "gorevler", "isy", "arama", "defter", "sayac"]

# Önce geçici dosyaya yazar, eskisini .yedek yapar: yazma yarıda kalırsa kayıt kaybolmaz.
static func yaz(p: String, veri: Dictionary) -> bool:
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(veri, true)
	var hata := f.get_error()
	f.close()
	if hata != OK:
		return false
	if gecerli(_ham(p)):   # bozuk dosya sağlam yedeğin üstüne yazılmasın
		DirAccess.rename_absolute(p, p + ".yedek")
	return DirAccess.rename_absolute(p + ".tmp", p) == OK

static func _ham(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_length() < 8 or f.get_32() > f.get_length() - 4:   # yarım yazılmış dosya
		return {}
	f.seek(0)
	var d: Variant = f.get_var(true)
	return d if typeof(d) == TYPE_DICTIONARY else {}

static func gecerli(d: Dictionary) -> bool:
	if typeof(d.get("oyun")) != TYPE_DICTIONARY or not d.has("oyuncu"):
		return false
	return ZORUNLU.all(func(k): return d["oyun"].has(k))

# Kaydı okur; asıl dosya bozuksa yedeğe düşer ("yedekten" işaretiyle). İkisi de bozuksa boş döner.
static func oku(p: String) -> Dictionary:
	var d := _ham(p)
	if gecerli(d):
		return d
	d = _ham(p + ".yedek")
	if gecerli(d):
		d["yedekten"] = true
		return d
	return {}

# Eski sürüm kaydı bugünkü biçime getirir. Bir alanın anlamı değişirse dönüşümü buraya, sürüm numarasına bakarak ekle.
# (Yalnızca yeni alan eklendiyse gerek yok: tamamla() doldurur.)
static func guncelle(d: Dictionary) -> Dictionary:
	d["surum"] = SURUM
	return d

# Eksik alanları varsayılandan doldurur; kayıtta olan değere dokunmaz.
static func tamamla(hedef: Dictionary, varsayilan: Dictionary) -> void:
	for k in varsayilan:
		if not hedef.has(k):
			var v: Variant = varsayilan[k]
			hedef[k] = v.duplicate(true) if v is Dictionary or v is Array else v
		elif hedef[k] is Dictionary and varsayilan[k] is Dictionary:
			tamamla(hedef[k], varsayilan[k])

static func yol(slot: String) -> String:
	if slot == "oto":
		return "user://oto.dat"
	return "user://kayit_%s.dat" % slot

static func hangisi(slot: String) -> String:
	if FileAccess.file_exists(yol(slot)) or FileAccess.file_exists(yol(slot) + ".yedek"):
		return yol(slot)
	if slot == "1" and FileAccess.file_exists(ESKI):
		return ESKI
	return ""

static func var_mi(slot: String) -> bool:
	return hangisi(slot) != ""

static func hicbiri_var() -> bool:
	for s in SLOTLAR:
		if var_mi(s):
			return true
	return false

# En son yazılan yuva (Devam et / F9 için).
static func en_yeni() -> String:
	var en := ""
	var tm := 0
	for s in SLOTLAR:
		var p: String = hangisi(s)
		if p != "":
			var m: int = FileAccess.get_modified_time(p)
			if m >= tm:
				tm = m
				en = s
	return en

static func meta(slot: String) -> Dictionary:
	var p: String = hangisi(slot)
	if p == "":
		return {}
	var d := oku(p)
	if d.is_empty():
		return {}
	return d.get("meta", {"eski": true})

static func ad(slot: String) -> String:
	return "Otomatik kayıt" if slot == "oto" else "Yuva " + slot

# Yuvanın özeti.
static func ozet(slot: String) -> String:
	if not var_mi(slot):
		return "— boş —"
	var m: Dictionary = meta(slot)
	if m.is_empty() or m.has("eski"):
		return "Eski kayıt"
	return "%d · %s · %d. nesil · $%d\n%s" % [m.get("yil", 1920), m.get("tip", "?"), m.get("nesil", 1), m.get("para", 0), m.get("tarih", "")]
