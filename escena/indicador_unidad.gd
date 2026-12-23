class_name IndicadorUnidad
extends Node2D
## Barra de vida y escudo de cobertura que flotan sobre cada soldado. Cuelga del sprite, así que
## sube y baja con la altura del terreno.

const ANCHO_BARRA: float = 20.0
const ALTO_BARRA: float = 3.0
## Posición respecto a los pies (la cabeza llega a ~36 px por encima).
const ALTURA: float = -44.0

var vida: int = 1
var vida_max: int = 1
var equipo: int = 0
var nivel_cobertura: int = Cobertura.Nivel.EXPUESTA

func actualizar(p_vida: int, p_vida_max: int, p_nivel_cobertura: int) -> void:
	vida = p_vida
	vida_max = maxi(1, p_vida_max)
	nivel_cobertura = p_nivel_cobertura
	queue_redraw()

func _draw() -> void:
	var total: float = IconoCobertura.ANCHO + 2.0 + ANCHO_BARRA
	var x0: float = -total * 0.5
	IconoCobertura.dibujar(self, Vector2(x0 + IconoCobertura.ANCHO * 0.5, 0.0), nivel_cobertura)

	var bx: float = x0 + IconoCobertura.ANCHO + 2.0
	var by: float = -ALTO_BARRA * 0.5
	var ratio: float = clampf(float(vida) / float(vida_max), 0.0, 1.0)
	draw_rect(Rect2(bx - 1.0, by - 1.0, ANCHO_BARRA + 2.0, ALTO_BARRA + 2.0), Color(0.04, 0.05, 0.08, 0.88))
	var relleno: Color = Color(0.35, 0.85, 0.40) if equipo == 0 else Color(0.92, 0.32, 0.30)
	if ratio < 0.35:
		relleno = relleno.lerp(Color(1.0, 0.85, 0.2), 0.45)
	draw_rect(Rect2(bx, by, ANCHO_BARRA * ratio, ALTO_BARRA), relleno)
