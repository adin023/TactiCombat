extends Node2D

@onready var tilemap: TileMapLayer = get_node_or_null("MapaVisual") as TileMapLayer
@onready var capa_cobertura: TileMapLayer = get_node_or_null("CapaCobertura") as TileMapLayer
@onready var contenedor_entidades: Node2D = get_node_or_null("ContenedorEntidades") as Node2D
@onready var overlay: Node2D = get_node_or_null("OverlayTactico") as Node2D
@onready var camara: Camera2D = get_node_or_null("Camera2D") as Camera2D

## Si es true (por defecto) y nadie inyecta un controlador, la escena genera un mapa aleatorio
## propio ("modo libre"). MapaRun lo pone en false antes de añadir la escena al árbol.
var iniciar_libre: bool = true
## Texto extra para el encabezado (la campaña pone aquí "Etapa 3/7 · Élite").
var contexto: String = ""

var ctrl := ControladorTactico.new()
var mapa: Mapa
var nodos_unidades: Dictionary = {}

var unidad_seleccionada_id: int = -1
var modo_actual: Constantes.ModoDisparo = Constantes.ModoDisparo.SIMPLE
var celdas_alcanzables: Dictionary = {}
var preview_disparo: Dictionary = {}
var trazas_activas: Array[Dictionary] = []
## celda -> Cobertura.Nivel que tendría la unidad seleccionada en cada celda alcanzable.
var cobertura_celdas: Dictionary = {}
## Efectos breves de coberturas destruidas: { "celda": Vector2i, "t0": int (ms) }.
var efectos_cobertura: Array[Dictionary] = []

var es_modo_libre: bool = false
var label_info: Label = null
var label_seleccion: Label = null
var botones_modo: Dictionary = {}
var btn_terminar_turno: Button = null
var btn_deseleccionar: Button = null
var btn_sig_unidad: Button = null
var btn_nuevo_mapa: Button = null

func _ready() -> void:
	randomize()
	# TileMapLayer.map_to_local() devuelve el CENTRO de la celda (la celda 0,0 queda en
	# (16, 8)), mientras que OrdenDibujo.posicion_suelo() la pone en (0, 0). Se compensa
	# moviendo las capas de tiles para que terreno, unidades y grilla coincidan.
	var desfase: Vector2 = -Vector2(OrdenDibujo.TILE_ANCHO, OrdenDibujo.TILE_ALTO) * 0.5
	if tilemap != null:
		tilemap.y_sort_enabled = true
		tilemap.position = desfase
	if capa_cobertura != null:
		capa_cobertura.y_sort_enabled = true
		capa_cobertura.position = desfase
	if contenedor_entidades != null:
		contenedor_entidades.y_sort_enabled = true
	_construir_hud_mouse()
	if iniciar_libre and ctrl.unidades.is_empty() and tilemap != null:
		es_modo_libre = true
		if btn_nuevo_mapa != null:
			btn_nuevo_mapa.visible = true
		_iniciar_escenario_aleatorio_libre()

func _iniciar_escenario_aleatorio_libre() -> void:
	var semilla_random: int = randi()
	var ancho: int = randi_range(11, 15)
	var alto: int = randi_range(9, 12)
	var gen: Dictionary = GeneradorMapa.generar_encuentro(semilla_random, ancho, alto, randi_range(1, 3))
	var spawns_j: Array[Vector2i] = gen["spawns_jugador"]
	var spawns_e: Array[Vector2i] = gen["spawns_enemigos"]

	var unidades_nuevas: Array[Unidad] = []
	var nombres_j: Array[String] = ["Vanguardia", "Tirador", "Apoyo"]
	for i: int in range(mini(3, spawns_j.size())):
		unidades_nuevas.append(Unidad.new(i + 1, 0, spawns_j[i], nombres_j[i]))
	for i: int in range(spawns_e.size()):
		unidades_nuevas.append(Unidad.new(100 + i, 1, spawns_e[i], "Hostil-%d" % (i + 1)))

	var ctrl_local := ControladorTactico.new()
	ctrl_local.iniciar(gen["mapa"], unidades_nuevas, semilla_random)
	cargar_desde_run(ctrl_local)

