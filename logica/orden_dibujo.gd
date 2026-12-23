class_name OrdenDibujo
extends RefCounted
## Proyección isométrica 2:1 y orden de dibujo.
##
## Geometría del arte (tileset_pradera_isometrico.png): rombo de 32 x 16 px. Subir un nivel de
## terreno (Constantes.ALTURA_NIVEL = 0.5 m) equivale a 8 px: es lo que mide un bloque sobre
## un tile plano. De ahí salen los 16 px por metro.

const TILE_ANCHO: float = 32.0
const TILE_ALTO: float = 16.0
const PIXELES_POR_NIVEL: float = 8.0
const PIXELES_POR_METRO: float = PIXELES_POR_NIVEL / Constantes.ALTURA_NIVEL

enum TipoEntidad { SUELO = 0, COBERTURA = 1, UNIDAD = 2 }

## Centro del rombo de una celda a nivel del suelo (sin altura).
static func posicion_suelo(celda: Vector2i, tipo: TipoEntidad = TipoEntidad.UNIDAD) -> Vector2:
	var iso_x: float = float(celda.x - celda.y) * (TILE_ANCHO * 0.5)
	var iso_y: float = float(celda.x + celda.y) * (TILE_ALTO * 0.5) + float(tipo) * 0.01
	return Vector2(iso_x, iso_y)

## Desplazamiento en pantalla de una altura en metros (hacia arriba = y negativa).
static func desplazamiento_visual(altura_metros: float) -> Vector2:
	return Vector2(0.0, -altura_metros * PIXELES_POR_METRO)

## Posición en pantalla de un punto 3D continuo del modelo lógico: x, z = coordenadas de celda
## con el centro de la celda en +0.5; y = altura absoluta en metros.
static func proyectar(p: Vector3) -> Vector2:
	var gx: float = p.x - 0.5
	var gy: float = p.z - 0.5
	return Vector2((gx - gy) * (TILE_ANCHO * 0.5), (gx + gy) * (TILE_ALTO * 0.5)) + desplazamiento_visual(p.y)

static func clave_k2(celda: Vector2i, tipo: TipoEntidad, nivel: int) -> int:
	var diagonal: int = celda.x + celda.y
	return (diagonal * 10000) + (int(tipo) * 100) + nivel

## Celda cuya cara superior (a su altura real) contiene el punto `p` (coordenadas de mundo).
## Si varias lo contienen gana la más cercana a la cámara (mayor x + y), que es la que se
## dibuja encima. Devuelve Vector2i(-1, -1) si no hay ninguna.
static func celda_bajo_punto(mapa: Mapa, p: Vector2) -> Vector2i:
	var mejor: Vector2i = Vector2i(-1, -1)
	var mejor_diag: int = -1
	for y: int in range(mapa.alto):
		for x: int in range(mapa.ancho):
			var diag: int = x + y
			if diag <= mejor_diag:
				continue
			var c: Vector2i = Vector2i(x, y)
			var centro: Vector2 = posicion_suelo(c, TipoEntidad.SUELO) + desplazamiento_visual(mapa.altura_suelo_m(c))
			var d: Vector2 = p - centro
			if absf(d.x) / (TILE_ANCHO * 0.5) + absf(d.y) / (TILE_ALTO * 0.5) <= 1.0:
				mejor = c
				mejor_diag = diag
	return mejor
