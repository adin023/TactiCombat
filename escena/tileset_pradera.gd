class_name TilesetPradera
extends RefCounted
## Construye en tiempo de ejecución el TileSet isométrico a partir de
## res://assets/tileset_pradera_isometrico.png (204 x 184 px).
##
## La hoja original NO es una cuadrícula regular: son rombos de 32 px de ancho,
## separados por 2 px (paso de 34 px, empezando en x = 1), con alturas distintas
## (planos de ~22 px, bloques/rampas de ~31 px, decorado de ~31 px).
## Aquí cada tile se recorta, se alinea por su base (vértice inferior del rombo) y se
## copia a un atlas normalizado de casillas de 32 x 48 px.
##
## Como todos los tiles comparten base, un bloque queda visualmente 8 px más alto que un
## plano: ese es el escalón de un nivel (ver OrdenDibujo.PIXELES_POR_NIVEL).

const RUTA: String = "res://assets/tileset_pradera_isometrico.png"

# --- Hoja original ---
const HOJA_ORIGEN_X: int = 1
const HOJA_PASO: int = 34
const HOJA_ANCHO_TILE: int = 32
const HOJA_ALTO_FILA: int = 34
const HOJA_Y_DECORADO: int = 136
const HOJA_ALTO_DECORADO: int = 48

# --- Atlas generado ---
const SLOT_ANCHO: int = 32
const SLOT_ALTO: int = 48
const COLUMNAS_ATLAS: int = 6
const FILAS_ATLAS: int = 3

## Desplazamiento de textura de los tiles de terreno (alineados por la base): deja el centro
## de la cara superior de un tile plano justo en el centro de su celda.
const ORIGEN_TERRENO: Vector2i = Vector2i(0, 10)
## Punto de apoyo (centro de la sombra) del decorado dentro de la casilla, y alto de la sombra.
const ANCLA_DECORADO: Vector2i = Vector2i(16, 40)
const SOMBRA_DECORADO: int = 3

# --- Coordenadas en el atlas generado ---
const PASTO: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
const TIERRA: Vector2i = Vector2i(3, 0)
const ARENA: Vector2i = Vector2i(4, 0)
const AGUA: Vector2i = Vector2i(5, 0)
const BLOQUE_1: Vector2i = Vector2i(0, 1)   # un nivel sobre el suelo
const BLOQUE_2: Vector2i = Vector2i(1, 1)   # dos niveles (lados alargados por código)
const RAMPA_X_POS: Vector2i = Vector2i(2, 1) # sube hacia +x (abajo-derecha en pantalla)
const RAMPA_X_NEG: Vector2i = Vector2i(3, 1) # sube hacia -x (arriba-izquierda)
const RAMPA_Y_POS: Vector2i = Vector2i(4, 1) # sube hacia +y (abajo-izquierda)
const RAMPA_Y_NEG: Vector2i = Vector2i(5, 1) # sube hacia -y (arriba-derecha)
const ARBOL: Vector2i = Vector2i(0, 2)
const ARBUSTO: Vector2i = Vector2i(1, 2)
const ROCA: Vector2i = Vector2i(2, 2)

## Niveles de elevación para los que existe una variante de decorado (alternative_tile).
const NIVELES_DECORADO: int = 3

static var _cache: TileSet = null