func _boton(texto: String, tooltip: String = "") -> Button:
	var btn := Button.new()
	btn.text = texto
	btn.tooltip_text = tooltip
	# Sin foco: así ESPACIO/ENTER y 1-2-3 siempre llegan a _unhandled_input.
	btn.focus_mode = Control.FOCUS_NONE
	return btn

func _construir_hud_mouse() -> void:
	var hud: CanvasLayer = get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		hud = CanvasLayer.new()
		hud.name = "HUD"
		add_child(hud)

	var panel_top := PanelContainer.new()
	panel_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.add_child(panel_top)

	var margen_top := MarginContainer.new()
	margen_top.add_theme_constant_override("margin_left", 12)
	margen_top.add_theme_constant_override("margin_right", 12)
	margen_top.add_theme_constant_override("margin_top", 8)
	margen_top.add_theme_constant_override("margin_bottom", 8)
	panel_top.add_child(margen_top)

	var caja_top := VBoxContainer.new()
	caja_top.add_theme_constant_override("separation", 2)
	margen_top.add_child(caja_top)

	label_info = Label.new()
	label_info.text = "Preparando combate..."
	label_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja_top.add_child(label_info)

	label_seleccion = Label.new()
	label_seleccion.add_theme_font_size_override("font_size", 13)
	label_seleccion.modulate = Color(1.0, 1.0, 1.0, 0.85)
	label_seleccion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja_top.add_child(label_seleccion)

	caja_top.add_child(_construir_leyenda_cobertura())

	# La barra inferior es un HFlowContainer que crece hacia arriba: si los botones no caben
	# en una línea (ventana angosta) se parten en otra en vez de salirse de la pantalla.
	var panel_bottom := PanelContainer.new()
	panel_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.add_child(panel_bottom)

	var margen_bot := MarginContainer.new()
	margen_bot.add_theme_constant_override("margin_left", 12)
	margen_bot.add_theme_constant_override("margin_right", 12)
	margen_bot.add_theme_constant_override("margin_top", 8)
	margen_bot.add_theme_constant_override("margin_bottom", 8)
	panel_bottom.add_child(margen_bot)

	var barra := HFlowContainer.new()
	barra.add_theme_constant_override("h_separation", 8)
	barra.add_theme_constant_override("v_separation", 6)
	margen_bot.add_child(barra)

	var teclas: Dictionary = {
		Constantes.ModoDisparo.SIMPLE: "1",
		Constantes.ModoDisparo.RAFAGA: "2",
		Constantes.ModoDisparo.PRECISION: "3"
	}
	for modo_key: int in [Constantes.ModoDisparo.SIMPLE, Constantes.ModoDisparo.RAFAGA, Constantes.ModoDisparo.PRECISION]:
		var cfg: Dictionary = Constantes.MODOS[modo_key]
		var btn: Button = _boton("%s (%d UT)" % [String(cfg["nombre"]), int(cfg["ut"])], "Tecla %s" % String(teclas[modo_key]))
		btn.toggle_mode = true
		btn.pressed.connect(func() -> void: _seleccionar_modo(modo_key as Constantes.ModoDisparo))
		barra.add_child(btn)
		botones_modo[modo_key] = btn

	btn_sig_unidad = _boton("Siguiente unidad")
	btn_sig_unidad.pressed.connect(_seleccionar_siguiente_unidad)
	barra.add_child(btn_sig_unidad)

	btn_deseleccionar = _boton("Deseleccionar", "Tecla ESC / clic derecho")
	btn_deseleccionar.pressed.connect(_limpiar_seleccion)
	barra.add_child(btn_deseleccionar)

	var btn_zoom_in := _boton("Zoom +", "Rueda del mouse")
	btn_zoom_in.pressed.connect(func() -> void:
		if camara != null and camara.has_method("acercar"):
			camara.call("acercar")
	)
	barra.add_child(btn_zoom_in)

	var btn_zoom_out := _boton("Zoom -", "Rueda del mouse")
	btn_zoom_out.pressed.connect(func() -> void:
		if camara != null and camara.has_method("alejar"):
			camara.call("alejar")
	)
	barra.add_child(btn_zoom_out)

	btn_nuevo_mapa = _boton("Nuevo mapa")
	btn_nuevo_mapa.visible = false
	btn_nuevo_mapa.pressed.connect(_iniciar_escenario_aleatorio_libre)
	barra.add_child(btn_nuevo_mapa)

	btn_terminar_turno = _boton("Terminar turno", "Tecla ESPACIO / ENTER")
	btn_terminar_turno.pressed.connect(_on_btn_terminar_turno_pressed)
	barra.add_child(btn_terminar_turno)

	_actualizar_estado_botones_modo()

