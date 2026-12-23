class_name IconoCobertura
extends RefCounted
## Escudo que indica el nivel de cobertura. El color da la lectura rápida y las franjas interiores
## (0 a 3) permiten distinguir el nivel sin depender del color.

const ANCHO: float = 6.0
const ALTO: float = 7.0

static func dibujar(c: CanvasItem, centro: Vector2, nivel: int, escala: float = 1.0) -> void:
	var color: Color = Cobertura.color(nivel)
	var w: float = ANCHO * escala
	var h: float = ALTO * escala
	var o: Vector2 = centro - Vector2(w, h) * 0.5
	var forma := PackedVector2Array([
		o, o + Vector2(w, 0.0), o + Vector2(w, h * 0.55), o + Vector2(w * 0.5, h), o + Vector2(0.0, h * 0.55)
	])
	c.draw_colored_polygon(forma, Color(0.04, 0.05, 0.08, 0.88))
	# Franjas: EXPUESTA 0, PARCIAL 1, FUERTE 2, OCULTA 3
	for i: int in range(clampi(nivel, 0, 3)):
		var y: float = h * (0.18 + 0.2 * float(i))
		var ancho_y: float = w * (1.0 - maxf(0.0, (y - h * 0.55) / (h * 0.45)))
		c.draw_line(Vector2(centro.x - ancho_y * 0.5 + 0.5, o.y + y), Vector2(centro.x + ancho_y * 0.5 - 0.5, o.y + y), color, maxf(1.0, escala))
	c.draw_polyline(forma + PackedVector2Array([forma[0]]), color, maxf(1.0, escala))
