extends Node2D
## Capa de dibujo táctico: grilla, celdas alcanzables, previsualización y trazas de disparo.
## Todo se dibuja a la altura real de cada celda (si no, sobre colinas quedaría desalineado).

@onready var batalla: Node2D = get_parent()

func _draw() -> void:
	if batalla == null or batalla.mapa == null:
		return

	var m: Mapa = batalla.mapa

	# Grilla sutil para no tapar el arte del tileset
	for y: int in range(m.alto):
		for x: int in range(m.ancho):
			var pts: PackedVector2Array = _rombo_celda(m, Vector2i(x, y))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1.0, 1.0, 1.0, 0.12), 1.0)

	# Alcance: cada celda se tiñe según la cobertura que tendría allí la unidad seleccionada
	# (relleno tenue + contorno + escudo) para poder elegir dónde ponerse de un vistazo.
	for celda: Vector2i in batalla.celdas_alcanzables:
		var rombo: PackedVector2Array = _rombo_celda(m, celda)
		var nivel: int = int(batalla.cobertura_celdas.get(celda, -1))
		var col: Color = Color(0.25, 0.75, 1.0) if nivel < 0 else Cobertura.color(nivel)
		draw_colored_polygon(rombo, Color(col.r, col.g, col.b, 0.20))
		draw_polyline(rombo + PackedVector2Array([rombo[0]]), Color(col.r, col.g, col.b, 0.70), 1.0)
		# El escudo solo marca las celdas realmente seguras, para no llenar el mapa de iconos.
		if nivel >= Cobertura.Nivel.FUERTE:
			IconoCobertura.dibujar(self, _centro_celda(m, celda), nivel)

	# Marcador de la unidad seleccionada
	if batalla.unidad_seleccionada_id != -1:
		var sel: Unidad = batalla.ctrl.obtener_unidad(batalla.unidad_seleccionada_id)
		if sel != null and sel.esta_viva():
			var r_sel: PackedVector2Array = _rombo_celda(m, sel.celda)
			draw_polyline(r_sel + PackedVector2Array([r_sel[0]]), Color(1.0, 0.9, 0.2, 0.95), 1.5)

	_dibujar_resistencia_coberturas(m)
	_dibujar_efectos(m)

	if bool(batalla.preview_disparo.get("valido", false)):
		var p_origen: Vector2 = OrdenDibujo.proyectar(batalla.preview_disparo["origen_3d"])
		var p_fin: Vector2 = OrdenDibujo.proyectar(batalla.preview_disparo["punto_de_mira_3d"])
		draw_line(p_origen, p_fin, Color.YELLOW, 1.0)

	for t: Dictionary in batalla.trazas_activas:
		var p1: Vector2 = OrdenDibujo.proyectar(t["traza_inicio"])
		var p2: Vector2 = OrdenDibujo.proyectar(t["traza_fin"])
		var col: Color = Color.LIME_GREEN if bool(t["impacto"]) else Color.ORANGE_RED
		draw_line(p1, p2, col, 1.0)
		draw_circle(p2, 1.5, col)

func _process(_delta: float) -> void:
	# Mientras haya efectos de coberturas rotas hay que redibujar cada fotograma.
	if batalla != null and not batalla.efectos_cobertura.is_empty():
		queue_redraw()

func _centro_celda(m: Mapa, c: Vector2i) -> Vector2:
	return OrdenDibujo.posicion_suelo(c, OrdenDibujo.TipoEntidad.SUELO) + OrdenDibujo.desplazamiento_visual(m.altura_suelo_m(c))

## Barra de resistencia sobre las coberturas dañadas (las intactas no la muestran).
func _dibujar_resistencia_coberturas(m: Mapa) -> void:
	for y: int in range(m.alto):
		for x: int in range(m.ancho):
			var c := Vector2i(x, y)
			var tipo: int = m.get_tipo_cobertura(c)
			if tipo == 0 or not Constantes.COBERTURAS.has(tipo):
				continue
			var hp_max: int = int(Constantes.COBERTURAS[tipo]["hp"])
			var hp: int = m.get_cobertura_hp(c)
			if hp >= hp_max:
				continue
			var arriba: Vector2 = _centro_celda(m, c) + OrdenDibujo.desplazamiento_visual(m.get_cobertura(c)) + Vector2(0.0, -4.0)
			var ratio: float = clampf(float(hp) / float(hp_max), 0.0, 1.0)
			draw_rect(Rect2(arriba.x - 8.5, arriba.y - 1.5, 17.0, 4.0), Color(0.04, 0.05, 0.08, 0.9))
			draw_rect(Rect2(arriba.x - 7.5, arriba.y - 0.5, 15.0 * ratio, 2.0), Color(1.0, 0.65, 0.15))

## Anillo que se expande y se desvanece donde se rompió una cobertura.
func _dibujar_efectos(m: Mapa) -> void:
	var ahora: int = Time.get_ticks_msec()
	var vivos: Array[Dictionary] = []
	for e: Dictionary in batalla.efectos_cobertura:
		var edad: float = float(ahora - int(e["t0"])) / 550.0
		if edad >= 1.0:
			continue
		vivos.append(e)
		var centro: Vector2 = _centro_celda(m, e["celda"]) + Vector2(0.0, -6.0)
		var radio: float = 4.0 + 14.0 * edad
		draw_arc(centro, radio, 0.0, TAU, 24, Color(1.0, 0.75, 0.3, 1.0 - edad), 2.0)
		draw_arc(centro, radio * 0.6, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.7 * (1.0 - edad)), 1.0)
	batalla.efectos_cobertura = vivos

## Rombo de la cara superior de una celda, a su altura.
func _rombo_celda(m: Mapa, c: Vector2i) -> PackedVector2Array:
	var centro: Vector2 = OrdenDibujo.posicion_suelo(c, OrdenDibujo.TipoEntidad.SUELO) \
		+ OrdenDibujo.desplazamiento_visual(m.altura_suelo_m(c))
	var hw: float = OrdenDibujo.TILE_ANCHO * 0.5
	var hh: float = OrdenDibujo.TILE_ALTO * 0.5
	return PackedVector2Array([
		centro + Vector2(0.0, -hh),
		centro + Vector2(hw, 0.0),
		centro + Vector2(0.0, hh),
		centro + Vector2(-hw, 0.0)
	])
