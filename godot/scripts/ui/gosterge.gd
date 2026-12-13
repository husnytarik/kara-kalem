extends Control
# Üst çubuktaki ibreli gösterge (açlık, yorgunluk...): 0-100 değeri ibreyle gösterir.

const TEX := preload("res://assets/ui/hud/gosterge.png")
const PIVOT := Vector2(142, 131)   # dokudaki ibre mili
const BOY := Vector2(284, 208)

var deger := 0.0
var etiket := ""

func _ready() -> void:
	custom_minimum_size = Vector2(76, 56)
	mouse_filter = Control.MOUSE_FILTER_STOP

func ayarla(v: float) -> void:
	if not is_equal_approx(v, deger):
		deger = v
		queue_redraw()

func _draw() -> void:
	draw_texture_rect(TEX, Rect2(Vector2.ZERO, size), false)
	var s := size / BOY
	var piv := PIVOT * s
	var a := lerpf(deg_to_rad(-148.0), deg_to_rad(-32.0), clampf(deger / 100.0, 0.0, 1.0))
	var uc := piv + Vector2(cos(a), sin(a)) * 92.0 * s.x
	draw_line(piv, uc, Color(0.1, 0.08, 0.06), maxf(1.5, 4.0 * s.x), true)
	draw_circle(piv, 6.0 * s.x, Color(0.62, 0.47, 0.24))
	var f := get_theme_default_font()
	var fb := 10
	draw_string(f, Vector2(0, 176.0 * s.y), etiket, HORIZONTAL_ALIGNMENT_CENTER, size.x, fb, Color("e8d6a8"))