## Leyenda: cuadrito de color + nombre de cada nivel de cobertura.
func _construir_leyenda_cobertura() -> HFlowContainer:
	var caja := HFlowContainer.new()
	caja.add_theme_constant_override("h_separation", 14)
	var titulo := Label.new()
	titulo.text = "Cobertura:"
	titulo.add_theme_font_size_override("font_size", 13)
	caja.add_child(titulo)
	for nivel: int in [Cobertura.Nivel.EXPUESTA, Cobertura.Nivel.PARCIAL, Cobertura.Nivel.FUERTE, Cobertura.Nivel.OCULTA]:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 5)
		var cuadro := ColorRect.new()
		cuadro.color = Cobertura.color(nivel)
		cuadro.custom_minimum_size = Vector2(10, 10)
		cuadro.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(cuadro)
		var txt := Label.new()
		txt.text = Cobertura.nombre(nivel)
		txt.add_theme_font_size_override("font_size", 13)
		item.add_child(txt)
		caja.add_child(item)
	return caja

func _seleccionar_modo(nuevo_modo: Constantes.ModoDisparo) -> void:
	modo_actual = nuevo_modo
	_actualizar_estado_botones_modo()
	var cfg: Dictionary = Constantes.MODOS[modo_actual]
	if label_info != null:
		label_info.text = "Modo activo: %s (%d UT)" % [String(cfg["nombre"]), int(cfg["ut"])]
	_actualizar_texto_seleccion()

func _actualizar_estado_botones_modo() -> void:
	for k: int in botones_modo:
		var btn: Button = botones_modo[k] as Button
		btn.button_pressed = (k == int(modo_actual))

func _seleccionar_unidad(u: Unidad) -> void:
	unidad_seleccionada_id = u.id
	celdas_alcanzables = ctrl.consultar_alcance(u.id)["costos"]
	_calcular_cobertura_celdas()
	if label_info != null:
		label_info.text = "%s (%s) | PV: %d/%d | UT: %d/%d" % [u.nombre, u.rol, u.vida, u.vida_max, u.ut, u.ut_max]
	_actualizar_texto_seleccion()
	if overlay != null:
		overlay.queue_redraw()

## Cobertura que tendría la unidad seleccionada en cada celda a la que puede llegar (y en la actual).
func _calcular_cobertura_celdas() -> void:
	cobertura_celdas.clear()
	var u: Unidad = ctrl.obtener_unidad(unidad_seleccionada_id)
	if u == null or not u.esta_viva():
		return
	var enemigos: Array[Vector2i] = ctrl.celdas_enemigas_de(u.equipo)
	cobertura_celdas[u.celda] = int(Cobertura.evaluar_celda(mapa, u.celda, enemigos, u.bono_cobertura_m)["nivel"])
	for celda: Vector2i in celdas_alcanzables:
		cobertura_celdas[celda] = int(Cobertura.evaluar_celda(mapa, celda, enemigos, u.bono_cobertura_m)["nivel"])

