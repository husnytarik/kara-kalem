extends Node3D
# Yollar: data/yol_ag.json eksenlerinden arazinin üstüne kurulur: kaldırım, bordür taşı, asfalt
# ve şerit çizgileri (dar sokakta kesik orta çizgi, geniş caddede çift sarı + şerit ayırıcı).
# Raylar arazi dokusunda kalır. Genişlikler yol_olcu.gd'den gelir.

const Olcu := preload("res://scripts/core/yol_olcu.gd")

var harita: Node3D

const Y_KALDIRIM := 0.035  # kaldırım asfalttan alçakta: kavşakta öbür yolun asfaltı üstünü örter
const Y_BORDUR := 0.045
const Y_ASFALT := 0.095
const Y_CIZGI := 0.12
const HUCRE := 16.0

var _hash := {}            # Vector2i -> Array[[nokta, yol no, yarım asfalt]]

func _ready() -> void:
	var f := FileAccess.open("res://data/yol_ag.json", FileAccess.READ)
	if f == null:
		return
	var d: Array = JSON.parse_string(f.get_as_text())
	for yi in d.size():
		var h := Olcu.asfalt(float(d[yi]["w"])) * 0.5
		for q in d[yi]["pts"]:
			var m := Vector2(q[0], q[1])
			var k := Vector2i(floori(m.x / HUCRE), floori(m.y / HUCRE))
			if not _hash.has(k):
				_hash[k] = []
			_hash[k].append([m, yi, h])
	var st := {}
	for ad in ["kaldirim", "bordur", "asfalt", "sari", "beyaz"]:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		st[ad] = s
	for yi in d.size():
		var p: Array = d[yi]["pts"]
		if p.size() < 2:
			continue
		var w := Olcu.asfalt(float(d[yi]["w"]))
		var h := w * 0.5
		_serit(st["asfalt"], p, 0.0, w, Y_ASFALT)
		for yan in [-1.0, 1.0]:
			_serit(st["kaldirim"], p, yan * (h + Olcu.KALDIRIM * 0.5), Olcu.KALDIRIM, Y_KALDIRIM)
			_serit(st["bordur"], p, yan * (h + 0.1), 0.2, Y_BORDUR)
		if w >= Olcu.GENIS:
			for yan in [-1.0, 1.0]:
				_serit(st["sari"], p, yan * 0.17, 0.13, Y_CIZGI, 0.0, 0.0, yi)
			if w >= Olcu.DORT_SERIT:
				for yan in [-1.0, 1.0]:
					_serit(st["beyaz"], p, yan * w * 0.25, 0.12, Y_CIZGI, 2.0, 4.0, yi)
		else:
			_serit(st["beyaz"], p, 0.0, 0.14, Y_CIZGI, 3.0, 3.0, yi)
	_mesh_ekle(st["kaldirim"], Color(0.56, 0.52, 0.45), 0.95)
	_mesh_ekle(st["bordur"], Color(0.72, 0.70, 0.65), 0.9)
	_mesh_ekle(st["asfalt"], Color(0.17, 0.17, 0.185), 1.0)
	_mesh_ekle(st["sari"], Color(0.80, 0.64, 0.20), 0.85)
	_mesh_ekle(st["beyaz"], Color(0.68, 0.66, 0.56), 0.85)

func _mesh_ekle(st: SurfaceTool, renk: Color, kabalik: float) -> void:
	var m := st.commit()
	if m == null or m.get_surface_count() == 0:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = renk
	mat.roughness = kabalik
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.add_to_group("zemin")
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# Nokta başka bir yolun asfaltında mı (kavşak içine çizgi çekilmez).
func _kavsakta(m: Vector2, kendi: int) -> bool:
	var k := Vector2i(floori(m.x / HUCRE), floori(m.y / HUCRE))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for e in _hash.get(k + Vector2i(dx, dz), []):
				if e[1] != kendi and m.distance_to(e[0]) < float(e[2]) + 2.6:
					return true
	return false

# p: eksen noktaları; kay: eksenden yana kayma; w: şerit genişliği. dolu/bos > 0 ise kesik çizgi (m).
# kendi >= 0 ise kavşaklarda kesilir.
func _serit(st: SurfaceTool, p: Array, kay: float, w: float, yuk: float, dolu: float = 0.0, bos: float = 0.0, kendi: int = -1) -> void:
	var kolon := maxi(1, ceili(w / 3.0))   # geniş şerit arazi eğimine otursun
	var kat := 0.0
	for i in range(p.size() - 1):
		var a := Vector2(p[i][0], p[i][1])
		var b := Vector2(p[i + 1][0], p[i + 1][1])
		var uz := a.distance_to(b)
		if uz < 0.01:
			continue
		var dir := (b - a) / uz
		var n := Vector2(-dir.y, dir.x)
		if dolu > 0.0:
			var ph := fmod(kat, dolu + bos)
			kat += uz
			if ph > dolu:
				continue
		if kendi >= 0 and _kavsakta((a + b) * 0.5, kendi):
			continue
		# komşu parçalarla aynı köşeyi paylaş: virajda boşluk ve testere dişi olmaz
		var na := _normal(p, i)
		var nb := _normal(p, i + 1)
		if na == Vector2.ZERO:
			na = n
		if nb == Vector2.ZERO:
			nb = n
		for c in kolon:
			var s0 := kay - w * 0.5 + w * float(c) / kolon
			var s1 := kay - w * 0.5 + w * float(c + 1) / kolon
			var v: Array[Vector3] = [
				_nokta(a + na * s1, yuk), _nokta(a + na * s0, yuk), _nokta(b + nb * s1, yuk), _nokta(b + nb * s0, yuk)]
			for k in [0, 2, 1, 1, 2, 3]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v[k])

func _normal(p: Array, i: int) -> Vector2:
	var o := Vector2(p[maxi(i - 1, 0)][0], p[maxi(i - 1, 0)][1])
	var s := Vector2(p[mini(i + 1, p.size() - 1)][0], p[mini(i + 1, p.size() - 1)][1])
	var t := (s - o).normalized()
	return Vector2(-t.y, t.x)

func _nokta(q: Vector2, yuk: float) -> Vector3:
	return Vector3(q.x, harita.yuk(q.x, q.y) + yuk, q.y)
