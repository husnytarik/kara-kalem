extends RefCounted
# 1920'lerin otomobilleri (gerçek ölçü: boy ~3.9 m, en ~1.7 m, yükseklik ~2 m). +Z ileri, y=0 yer.
# Parçalar malzemeye göre tek mesh'te birleştirilir (araba başına birkaç çizim çağrısı).

const TIPLER := ["sedan", "sedan", "kupe", "kamyonet"]

static var _onbellek := {}

static func araba(tip: String, renk: Color, far_mat: Material) -> MeshInstance3D:
	var anahtar := "%s|%s" % [tip, renk.to_html(false)]
	if not _onbellek.has(anahtar):
		_onbellek[anahtar] = _kur(tip, renk)
	var mi := MeshInstance3D.new()
	var m: ArrayMesh = _onbellek[anahtar]
	mi.mesh = m
	mi.set_surface_override_material(m.get_surface_count() - 1, far_mat)   # son yüzey farlar
	return mi

static func _mat(renk: Color, kabalik: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = renk
	m.roughness = kabalik
	m.metallic = metal
	return m

static func _kutu(g: Dictionary, ad: String, boy: Vector3, yer: Vector3, egim: float = 0.0) -> void:
	var b := BoxMesh.new()
	b.size = boy
	g[ad].append_from(b, 0, Transform3D(Basis(Vector3.RIGHT, egim), yer))

static func _silindir(g: Dictionary, ad: String, r: float, h: float, yer: Vector3, bas: Basis, dilim: int = 12) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = dilim
	c.rings = 0
	g[ad].append_from(c, 0, Transform3D(bas, yer))

static func _kur(tip: String, renk: Color) -> ArrayMesh:
	var g := {}
	for ad in ["boya", "siyah", "cam", "metal", "ahsap", "far"]:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		g[ad] = s
	var yan := Basis(Vector3.BACK, PI * 0.5)    # ekseni X: tekerlek
	var on := Basis(Vector3.RIGHT, PI * 0.5)    # ekseni Z: far
	# şasi, motor kaputu, radyatör, torpido
	_kutu(g, "siyah", Vector3(1.0, 0.16, 3.5), Vector3(0, 0.52, 0.0))
	_kutu(g, "boya", Vector3(0.78, 0.50, 1.00), Vector3(0, 0.88, 1.15))
	_kutu(g, "siyah", Vector3(0.50, 0.08, 1.00), Vector3(0, 1.16, 1.15))
	_kutu(g, "metal", Vector3(0.70, 0.66, 0.10), Vector3(0, 0.94, 1.70))
	_kutu(g, "siyah", Vector3(0.54, 0.46, 0.04), Vector3(0, 0.93, 1.76))
	_kutu(g, "boya", Vector3(1.30, 0.62, 0.22), Vector3(0, 0.95, 0.55))
	# tekerlekler, çamurluklar, basamak
	for sx in [-1.0, 1.0]:
		for z in [1.35, -1.25]:
			var yer := Vector3(sx * 0.76, 0.40, z)
			_silindir(g, "siyah", 0.40, 0.13, yer, yan, 14)
			_silindir(g, "ahsap", 0.27, 0.15, yer, yan, 10)
			_silindir(g, "metal", 0.08, 0.19, yer, yan, 8)
			_kutu(g, "siyah", Vector3(0.28, 0.06, 0.50), Vector3(sx * 0.76, 0.86, z))
			_kutu(g, "siyah", Vector3(0.28, 0.06, 0.36), Vector3(sx * 0.76, 0.74, z + 0.40), 0.62)
			_kutu(g, "siyah", Vector3(0.28, 0.06, 0.36), Vector3(sx * 0.76, 0.74, z - 0.40), -0.62)
		_kutu(g, "siyah", Vector3(0.28, 0.07, 1.50), Vector3(sx * 0.76, 0.50, 0.05))
		_kutu(g, "metal", Vector3(0.06, 0.06, 0.20), Vector3(sx * 0.46, 1.02, 1.62))
		_silindir(g, "metal", 0.14, 0.16, Vector3(sx * 0.52, 1.05, 1.72), on, 10)
		_silindir(g, "far", 0.11, 0.03, Vector3(sx * 0.52, 1.05, 1.82), on, 10)
	# gövde
	var arka := -1.70
	if tip == "sedan":
		_kutu(g, "boya", Vector3(1.46, 0.62, 2.15), Vector3(0, 0.93, -0.62))
		_kabin(g, 1.40, 0.62, 2.05, -0.62)
	elif tip == "kupe":
		_kutu(g, "boya", Vector3(1.46, 0.62, 1.20), Vector3(0, 0.93, -0.15))
		_kabin(g, 1.40, 0.62, 1.10, -0.15)
		_kutu(g, "boya", Vector3(1.20, 0.44, 0.85), Vector3(0, 0.84, -1.17))
	else:
		_kutu(g, "boya", Vector3(1.46, 0.62, 0.95), Vector3(0, 0.93, -0.02))
		_kabin(g, 1.40, 0.62, 0.85, -0.02)
		_kutu(g, "ahsap", Vector3(1.62, 0.14, 1.55), Vector3(0, 0.84, -1.32))
		_kutu(g, "ahsap", Vector3(1.60, 1.05, 1.50), Vector3(0, 1.44, -1.32))
		_kutu(g, "siyah", Vector3(1.68, 0.10, 1.60), Vector3(0, 2.01, -1.32))
		arka = -2.07
	if tip != "kamyonet":
		_silindir(g, "siyah", 0.37, 0.14, Vector3(0, 0.98, arka - 0.12), on, 14)   # stepne
		_silindir(g, "metal", 0.09, 0.18, Vector3(0, 0.98, arka - 0.12), on, 8)
	_kutu(g, "metal", Vector3(1.50, 0.07, 0.07), Vector3(0, 0.56, 1.92))   # tampon
	_kutu(g, "metal", Vector3(1.50, 0.07, 0.07), Vector3(0, 0.56, arka - 0.22))
	var mesh := ArrayMesh.new()
	var mats := {"boya": _mat(renk, 0.35, 0.35), "siyah": _mat(Color(0.045, 0.045, 0.05), 0.6),
		"cam": _mat(Color(0.35, 0.45, 0.52), 0.12, 0.5), "metal": _mat(Color(0.74, 0.62, 0.38), 0.3, 0.8),
		"ahsap": _mat(Color(0.40, 0.27, 0.15), 0.8), "far": _mat(Color(1, 0.9, 0.6), 0.4)}
	for ad in ["boya", "siyah", "cam", "metal", "ahsap", "far"]:
		(g[ad] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[ad])
	return mesh

# yüksek kutu kabin: cam kuşağı, köşe direkleri, siyah düz tavan
static func _kabin(g: Dictionary, en: float, boy_y: float, boy_z: float, z: float) -> void:
	var y := 1.24 + boy_y * 0.5
	_kutu(g, "cam", Vector3(en - 0.06, boy_y, boy_z - 0.06), Vector3(0, y, z))
	var adet := 2 if boy_z < 1.5 else 3
	for sx in [-1.0, 1.0]:
		for i in adet:
			var dz := z - boy_z * 0.5 + 0.05 + (boy_z - 0.1) * float(i) / (adet - 1)
			_kutu(g, "boya", Vector3(0.10, boy_y, 0.10), Vector3(sx * (en * 0.5 - 0.05), y, dz))
	_kutu(g, "boya", Vector3(en, boy_y * 0.7, 0.06), Vector3(0, y - boy_y * 0.15, z - boy_z * 0.5))
	_kutu(g, "siyah", Vector3(en + 0.10, 0.12, boy_z + 0.16), Vector3(0, 1.24 + boy_y + 0.05, z))
