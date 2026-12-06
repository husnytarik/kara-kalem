extends RefCounted
# Sessiz oyuncu kaydı: user://telemetri.log. Hiçbir yere gönderilmez; test oyuncusu dosyayı elle paylaşır.
# Amaç: nerede sıkıldı, nerede takıldı, neyi hiç denemedi? (Gün özeti + önemli olaylar)

static var _acik := -1

static func acik() -> bool:
	if _acik < 0:
		_acik = 0 if DisplayServer.get_name() == "headless" else 1
	return _acik == 1

static func yaz(t_dk: int, tur: String, metin: String) -> void:
	if not acik():
		return
	var f := FileAccess.open("user://telemetri.log", FileAccess.READ_WRITE if FileAccess.file_exists("user://telemetri.log") else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line("%s\tg%d %02d:%02d\t%s\t%s" % [Time.get_datetime_string_from_system(), t_dk / 1440, (t_dk % 1440) / 60, t_dk % 60, tur, metin.left(160)])
	f.close()
