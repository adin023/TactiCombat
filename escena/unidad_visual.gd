class_name UnidadVisual
extends Node2D
## Representación visual de una Unidad (solo dibujo; la lógica vive en ControladorTactico).
##
## Hoja personaje_azul_rifle.png: 204 x 384 px = 6 columnas x 8 filas de 34 x 48 px.
##  - Filas: una por dirección en pantalla, en el orden S, SO, O, NO, N, NE, E, SE.
##  - Columnas 0..4: ciclo de caminata (la 0 sirve de reposo). Columna 5: pose de apuntar.

const RUTA_TEXTURA: String = "res://assets/personaje_azul_rifle.png"

enum Dir { S = 0, SO = 1, O = 2, NO = 3, N = 4, NE = 5, E = 6, SE = 7 }

const COLUMNAS: int = 6
const FILAS: int = 8
const COL_REPOSO: int = 0
const COLS_CAMINATA: int = 5
const COL_APUNTAR: int = 5

const FPS_CAMINATA: float = 10.0
const DURACION_PASO: float = 0.16

## En reposo/apuntando la suela termina en la fila ~41 de la casilla de 34 x 48; el punto de
## apoyo (centro de la huella) queda en la fila ~40, es decir 16 px sobre el centro de la casilla.
const OFFSET_PIES: Vector2 = Vector2(0.0, -16.0)
## Caja de selección con el mouse, relativa a los pies (la cabeza llega a ~36 px por encima).
const CAJA_CLIC: Rect2 = Rect2(-9.0, -37.0, 18.0, 40.0)

static var _texturas: Dictionary = {}

var sprite: Sprite2D = null
var indicador: IndicadorUnidad = null
var id_unidad: int = -1
var equipo: int = 0

var en_movimiento: bool = false
var apuntando: bool = false
var tiempo_anim: float = 0.0
var fila_actual: int = Dir.SE
var tween_movimiento: Tween = null

func configurar(u: Unidad, mapa: Mapa) -> void:
	id_unidad = u.id
	equipo = u.equipo

	if sprite == null:
		sprite = get_node_or_null("Sprite2D") as Sprite2D
		if sprite == null:
			sprite = Sprite2D.new()
			sprite.name = "Sprite2D"
			add_child(sprite)

	var tex: Texture2D = _textura_para(equipo)
	if tex != null:
		sprite.texture = tex
		sprite.hframes = COLUMNAS
		sprite.vframes = FILAS
		sprite.centered = true
		sprite.offset = OFFSET_PIES
	else:
		# Sin textura: rectángulo de color para no perder la unidad.
		var img: Image = Image.create(24, 40, false, Image.FORMAT_RGBA8)
		img.fill(Color.CORNFLOWER_BLUE if equipo == 0 else Color.INDIAN_RED)
		sprite.texture = ImageTexture.create_from_image(img)
		sprite.hframes = 1
		sprite.vframes = 1
		sprite.offset = Vector2(0.0, -20.0)  # rectángulo de respaldo de 24 x 40

	if indicador == null:
		indicador = IndicadorUnidad.new()
		indicador.name = "Indicador"
		indicador.position = Vector2(0.0, IndicadorUnidad.ALTURA)
		indicador.equipo = equipo
		sprite.add_child(indicador)
	indicador.actualizar(u.vida, u.vida_max, Cobertura.Nivel.EXPUESTA)

	# El equipo 0 empieza en la izquierda mirando hacia la derecha; el otro, al revés.
	fila_actual = Dir.SE if equipo == 0 else Dir.NO
	_aplicar_frame(COL_REPOSO, fila_actual)
	actualizar_posicion(u.celda, mapa.altura_suelo_m(u.celda))

## Textura por equipo. El equipo 1 usa la misma hoja recoloreada de azul a rojo
## (un `modulate` sobre azul solo da morado oscuro).
static func _textura_para(p_equipo: int) -> Texture2D:
	var clave: int = 0 if p_equipo == 0 else 1
	if _texturas.has(clave):
		return _texturas[clave]
	if not ResourceLoader.exists(RUTA_TEXTURA):
		return null
	var base: Texture2D = load(RUTA_TEXTURA) as Texture2D
	if base == null:
		return null
	if clave == 0:
		_texturas[clave] = base
		return base
	var img: Image = base.get_image()
	img.convert(Image.FORMAT_RGBA8)
	_tenir_rojo(img)
	var tex_rojo: Texture2D = ImageTexture.create_from_image(img)
	_texturas[clave] = tex_rojo
	return tex_rojo