func _actualizar_texto_seleccion() -> void:
	if label_seleccion == null:
		return
	var u: Unidad = ctrl.obtener_unidad(unidad_seleccionada_id)
	if u == null:
		label_seleccion.text = "Haz clic en uno de tus soldados (azules). Clic en una celda coloreada = mover. Clic en un enemigo = disparar. Colores = cobertura que tendrías allí."
		return
	var nivel: int = int(cobertura_celdas.get(u.celda, Cobertura.Nivel.EXPUESTA))
	label_seleccion.text = "Cobertura actual: %s | Puntería x%.2f | Precisión x%.2f | Bono de cobertura +%.2f m | Modo: %s" % [
		Cobertura.nombre(nivel), u.punteria, u.precision_arma, u.bono_cobertura_m, String(Constantes.MODOS[modo_actual]["nombre"])
	]

## Barras de vida y escudos de cobertura de todas las unidades vivas.
func _refrescar_indicadores() -> void:
	for u: Unidad in ctrl.unidades:
		var nodo: UnidadVisual = nodos_unidades.get(u.id) as UnidadVisual
		if nodo == null:
			continue
		if not u.esta_viva():
			nodo.visible = false
			continue
		var cob: Dictionary = Cobertura.evaluar_celda(mapa, u.celda, ctrl.celdas_enemigas_de(u.equipo), u.bono_cobertura_m)
		nodo.actualizar_indicador(u.vida, u.vida_max, int(cob["nivel"]))

func _seleccionar_siguiente_unidad() -> void:
	if ctrl.equipo_activo() != 0 or ctrl.partida_finalizada:
		return
	var aliadas: Array[Unidad] = []
	for u: Unidad in ctrl.unidades:
		if u.esta_viva() and u.equipo == 0:
			aliadas.append(u)
	if aliadas.is_empty():
		return

	var idx_sig: int = 0
	for i: int in range(aliadas.size()):
		if aliadas[i].id == unidad_seleccionada_id:
			idx_sig = (i + 1) % aliadas.size()
			break
	var u_sel: Unidad = aliadas[idx_sig]
	_seleccionar_unidad(u_sel)
	if camara != null:
		camara.position = OrdenDibujo.posicion_suelo(u_sel.celda, OrdenDibujo.TipoEntidad.UNIDAD) \
			+ OrdenDibujo.desplazamiento_visual(mapa.altura_suelo_m(u_sel.celda))

func _limpiar_seleccion() -> void:
	unidad_seleccionada_id = -1
	celdas_alcanzables.clear()
	cobertura_celdas.clear()
	preview_disparo.clear()
	_actualizar_texto_seleccion()
	if overlay != null:
		overlay.queue_redraw()

func cargar_desde_run(ctrl_inyectado: ControladorTactico) -> void:
	ctrl = ctrl_inyectado
	mapa = ctrl.mapa
	trazas_activas.clear()
	_limpiar_seleccion()
	_asegurar_tileset()
	_pintar_mapa_isometrico()

	if not ctrl.turno_iniciado.is_connected(_on_turno_iniciado):
		ctrl.turno_iniciado.connect(_on_turno_iniciado)
		ctrl.unidad_movida.connect(_on_unidad_movida)
		ctrl.disparo_resuelto.connect(_on_disparo_resuelto)
		ctrl.partida_terminada.connect(_on_partida_terminada)
		ctrl.cobertura_danada.connect(_on_cobertura_danada)

	efectos_cobertura.clear()
	_instanciar_visuales(ctrl.unidades)
	_refrescar_indicadores()
	if camara != null:
		var centro_celda := Vector2i(mapa.ancho / 2, mapa.alto / 2)
		camara.position = OrdenDibujo.posicion_suelo(centro_celda, OrdenDibujo.TipoEntidad.SUELO)
	_on_turno_iniciado(ctrl.equipo_activo(), ctrl.turno_actual)

func _asegurar_tileset() -> void:
	var ts: TileSet = TilesetPradera.crear()
	if ts == null:
		return
	if tilemap != null:
		tilemap.tile_set = ts
	if capa_cobertura != null:
		capa_cobertura.tile_set = ts

