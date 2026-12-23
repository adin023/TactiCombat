class_name Cobertura
extends RefCounted
## Sistema de cobertura. Mide qué parte de la silueta de una unidad queda tapada para los
## tiradores enemigos, usando la MISMA línea de visión con la que se resuelven los disparos
## (Visibilidad.evaluar_los): lo que el jugador ve en pantalla es lo que luego pasa al disparar.

enum Nivel { EXPUESTA, PARCIAL, FUERTE, OCULTA }

const NOMBRES: Dictionary = {
	Nivel.EXPUESTA: "Expuesta",
	Nivel.PARCIAL: "Parcial",
	Nivel.FUERTE: "Fuerte",
	Nivel.OCULTA: "Oculta"
}

static func nombre(nivel: int) -> String:
	return String(NOMBRES.get(nivel, "?"))

## Nivel a partir de la fracción de silueta tapada (0 = nada, 1 = toda).
static func nivel_desde_fraccion(fraccion_tapada: float) -> int:
	if fraccion_tapada >= Constantes.UMBRAL_COBERTURA_FUERTE:
		return Nivel.FUERTE
	if fraccion_tapada >= Constantes.UMBRAL_COBERTURA_PARCIAL:
		return Nivel.PARCIAL
	return Nivel.EXPUESTA

## Cobertura de una celda frente a un conjunto de tiradores enemigos (sus celdas).
## Devuelve:
##   nivel        Nivel (OCULTA si ningún enemigo la ve)
##   amenazas     cuántos enemigos tienen línea de tiro sobre la celda
##   tapado_medio fracción media de silueta tapada entre los enemigos que la ven (0..1)
##   peor         la fracción más baja (el enemigo que mejor ve)
##   puntaje      0..1, útil para ordenar celdas (1 = oculta, 0 = totalmente expuesta)
static func evaluar_celda(mapa: Mapa, celda: Vector2i, enemigos: Array[Vector2i], bono_cobertura_m: float = 0.0) -> Dictionary:
	var amenazas: int = 0
	var suma: float = 0.0
	var peor: float = 1.0
	for origen: Vector2i in enemigos:
		var los: Dictionary = Visibilidad.evaluar_los(mapa, origen, celda, bono_cobertura_m)
		if not bool(los["visible"]):
			continue
		var f: float = clampf(float(los["cobertura_efectiva"]) / Constantes.ALTURA_SILUETA, 0.0, 1.0)
		amenazas += 1
		suma += f
		peor = minf(peor, f)
	if amenazas == 0:
		return { "nivel": Nivel.OCULTA, "amenazas": 0, "tapado_medio": 1.0, "peor": 1.0, "puntaje": 1.0 }
	var media: float = suma / float(amenazas)
	return { "nivel": nivel_desde_fraccion(media), "amenazas": amenazas, "tapado_medio": media, "peor": peor, "puntaje": media }

## Cobertura de un tirador-objetivo concreto (lo que verá el jugador al apuntar).
static func evaluar_contra(mapa: Mapa, origen: Vector2i, objetivo: Vector2i, bono_cobertura_m: float = 0.0) -> Dictionary:
	var los: Dictionary = Visibilidad.evaluar_los(mapa, origen, objetivo, bono_cobertura_m)
	if not bool(los["visible"]):
		return { "nivel": Nivel.OCULTA, "tapado": 1.0, "visible": false, "bloqueador": los["bloqueador"] }
	var f: float = clampf(float(los["cobertura_efectiva"]) / Constantes.ALTURA_SILUETA, 0.0, 1.0)
	return { "nivel": nivel_desde_fraccion(f), "tapado": f, "visible": true, "bloqueador": los["bloqueador"] }

## Color asociado a cada nivel (HUD, escudos del mapa e indicador sobre las unidades).
static func color(nivel: int) -> Color:
	match nivel:
		Nivel.OCULTA:
			return Color(0.35, 0.85, 1.0)
		Nivel.FUERTE:
			return Color(0.30, 0.90, 0.40)
		Nivel.PARCIAL:
			return Color(1.0, 0.78, 0.20)
	return Color(0.95, 0.30, 0.30)