## Cambia los píxeles de dominante azul a rojo; los grises (arma) y el contorno se respetan.
static func _tenir_rojo(img: Image) -> void:
	for y: int in range(img.get_height()):
		for x: int in range(img.get_width()):
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0 and c.b > c.r + 0.08:
				img.set_pixel(x, y, Color(c.b, c.g * 0.35, c.r * 0.9, c.a))

## Fila de la hoja para una dirección entre celdas (delta = destino - origen).
## Se proyecta el vector a pantalla y se redondea a la dirección de 45° más cercana; así las 8
## direcciones de la grilla (incluidas las diagonales) caen en su sprite correcto.
static func fila_hacia(delta: Vector2i) -> int:
	if delta == Vector2i.ZERO:
		return Dir.SE
	var v: Vector2 = Vector2(float(delta.x - delta.y), float(delta.x + delta.y) * 0.5)
	var grados: float = rad_to_deg(v.angle())   # 0 = derecha (E), 90 = abajo (S)
	return posmod(roundi((grados - 90.0) / 45.0), FILAS)

func _process(delta: float) -> void:
	if not en_movimiento or sprite == null or sprite.hframes <= 1:
		return
	tiempo_anim += delta * FPS_CAMINATA
	_aplicar_frame(int(floorf(tiempo_anim)) % COLS_CAMINATA, fila_actual)

func _aplicar_frame(col: int, fila: int) -> void:
	if sprite == null:
		return
	if sprite.hframes > 1 and sprite.vframes > 1:
		sprite.frame_coords = Vector2i(clampi(col, 0, sprite.hframes - 1), clampi(fila, 0, sprite.vframes - 1))

func actualizar_indicador(vida: int, vida_max: int, nivel_cobertura: int) -> void:
	if indicador != null:
		indicador.actualizar(vida, vida_max, nivel_cobertura)

func actualizar_posicion(celda: Vector2i, altura_suelo_m: float) -> void:
	position = OrdenDibujo.posicion_suelo(celda, OrdenDibujo.TipoEntidad.UNIDAD)
	if sprite != null:
		sprite.position = OrdenDibujo.desplazamiento_visual(altura_suelo_m)

func orientar_hacia(origen: Vector2i, destino: Vector2i) -> void:
	if sprite == null or origen == destino:
		return
	fila_actual = fila_hacia(destino - origen)
	var col: int = sprite.frame_coords.x
	if not en_movimiento:
		col = COL_APUNTAR if apuntando else COL_REPOSO
	_aplicar_frame(col, fila_actual)

## Gira hacia el objetivo y levanta el arma (se mantiene hasta que la unidad se mueva).
func apuntar(origen: Vector2i, destino: Vector2i) -> void:
	apuntando = true
	orientar_hacia(origen, destino)

## Caja de selección en coordenadas de mundo.
func caja_clic() -> Rect2:
	var pies: Vector2 = global_position
	if sprite != null:
		pies += sprite.position
	return Rect2(pies + CAJA_CLIC.position, CAJA_CLIC.size)

func animar_ruta(ruta: Array[Vector2i], mapa: Mapa) -> void:
	if ruta.size() <= 1:
		return
	if tween_movimiento != null and tween_movimiento.is_running():
		tween_movimiento.kill()

	en_movimiento = true
	apuntando = false
	tiempo_anim = 0.0
	tween_movimiento = create_tween()

	for i: int in range(1, ruta.size()):
		var prev: Vector2i = ruta[i - 1]
		var sig: Vector2i = ruta[i]
		var pos_suelo: Vector2 = OrdenDibujo.posicion_suelo(sig, OrdenDibujo.TipoEntidad.UNIDAD)
		var offset_altura: Vector2 = OrdenDibujo.desplazamiento_visual(mapa.altura_suelo_m(sig))

		tween_movimiento.tween_callback(func() -> void: orientar_hacia(prev, sig))
		tween_movimiento.tween_property(self, "position", pos_suelo, DURACION_PASO)
		if sprite != null:
			tween_movimiento.parallel().tween_property(sprite, "position", offset_altura, DURACION_PASO)

	tween_movimiento.tween_callback(func() -> void:
		en_movimiento = false
		tiempo_anim = 0.0
		_aplicar_frame(COL_REPOSO, fila_actual)
	)
