extends Node
# Havanın dünyadaki izi: ıslak yol, biriken/eriyen kar, fırtınada şimşek.
# Yağış parçacıkları, gökyüzü ve sis sokak.gd'de; şemsiyeler yayalar.gd'de. Zemin ağları "zemin" grubundadır.

var oyun: Node
var kar := 0.0       # 0..1 yerdeki kar
var islak := 0.0     # 0..1 ıslaklık
var simsek := 0.0    # anlık parlama (güneş ışığına eklenir)

var _mat: Array = []   # [malzeme, taban renk, taban pürüz]
var _bekle := 6.0
var _son_us := 0
var _uygulanan := Vector2(-1, -1)

func kur(o: Node) -> void:
	oyun = o
	_son_us = Time.get_ticks_usec()
	var h: Dictionary = oyun.hava()
	if h["tur"] == "kar":
		kar = 0.7
	elif h["tur"] == "yagmur":
		islak = 0.6

func _topla() -> void:
	for n in get_tree().get_nodes_in_group("zemin"):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var m := mi.mesh.surface_get_material(0) as StandardMaterial3D
		if m != null:
			_mat.append([m, m.albedo_color, m.roughness])

func _process(_d: float) -> void:
	if oyun == null:
		return
	var simdi := Time.get_ticks_usec()
	var dt := minf(0.1, float(simdi - _son_us) / 1000000.0)
	_son_us = simdi
	if Engine.time_scale <= 0.0:
		return
	if _mat.is_empty():
		_topla()
	var h: Dictionary = oyun.hava()
	var yog: float = h["yog"]
	if h["tur"] == "kar" and yog > 0.1:
		kar = minf(1.0, kar + dt * 0.025 * yog)
	else:
		kar = maxf(0.0, kar - dt * (0.03 if h["tur"] == "yagmur" else 0.006))
	if h["tur"] == "yagmur" and yog > 0.1:
		islak = minf(1.0, islak + dt * 0.08)
	else:
		islak = maxf(0.0, islak - dt * 0.01)
	# şimşek: yalnızca fırtınada
	simsek = maxf(0.0, simsek - dt * 7.0)
	if h.get("firtina", false) and yog > 0.5:
		_bekle -= dt
		if _bekle <= 0.0:
			_bekle = randf_range(5.0, 14.0)
			simsek = 2.2
	var yeni := Vector2(snappedf(kar, 0.02), snappedf(islak, 0.05))
	if yeni == _uygulanan:
		return
	_uygulanan = yeni
	for e in _mat:
		var m: StandardMaterial3D = e[0]
		var taban: Color = e[1]
		var c := taban * (1.0 - 0.28 * yeni.y)
		c.a = taban.a
		var beyaz := Color(0.86, 0.88, 0.94)
		if m.albedo_texture != null:
			beyaz = Color(2.3, 2.4, 2.65)   # dokulu zemin: doku çarpıldığı için parlatılır
		m.albedo_color = c.lerp(beyaz, yeni.x * 0.8)
		m.roughness = lerpf(float(e[2]), 0.28, yeni.y * (1.0 - yeni.x))