func _pintar_mapa_isometrico() -> void:
	if tilemap == null:
		return
	tilemap.clear()
	if capa_cobertura != null:
		capa_cobertura.clear()

	var rng: RandomNumberGenerator = Azar.rng_campana(ctrl.semilla_inicial, 0, "DECORACION_VISUAL")

	for y: int in range(mapa.alto):
		for x: int in range(mapa.ancho):
			var c := Vector2i(x, y)
			var nivel: int = mapa.get_nivel(c)
			var cob: float = mapa.get_cobertura(c)
			var rampa: int = mapa.get_rampa(c)
			var tipo_t: int = mapa.get_tipo_terreno(c)

			# 1. Suelo, camino, elevaciones y rampas
			var atlas_suelo: Vector2i = TilesetPradera.PASTO[0]
			if rampa > 0:
				atlas_suelo = TilesetPradera.RAMPA_X_POS if rampa == 1 else TilesetPradera.RAMPA_X_NEG
			elif nivel >= 2:
				atlas_suelo = TilesetPradera.BLOQUE_2
			elif nivel == 1:
				atlas_suelo = TilesetPradera.BLOQUE_1
			elif tipo_t == 1:
				atlas_suelo = TilesetPradera.TIERRA
			else:
				var roll: float = rng.randf()
				if roll < 0.70:
					atlas_suelo = TilesetPradera.PASTO[0]
				elif roll < 0.88:
					atlas_suelo = TilesetPradera.PASTO[2]
				else:
					atlas_suelo = TilesetPradera.PASTO[1]   # pasto con flores, poco frecuente
			tilemap.set_cell(c, 0, atlas_suelo)

			# 2. Coberturas según su tipo (arbusto, roca o árbol). La variante alternativa del tile
			#    (= nivel) las apoya sobre el bloque.
			if capa_cobertura != null and cob > 0.001:
				var atlas_cob: Vector2i = TilesetPradera.ARBOL
				match mapa.get_tipo_cobertura(c):
					Constantes.TipoCobertura.ARBUSTO:
						atlas_cob = TilesetPradera.ARBUSTO
					Constantes.TipoCobertura.ROCA:
						atlas_cob = TilesetPradera.ROCA
				capa_cobertura.set_cell(c, 0, atlas_cob, clampi(nivel, 0, TilesetPradera.NIVELES_DECORADO - 1))

func _instanciar_visuales(lista: Array[Unidad]) -> void:
	if contenedor_entidades == null:
		return
	for child: Node in contenedor_entidades.get_children():
		child.queue_free()
	nodos_unidades.clear()

	for u: Unidad in lista:
		var nodo := UnidadVisual.new()
		contenedor_entidades.add_child(nodo)
		nodo.configurar(u, mapa)
		nodos_unidades[u.id] = nodo

# ------------------------------------------------------------------ entrada del jugador

func _unhandled_input(event: InputEvent) -> void:
	if ctrl.equipo_activo() != 0 or ctrl.partida_finalizada or tilemap == null:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var ke: InputEventKey = event as InputEventKey
		match ke.keycode:
			KEY_1:
				_seleccionar_modo(Constantes.ModoDisparo.SIMPLE)
			KEY_2:
				_seleccionar_modo(Constantes.ModoDisparo.RAFAGA)
			KEY_3:
				_seleccionar_modo(Constantes.ModoDisparo.PRECISION)
			KEY_SPACE, KEY_ENTER:
				ctrl.terminar_turno()
				return
			KEY_ESCAPE:
				_limpiar_seleccion()
				return

	if event is InputEventMouseMotion:
		_actualizar_hover()
	elif event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_manejar_clic_izquierdo()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_limpiar_seleccion()