static func crear() -> TileSet:
	if _cache != null:
		return _cache
	if not ResourceLoader.exists(RUTA):
		push_error("TilesetPradera: no existe %s" % RUTA)
		return null
	var tex: Texture2D = load(RUTA) as Texture2D
	if tex == null:
		push_error("TilesetPradera: no se pudo cargar %s" % RUTA)
		return null
	var hoja: Image = tex.get_image()
	hoja.convert(Image.FORMAT_RGBA8)

	var atlas_img: Image = Image.create(SLOT_ANCHO * COLUMNAS_ATLAS, SLOT_ALTO * FILAS_ATLAS, false, Image.FORMAT_RGBA8)
	atlas_img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# Terreno plano (fila 0 de la hoja -> fila 0 del atlas)
	for col: int in range(6):
		_poner_terreno(atlas_img, _recortar_terreno(hoja, col, 0), Vector2i(col, 0))

	# Bloque de un nivel y su versión alargada de dos niveles
	var bloque: Image = _recortar_terreno(hoja, 0, 1)
	_poner_terreno(atlas_img, bloque, BLOQUE_1)
	_poner_terreno(atlas_img, _extender_bloque(bloque, int(OrdenDibujo.PIXELES_POR_NIVEL)), BLOQUE_2)

	# Rampas (hoja fila 1: c1 = sube a -y, c2 = +x, c3 = +y, c4 = -x)
	_poner_terreno(atlas_img, _recortar_terreno(hoja, 2, 1), RAMPA_X_POS)
	_poner_terreno(atlas_img, _recortar_terreno(hoja, 4, 1), RAMPA_X_NEG)
	_poner_terreno(atlas_img, _recortar_terreno(hoja, 3, 1), RAMPA_Y_POS)
	_poner_terreno(atlas_img, _recortar_terreno(hoja, 1, 1), RAMPA_Y_NEG)

	# Decorado (árbol, arbusto, roca): fila 4 de la hoja
	_poner_decorado(atlas_img, _recortar_decorado(hoja, 0), ARBOL)
	_poner_decorado(atlas_img, _recortar_decorado(hoja, 1), ARBUSTO)
	_poner_decorado(atlas_img, _recortar_decorado(hoja, 2), ROCA)

	var ts: TileSet = TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = Vector2i(int(OrdenDibujo.TILE_ANCHO), int(OrdenDibujo.TILE_ALTO))

	var fuente: TileSetAtlasSource = TileSetAtlasSource.new()
	fuente.texture = ImageTexture.create_from_image(atlas_img)
	fuente.texture_region_size = Vector2i(SLOT_ANCHO, SLOT_ALTO)
	ts.add_source(fuente, 0)

	var terreno: Array[Vector2i] = []
	terreno.append_array(PASTO)
	terreno.append_array([TIERRA, ARENA, AGUA, BLOQUE_1, BLOQUE_2, RAMPA_X_POS, RAMPA_X_NEG, RAMPA_Y_POS, RAMPA_Y_NEG])
	for c: Vector2i in terreno:
		fuente.create_tile(c)
		fuente.get_tile_data(c, 0).texture_origin = ORIGEN_TERRENO

	# Decorado: una variante por nivel de elevación (alternative_tile = nivel) para que el
	# objeto apoye sobre la cara superior del bloque en vez de quedar hundido en él.
	var centro_slot_y: int = SLOT_ALTO / 2
	for c: Vector2i in [ARBOL, ARBUSTO, ROCA]:
		fuente.create_tile(c)
		for nivel: int in range(NIVELES_DECORADO):
			if nivel > 0:
				fuente.create_alternative_tile(c, nivel)
			var origen_y: int = ANCLA_DECORADO.y - centro_slot_y + nivel * int(OrdenDibujo.PIXELES_POR_NIVEL)
			fuente.get_tile_data(c, nivel).texture_origin = Vector2i(0, origen_y)

	_cache = ts
	return ts

# ---------------------------------------------------------------------------------------

static func _rect_celda(columna: int, fila: int) -> Rect2i:
	return Rect2i(HOJA_ORIGEN_X + columna * HOJA_PASO, fila * HOJA_ALTO_FILA, HOJA_ANCHO_TILE, HOJA_ALTO_FILA)

## Recorta un tile de terreno ajustando el rectángulo a sus píxeles opacos.
static func _recortar_terreno(hoja: Image, columna: int, fila: int) -> Image:
	var sub: Image = hoja.get_region(_rect_celda(columna, fila))
	return sub.get_region(sub.get_used_rect())

static func _recortar_decorado(hoja: Image, columna: int) -> Image:
	var rect: Rect2i = Rect2i(HOJA_ORIGEN_X + columna * HOJA_PASO, HOJA_Y_DECORADO, HOJA_ANCHO_TILE, HOJA_ALTO_DECORADO)
	var sub: Image = hoja.get_region(rect)
	return sub.get_region(sub.get_used_rect())

## Copia el recorte a su casilla del atlas, centrado en x y pegado al borde inferior (base común).
static func _poner_terreno(atlas: Image, recorte: Image, coords: Vector2i) -> void:
	var dx: int = coords.x * SLOT_ANCHO + (SLOT_ANCHO - recorte.get_width()) / 2
	var dy: int = coords.y * SLOT_ALTO + (SLOT_ALTO - recorte.get_height())
	atlas.blit_rect(recorte, Rect2i(Vector2i.ZERO, recorte.get_size()), Vector2i(dx, dy))

## Copia el decorado haciendo coincidir el centro de su sombra con ANCLA_DECORADO.
static func _poner_decorado(atlas: Image, recorte: Image, coords: Vector2i) -> void:
	var sombra_x: int = recorte.get_width() / 2
	var sombra_y: int = recorte.get_height() - SOMBRA_DECORADO
	var dx: int = coords.x * SLOT_ANCHO + ANCLA_DECORADO.x - sombra_x
	var dy: int = coords.y * SLOT_ALTO + ANCLA_DECORADO.y - sombra_y
	atlas.blit_rect(recorte, Rect2i(Vector2i.ZERO, recorte.get_size()), Vector2i(dx, dy))

## Alarga los lados de un bloque repitiendo una banda de tierra lisa (por debajo del fleco de
## pasto y por encima del borde inferior en zigzag).
static func _extender_bloque(bloque: Image, filas_extra: int) -> Image:
	var w: int = bloque.get_width()
	var h: int = bloque.get_height()
	var corte: int = h - 11
	var salida: Image = Image.create(w, h + filas_extra, false, Image.FORMAT_RGBA8)
	salida.fill(Color(0.0, 0.0, 0.0, 0.0))
	salida.blit_rect(bloque, Rect2i(0, 0, w, corte), Vector2i(0, 0))
	for i: int in range(filas_extra):
		salida.blit_rect(bloque, Rect2i(0, corte + (i % 3), w, 1), Vector2i(0, corte + i))
	salida.blit_rect(bloque, Rect2i(0, corte, w, h - corte), Vector2i(0, corte + filas_extra))
	return salida