## Unidad viva bajo el cursor: primero por la silueta del sprite (lo que el jugador ve) y, si no
## hay ninguna, por la celda del suelo. Con varias gana la más cercana a la cámara.
func _unidad_bajo_cursor() -> Unidad:
	var p: Vector2 = get_global_mouse_position()
	var mejor: Unidad = null
	var mejor_y: float = -INF
	for u: Unidad in ctrl.unidades:
		if not u.esta_viva():
			continue
		var nodo: UnidadVisual = nodos_unidades.get(u.id) as UnidadVisual
		if nodo == null or not nodo.visible:
			continue
		if nodo.caja_clic().has_point(p) and nodo.global_position.y > mejor_y:
			mejor = u
			mejor_y = nodo.global_position.y
	if mejor != null:
		return mejor
	var celda: Vector2i = _celda_bajo_cursor()
	for u: Unidad in ctrl.unidades:
		if u.esta_viva() and u.celda == celda:
			return u
	return null

## Celda bajo el cursor teniendo en cuenta la altura del terreno.
func _celda_bajo_cursor() -> Vector2i:
	return OrdenDibujo.celda_bajo_punto(mapa, to_local(get_global_mouse_position()))

func _actualizar_hover() -> void:
	preview_disparo.clear()
	if unidad_seleccionada_id == -1:
		if overlay != null:
			overlay.queue_redraw()
		return

	var u: Unidad = _unidad_bajo_cursor()
	if u != null and u.equipo != 0:
		preview_disparo = ctrl.consultar_disparo(unidad_seleccionada_id, u.id)
		if label_info != null:
			if bool(preview_disparo.get("valido", false)):
				var modos: Dictionary = preview_disparo["modos"]
				var info: Dictionary = modos[modo_actual]
				var metrica: String = "%.1f%% por proyectil" % (float(info["probabilidad_proyectil"]) * 100.0)
				if modo_actual == Constantes.ModoDisparo.RAFAGA:
					metrica = "%.2f impactos esperados" % float(info["impactos_esperados"])
				var cob_m: float = float(preview_disparo["cobertura_efectiva"])
				var nivel_obj: int = Cobertura.nivel_desde_fraccion(cob_m / Constantes.ALTURA_SILUETA)
				label_info.text = "%s: %s (%d UT) | %s | Cobertura del objetivo: %s (%.2f m)" % [
					u.nombre, String(info["nombre"]), int(info["ut"]), metrica, Cobertura.nombre(nivel_obj), cob_m
				]
			else:
				label_info.text = "%s: sin línea de tiro" % u.nombre
	else:
		var celda_h: Vector2i = _celda_bajo_cursor()
		if celdas_alcanzables.has(celda_h) and label_info != null:
			label_info.text = "Celda %s: cuesta %d UT | Cobertura allí: %s" % [
				str(celda_h), int(celdas_alcanzables[celda_h]), Cobertura.nombre(int(cobertura_celdas.get(celda_h, 0)))
			]
	if overlay != null:
		overlay.queue_redraw()

func _manejar_clic_izquierdo() -> void:
	var u_cursor: Unidad = _unidad_bajo_cursor()

	if u_cursor != null and u_cursor.equipo == 0:
		_seleccionar_unidad(u_cursor)
		return

	if unidad_seleccionada_id == -1:
		return

	if u_cursor != null:
		if not ctrl.disparar(unidad_seleccionada_id, u_cursor.id, modo_actual):
			var ev: Dictionary = ctrl.consultar_disparo(unidad_seleccionada_id, u_cursor.id)
			if label_info != null:
				label_info.text = "No se puede disparar: sin línea de tiro" if not bool(ev.get("valido", false)) else "UT insuficientes para ese modo"
		return

	var celda: Vector2i = _celda_bajo_cursor()
	if celdas_alcanzables.has(celda):
		ctrl.mover(unidad_seleccionada_id, celda)

# ------------------------------------------------------------------ señales del controlador

func _on_turno_iniciado(equipo: int, num_turno: int) -> void:
	_limpiar_seleccion()
	_refrescar_indicadores()
	if btn_terminar_turno != null:
		btn_terminar_turno.disabled = (equipo != 0)
	if label_info != null:
		label_info.text = "%sTurno %d - %s | Escenario: %s" % [
			(contexto + " | ") if contexto != "" else "", num_turno, "Tu turno" if equipo == 0 else "Turno enemigo...", mapa.nombre_arquetipo
		]

	if equipo == 1:
		var ctrl_del_turno: ControladorTactico = ctrl
		await get_tree().create_timer(0.4).timeout
		# Si mientras tanto se cargó otro mapa o terminó la partida, no se juega este turno.
		if ctrl_del_turno != ctrl or ctrl.partida_finalizada or ctrl.equipo_activo() != 1:
			return
		IABasica.ejecutar_turno(ctrl)

func _on_unidad_movida(id_u: int, ruta: Array[Vector2i], ut_restantes: int) -> void:
	var nodo: UnidadVisual = nodos_unidades.get(id_u) as UnidadVisual
	if nodo != null:
		nodo.animar_ruta(ruta, mapa)

	# Solo se actualizan resaltados y texto si es la unidad del jugador que está seleccionada
	# (antes, cada movimiento enemigo pintaba el alcance del enemigo en pantalla).
	if id_u == unidad_seleccionada_id:
		celdas_alcanzables = ctrl.consultar_alcance(id_u)["costos"]
		_calcular_cobertura_celdas()
		_actualizar_texto_seleccion()
		if label_info != null:
			label_info.text = "UT restantes: %d" % ut_restantes
	_refrescar_indicadores()
	if overlay != null:
		overlay.queue_redraw()

func _on_disparo_resuelto(res: Dictionary) -> void:
	var id_atk: int = int(res["atacante"])
	var atk: Unidad = ctrl.obtener_unidad(id_atk)
	var obj: Unidad = ctrl.obtener_unidad(int(res["objetivo"]))
	var nodo_atk: UnidadVisual = nodos_unidades.get(id_atk) as UnidadVisual
	# Todos los disparos (también los de la IA) giran al tirador hacia su objetivo.
	if nodo_atk != null and atk != null and obj != null:
		nodo_atk.apuntar(atk.celda, obj.celda)

	trazas_activas = res["traza"]
	if label_info != null:
		label_info.text = "Impactos: %d | Daño: %d | UT restantes: %d" % [
			int(res["impactos"]), int(res["dano"]), atk.ut if atk != null else 0
		]
	if int(res["vida_restante"]) <= 0:
		var nodo_obj: UnidadVisual = nodos_unidades.get(int(res["objetivo"])) as UnidadVisual
		if nodo_obj != null:
			nodo_obj.visible = false
	# Gastar UT reduce el alcance de movimiento: se refresca el resaltado de la unidad elegida.
	if id_atk == unidad_seleccionada_id and ctrl.equipo_activo() == 0:
		celdas_alcanzables = ctrl.consultar_alcance(id_atk)["costos"]
		_calcular_cobertura_celdas()
	_refrescar_indicadores()
	if overlay != null:
		overlay.queue_redraw()

## Una cobertura recibió impactos; si se rompió desaparece del mapa y cambia la protección de todos.
func _on_cobertura_danada(celda: Vector2i, _hp: int, destruida: bool) -> void:
	if destruida:
		if capa_cobertura != null:
			capa_cobertura.erase_cell(celda)
		efectos_cobertura.append({ "celda": celda, "t0": Time.get_ticks_msec() })
		if unidad_seleccionada_id != -1 and ctrl.equipo_activo() == 0:
			celdas_alcanzables = ctrl.consultar_alcance(unidad_seleccionada_id)["costos"]
			_calcular_cobertura_celdas()
		_refrescar_indicadores()
	if overlay != null:
		overlay.queue_redraw()

func _on_partida_terminada(ganador: int) -> void:
	if btn_terminar_turno != null:
		btn_terminar_turno.disabled = true
	if label_info != null:
		match ganador:
			0:
				label_info.text = "¡Victoria!"
			1:
				label_info.text = "Derrota: tu equipo fue eliminado"
			_:
				label_info.text = "Empate: no quedan unidades"

func _on_btn_terminar_turno_pressed() -> void:
	if ctrl.equipo_activo() == 0 and not ctrl.partida_finalizada:
		ctrl.terminar_turno()
