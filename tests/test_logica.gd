extends SceneTree

var fallos: int = 0

func _init() -> void:
	print("=== Iniciando pruebas POC-TAC-01 ===")
	_test_probabilidad_erf()
	_test_visibilidad_cobertura()
	_test_movimiento_ut()
	_test_determinismo_replay()
	_test_mapas_sin_acantilados()
	_test_mapas_conectados()
	_test_proyeccion_y_seleccion_isometrica()
	_test_direcciones_sprite()
	_test_assets_coinciden_con_el_codigo()
	_test_niveles_de_cobertura()
	_test_cobertura_destructible()
	_test_mapa_clonado_es_independiente()
	_test_estadisticas_multiplicativas()
	_test_estructura_del_mapa_de_ruta()
	_test_tienda_determinista()
	_test_compras()
	_test_descuento_y_reliquias()
	_test_reroll_de_tienda()
	_test_recompensa_se_reclama_una_vez()
	_test_muerte_permanente_y_botin()
	_test_fin_de_campana()
	_test_campana_completa_determinista()
	
	print("Fallos: %d" % fallos)
	quit(1 if fallos > 0 else 0)

func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		printerr("[FALLO] ", msg)
		fallos += 1

func _assert_approx(a: float, b: float, tol: float, msg: String) -> void:
	if absf(a - b) > tol:
		printerr("[FALLO] %s (esperado: %f, obtenido: %f)" % [msg, b, a])
		fallos += 1

func _test_probabilidad_erf() -> void:
	_assert_approx(Probabilidad.erf(0.0), 0.0, 1e-6, "erf(0) debe ser 0")
	_assert_approx(Probabilidad.erf(1.0), 0.84270079, 1e-5, "erf(1) debe ser ~0.8427")
	var sigma: float = Probabilidad.calcular_sigma_lin(10.0, 1.0, 1.0, 1.0)
	_assert_approx(sigma, 0.10925, 1e-5, "sigma_lin a 10m")

func _test_visibilidad_cobertura() -> void:
	var m := Mapa.new(10, 10)
	m.coberturas[0 * 10 + 4] = 1.2
	var los: Dictionary = Visibilidad.evaluar_los(m, Vector2i(0, 0), Vector2i(5, 0))
	_assert_true(bool(los["visible"]), "Objetivo tras cobertura de 1.2m debe ser visible")
	_assert_approx(float(los["ha"]), 0.3, 0.05, "Semialtura visible ha debe rondar 0.3m")

func _test_movimiento_ut() -> void:
	var m := Mapa.new(10, 10)
	m.niveles[0 * 10 + 1] = 1
	var alc: Dictionary = Movimiento.calcular_alcance(m, Vector2i(0, 0), 10, {})
	var costos: Dictionary = alc["costos"]
	_assert_true(int(costos.get(Vector2i(1, 0), -1)) == 6, "Subir 1 nivel ortogonal cuesta 6 UT")

func _test_determinismo_replay() -> void:
	var m := Mapa.new(10, 10)
	var u1 := Unidad.new(1, 0, Vector2i(1, 1))
	var u2 := Unidad.new(2, 1, Vector2i(6, 1))
	
	var c1 := ControladorTactico.new()
	c1.iniciar(m, [u1.clonar(), u2.clonar()], 99999)
	c1.mover(1, Vector2i(2, 1))
	c1.disparar(1, 2, Constantes.ModoDisparo.RAFAGA)
	c1.terminar_turno()
	
	var c2: ControladorTactico = ControladorTactico.reproducir(m, [u1.clonar(), u2.clonar()], 99999, c1.registro)
	_assert_true(c1.hash_estado() == c2.hash_estado(), "El replay debe producir el mismo hash de estado")

## Regresión: _suavizar_desniveles solo miraba a la vecina de la izquierda y quedaban saltos de 2+
## niveles (infranqueables) entre celdas contiguas.
func _test_mapas_sin_acantilados() -> void:
	var saltos: int = 0
	for semilla: int in range(300):
		var gen: Dictionary = GeneradorMapa.generar_encuentro(semilla, 11 + semilla % 5, 9 + semilla % 4, 1 + semilla % 3)
		var m: Mapa = gen["mapa"]
		for y: int in range(m.alto):
			for x: int in range(m.ancho):
				for d: Vector2i in Movimiento.DIRS:
					var v: Vector2i = Vector2i(x, y) + d
					if m.en_limites(v) and absi(m.get_nivel(v) - m.get_nivel(Vector2i(x, y))) >= 2:
						saltos += 1
	_assert_true(saltos == 0, "No debe haber saltos de 2+ niveles entre celdas vecinas (hubo %d)" % saltos)

## Regresión: en el Bosque, las coberturas podían formar un muro que encerraba a un bando.
func _test_mapas_conectados() -> void:
	var aislados: int = 0
	for semilla: int in range(600):
		var gen: Dictionary = GeneradorMapa.generar_encuentro(semilla, 11 + semilla % 5, 9 + semilla % 4, 1 + semilla % 5)
		var m: Mapa = gen["mapa"]
		var sj: Array[Vector2i] = gen["spawns_jugador"]
		var costos: Dictionary = Movimiento.calcular_alcance(m, sj[0], 99999, {})["costos"]
		for e: Vector2i in gen["spawns_enemigos"]:
			if not costos.has(e):
				aislados += 1
	_assert_true(aislados == 0, "Todos los spawns enemigos deben ser alcanzables (hubo %d aislados)" % aislados)

func _test_proyeccion_y_seleccion_isometrica() -> void:
	var m := Mapa.new(6, 6)
	m.niveles[2 * 6 + 2] = 1   # celda (2,2) a un nivel
	m.niveles[3 * 6 + 3] = 2   # celda (3,3) a dos niveles
	# 1 nivel = 8 px y 1 m = 16 px (el arte mide 32 x 16 px por rombo)
	_assert_approx(OrdenDibujo.PIXELES_POR_METRO, 16.0, 1e-6, "16 px por metro")
	_assert_approx(OrdenDibujo.desplazamiento_visual(Constantes.ALTURA_NIVEL).y, -8.0, 1e-6, "un nivel sube 8 px")
	# proyectar() debe coincidir con la posición de suelo + altura
	var p: Vector2 = OrdenDibujo.proyectar(Vector3(4.5, 1.0, 2.5))
	var esperado: Vector2 = OrdenDibujo.posicion_suelo(Vector2i(4, 2), OrdenDibujo.TipoEntidad.SUELO) + OrdenDibujo.desplazamiento_visual(1.0)
	_assert_approx(p.x, esperado.x, 1e-4, "proyectar x")
	_assert_approx(p.y, esperado.y, 1e-4, "proyectar y")
	# Un punto de la mitad superior de la cara superior de cada celda (a su altura real) debe
	# seleccionarla. Se muestrea 3 px sobre el centro: la mitad frontal de una celda puede quedar
	# tapada por un bloque más alto que tiene delante, y eso es correcto.
	var errores: int = 0
	for y: int in range(m.alto):
		for x: int in range(m.ancho):
			var c := Vector2i(x, y)
			var centro: Vector2 = OrdenDibujo.posicion_suelo(c, OrdenDibujo.TipoEntidad.SUELO) + OrdenDibujo.desplazamiento_visual(m.altura_suelo_m(c))
			if OrdenDibujo.celda_bajo_punto(m, centro + Vector2(0.0, -3.0)) != c:
				errores += 1
	_assert_true(errores == 0, "celda_bajo_punto debe devolver la celda de cada cara superior (errores: %d)" % errores)
	# Oclusión: el bloque elevado (2,2) tapa la mitad frontal de la celda (1,1), que tiene detrás.
	_assert_true(OrdenDibujo.celda_bajo_punto(m, Vector2(0.0, 20.0)) == Vector2i(2, 2), "El bloque elevado de delante tapa a la celda de atrás")
	_assert_true(OrdenDibujo.celda_bajo_punto(m, Vector2(5000.0, 5000.0)) == Vector2i(-1, -1), "Un punto fuera del mapa no selecciona celda")

## Las 8 direcciones de la grilla deben caer en la fila correcta de la hoja (S, SO, O, NO, N, NE, E, SE).
func _test_direcciones_sprite() -> void:
	var esperadas: Dictionary = {
		Vector2i(1, 1): UnidadVisual.Dir.S,   Vector2i(0, 1): UnidadVisual.Dir.SO,
		Vector2i(-1, 1): UnidadVisual.Dir.O,  Vector2i(-1, 0): UnidadVisual.Dir.NO,
		Vector2i(-1, -1): UnidadVisual.Dir.N, Vector2i(0, -1): UnidadVisual.Dir.NE,
		Vector2i(1, -1): UnidadVisual.Dir.E,  Vector2i(1, 0): UnidadVisual.Dir.SE
	}
	for delta: Vector2i in esperadas:
		_assert_true(UnidadVisual.fila_hacia(delta) == int(esperadas[delta]), "fila_hacia(%s) debía ser %d y fue %d" % [str(delta), int(esperadas[delta]), UnidadVisual.fila_hacia(delta)])
	# Un objetivo lejano en la misma dirección general mantiene la fila
	_assert_true(UnidadVisual.fila_hacia(Vector2i(10, 1)) == UnidadVisual.Dir.SE, "Objetivo lejano hacia +x mira al SE")

## Regresión: el código asumía hojas 4x4 (y archivos "_2.png" inexistentes) y el arte real es otro.
func _test_assets_coinciden_con_el_codigo() -> void:
	_assert_true(ResourceLoader.exists(TilesetPradera.RUTA), "Debe existir el tileset: %s" % TilesetPradera.RUTA)
	_assert_true(ResourceLoader.exists(UnidadVisual.RUTA_TEXTURA), "Debe existir la hoja del personaje: %s" % UnidadVisual.RUTA_TEXTURA)
	var hoja: Texture2D = load(UnidadVisual.RUTA_TEXTURA) as Texture2D
	if hoja != null:
		_assert_true(hoja.get_width() % UnidadVisual.COLUMNAS == 0 and hoja.get_height() % UnidadVisual.FILAS == 0,
			"La hoja del personaje (%dx%d) debe dividirse en %dx%d frames" % [hoja.get_width(), hoja.get_height(), UnidadVisual.COLUMNAS, UnidadVisual.FILAS])
	var ts: TileSet = TilesetPradera.crear()
	_assert_true(ts != null, "TilesetPradera.crear() debe devolver un TileSet")
	if ts != null:
		var fuente: TileSetAtlasSource = ts.get_source(0) as TileSetAtlasSource
		for c: Vector2i in [TilesetPradera.PASTO[0], TilesetPradera.TIERRA, TilesetPradera.BLOQUE_1, TilesetPradera.BLOQUE_2,
				TilesetPradera.RAMPA_X_POS, TilesetPradera.RAMPA_X_NEG, TilesetPradera.ARBOL, TilesetPradera.ARBUSTO, TilesetPradera.ROCA]:
			_assert_true(fuente.has_tile(c), "El atlas generado debe tener el tile %s" % str(c))
		_assert_true(fuente.has_alternative_tile(TilesetPradera.ARBOL, 2), "El árbol debe tener variante para nivel 2")

# ============================================================================================
# Roguelike: coberturas, tienda, reliquias y campaña
# ============================================================================================

func _test_niveles_de_cobertura() -> void:
	var m := Mapa.new(12, 3)
	var tirador: Array[Vector2i] = [Vector2i(0, 1)]
	var objetivo := Vector2i(6, 1)
	var abierta: Dictionary = Cobertura.evaluar_celda(m, objetivo, tirador)
	_assert_true(int(abierta["nivel"]) == Cobertura.Nivel.EXPUESTA, "Sin obstáculos la celda está expuesta")
	_assert_true(int(abierta["amenazas"]) == 1, "El tirador tiene línea de tiro en campo abierto")

	m.poner_cobertura(Vector2i(5, 1), Constantes.TipoCobertura.ARBUSTO)
	var tras_arbusto: Dictionary = Cobertura.evaluar_celda(m, objetivo, tirador)
	_assert_true(float(tras_arbusto["tapado_medio"]) > 0.3, "Un arbusto tapa una parte importante de la silueta")
	_assert_true(int(tras_arbusto["nivel"]) >= Cobertura.Nivel.PARCIAL, "Tras un arbusto la cobertura es al menos parcial")

	m.quitar_cobertura(Vector2i(5, 1))
	m.poner_cobertura(Vector2i(5, 1), Constantes.TipoCobertura.ARBOL)
	var tras_arbol: Dictionary = Cobertura.evaluar_celda(m, objetivo, tirador)
	_assert_true(float(tras_arbol["tapado_medio"]) > float(tras_arbusto["tapado_medio"]), "Un árbol tapa más que un arbusto")
	_assert_true(int(tras_arbol["nivel"]) >= Cobertura.Nivel.FUERTE, "Tras un árbol la cobertura es fuerte")

	# El bono de cobertura de las mejoras tapa más silueta con la misma cobertura física.
	m.quitar_cobertura(Vector2i(5, 1))
	m.poner_cobertura(Vector2i(5, 1), Constantes.TipoCobertura.ARBUSTO)
	var sin_bono: Dictionary = Cobertura.evaluar_contra(m, tirador[0], objetivo, 0.0)
	var con_bono: Dictionary = Cobertura.evaluar_contra(m, tirador[0], objetivo, 0.45)
	_assert_true(float(con_bono["tapado"]) > float(sin_bono["tapado"]), "El bono de cobertura aumenta la silueta tapada")

	# Un enemigo que no tiene línea de tiro deja la celda oculta.
	var sin_tiradores: Array[Vector2i] = []
	_assert_true(int(Cobertura.evaluar_celda(m, objetivo, sin_tiradores)["nivel"]) == Cobertura.Nivel.OCULTA, "Sin enemigos con línea de tiro la celda queda oculta")

func _test_cobertura_destructible() -> void:
	var m := Mapa.new(6, 6)
	var c := Vector2i(2, 2)
	m.poner_cobertura(c, Constantes.TipoCobertura.ROCA)
	_assert_true(not m.es_parada_valida(c), "No se puede terminar el movimiento sobre una cobertura")
	var hp0: int = m.get_cobertura_hp(c)
	_assert_true(hp0 == int(Constantes.COBERTURAS[Constantes.TipoCobertura.ROCA]["hp"]), "La roca empieza con su resistencia completa")
	var r1: Dictionary = m.danar_cobertura(c, Constantes.DANO_A_COBERTURA)
	_assert_true(not bool(r1["destruida"]) and int(r1["hp"]) == hp0 - Constantes.DANO_A_COBERTURA, "Un golpe resta resistencia sin destruirla")
	var destruida: bool = false
	var golpes: int = 1
	while not destruida and golpes < 100:
		destruida = bool(m.danar_cobertura(c, Constantes.DANO_A_COBERTURA)["destruida"])
		golpes += 1
	_assert_true(destruida, "La cobertura acaba destruyéndose")
	_assert_true(golpes == int(ceil(float(hp0) / float(Constantes.DANO_A_COBERTURA))), "La roca cae justo al agotar su resistencia")
	_assert_true(m.get_tipo_cobertura(c) == 0 and m.get_cobertura(c) <= 0.001, "La cobertura destruida desaparece del mapa")
	_assert_true(m.es_parada_valida(c), "La celda vuelve a ser transitable al destruirse la cobertura")
	_assert_true(not bool(m.danar_cobertura(c, 50)["destruida"]), "Dañar una celda sin cobertura no hace nada")

func _test_mapa_clonado_es_independiente() -> void:
	var m := Mapa.new(8, 8)
	m.poner_cobertura(Vector2i(3, 3), Constantes.TipoCobertura.ARBOL)
	var copia: Mapa = m.clonar()
	copia.quitar_cobertura(Vector2i(3, 3))
	_assert_true(m.get_tipo_cobertura(Vector2i(3, 3)) == Constantes.TipoCobertura.ARBOL, "Quitar una cobertura en la copia no toca el original")

	# El controlador táctico trabaja sobre una copia: las coberturas rotas en combate no se arrastran.
	var ctrl := ControladorTactico.new()
	ctrl.iniciar(m, [Unidad.new(1, 0, Vector2i(0, 0)), Unidad.new(2, 1, Vector2i(7, 0))], 5)
	_assert_true(ctrl.mapa != m, "El combate usa una copia del mapa")
	ctrl.mapa.quitar_cobertura(Vector2i(3, 3))
	_assert_true(m.get_tipo_cobertura(Vector2i(3, 3)) == Constantes.TipoCobertura.ARBOL, "El mapa original conserva sus coberturas tras el combate")

func _test_estadisticas_multiplicativas() -> void:
	var u := Unidad.new(1, 0, Vector2i.ZERO)
	u.punteria_base = 1.25
	u.aplicar_mejora(Mejora.new("t_punt", "t", "t", Mejora.Tipo.STAT_PUNTERIA, 0.15))
	_assert_approx(u.punteria, 1.25 * 1.15, 1e-6, "+15% de puntería se aplica sobre la base (1.25)")
	u.aplicar_mejora(Mejora.new("t_arma", "t", "t", Mejora.Tipo.STAT_ARMA, 0.40))
	_assert_approx(u.precision_arma, Constantes.PRECISION_ARMA_BASE * 1.40, 1e-6, "+40% de precisión se aplica sobre la base del arma")
	u.aplicar_mejora(Mejora.new("t_vida", "t", "t", Mejora.Tipo.STAT_VIDA_MAX, 25.0))
	_assert_true(u.vida_max == Constantes.VIDA_BASE + 25 and u.vida == u.vida_max, "Vida máxima sube y cura lo ganado")
	u.aplicar_mejora(Mejora.new("t_ut", "t", "t", Mejora.Tipo.STAT_UT_MAX, 15.0))
	_assert_true(u.ut_max == Constantes.UT_MAXIMAS + 15, "Las UT máximas suben")
	u.aplicar_mejora(Mejora.new("t_dano", "t", "t", Mejora.Tipo.DANO_EXTRA, 3.0))
	_assert_true(u.bono_dano == 3, "El daño extra se acumula")
	var c: Unidad = u.clonar()
	_assert_approx(c.punteria, u.punteria, 1e-9, "Clonar conserva la puntería")
	_assert_true(c.bono_dano == 3 and c.ut_max == u.ut_max, "Clonar conserva daño y UT")

func _test_estructura_del_mapa_de_ruta() -> void:
	for semilla: int in [1, 7, 42, 1234, 99999]:
		var run := ControladorRun.new()
		run.iniciar_nueva_run(semilla)
		var por_etapa: Dictionary = {}
		for n: NodoRuta in run.nodos_mapa:
			if not por_etapa.has(n.etapa):
				por_etapa[n.etapa] = []
			(por_etapa[n.etapa] as Array).append(n)
		_assert_true(por_etapa.size() == Constantes.ETAPAS_CAMPANA, "El mapa de ruta tiene %d etapas (semilla %d)" % [Constantes.ETAPAS_CAMPANA, semilla])
		var ultima: int = Constantes.ETAPAS_CAMPANA - 1
		_assert_true((por_etapa[0] as Array).size() == 1 and (por_etapa[0][0] as NodoRuta).tipo == NodoRuta.TipoNodo.COMBATE, "La etapa 1 es un único combate")
		_assert_true((por_etapa[ultima] as Array).size() == 1 and (por_etapa[ultima][0] as NodoRuta).tipo == NodoRuta.TipoNodo.JEFE, "La última etapa es el jefe")
		var hay_tienda_3: bool = false
		for n: NodoRuta in por_etapa[2]:
			hay_tienda_3 = hay_tienda_3 or n.tipo == NodoRuta.TipoNodo.TIENDA
		_assert_true(hay_tienda_3, "Siempre hay una tienda en la etapa 3 (semilla %d)" % semilla)
		var tipos_penultima: Array = []
		for n: NodoRuta in por_etapa[ultima - 1]:
			tipos_penultima.append(n.tipo)
		_assert_true(tipos_penultima.has(NodoRuta.TipoNodo.TALLER) and tipos_penultima.has(NodoRuta.TipoNodo.TIENDA), "Antes del jefe se puede elegir taller o tienda")
		for e: int in range(ultima):
			for n: NodoRuta in por_etapa[e]:
				_assert_true(not n.siguientes.is_empty(), "Todo nodo tiene salida (etapa %d, semilla %d)" % [e + 1, semilla])
		# Mismo mapa con la misma semilla
		var otra := ControladorRun.new()
		otra.iniciar_nueva_run(semilla)
		var iguales: bool = otra.nodos_mapa.size() == run.nodos_mapa.size()
		for i: int in range(mini(otra.nodos_mapa.size(), run.nodos_mapa.size())):
			iguales = iguales and otra.nodos_mapa[i].tipo == run.nodos_mapa[i].tipo
		_assert_true(iguales, "La misma semilla genera el mismo mapa de ruta")

## Deja la campaña con la tienda de la etapa 3 abierta (avanzando por la API real de nodos).
func _run_con_tienda(semilla: int, chatarra: int) -> ControladorRun:
	var run := ControladorRun.new()
	run.iniciar_nueva_run(semilla)
	run.nodos_mapa[0].completado = true
	run.nodo_actual_id = 0
	run.etapa_actual = 1
	# Un nodo de la etapa 2 queda completado como el actual; de él se llega a la tienda de la etapa 3.
	var id_etapa2: int = -1
	var id_tienda: int = -1
	for n: NodoRuta in run.nodos_mapa:
		if n.etapa == 1 and id_etapa2 == -1:
			id_etapa2 = n.id
		if n.etapa == 2 and n.tipo == NodoRuta.TipoNodo.TIENDA:
			id_tienda = n.id
	run.nodos_mapa[id_etapa2].completado = true
	run.nodo_actual_id = id_etapa2
	run.etapa_actual = 2
	run.chatarra = chatarra
	run.seleccionar_nodo(id_tienda)
	return run

func _indice_articulo(t: Tienda, tipo: ArticuloTienda.Tipo) -> int:
	for i: int in range(t.articulos.size()):
		if t.articulos[i].tipo == tipo:
			return i
	return -1

func _test_tienda_determinista() -> void:
	var run_a: ControladorRun = _run_con_tienda(31, 100)
	var run_b: ControladorRun = _run_con_tienda(31, 100)
	_assert_true(run_a.tienda_actual != null, "Seleccionar un nodo TIENDA abre la tienda")
	_assert_true(run_a.hay_pendiente(), "Con la tienda abierta no se puede elegir otro nodo")
	var ids_a: Array[String] = []
	var ids_b: Array[String] = []
	for a: ArticuloTienda in run_a.tienda_actual.articulos:
		ids_a.append(a.nombre)
	for a: ArticuloTienda in run_b.tienda_actual.articulos:
		ids_b.append(a.nombre)
	_assert_true(ids_a == ids_b, "La misma semilla ofrece la misma tienda")
	var mejoras: int = 0
	for a: ArticuloTienda in run_a.tienda_actual.articulos:
		if a.tipo == ArticuloTienda.Tipo.MEJORA:
			mejoras += 1
	_assert_true(mejoras == Tienda.MEJORAS_EN_STOCK, "La tienda ofrece %d mejoras" % Tienda.MEJORAS_EN_STOCK)
	_assert_true(_indice_articulo(run_a.tienda_actual, ArticuloTienda.Tipo.BOTIQUIN) >= 0, "La tienda ofrece botiquín")
	_assert_true(_indice_articulo(run_a.tienda_actual, ArticuloTienda.Tipo.RECLUTA) >= 0, "La tienda ofrece reclutas si hay hueco")
	_assert_true(_indice_articulo(run_a.tienda_actual, ArticuloTienda.Tipo.RELIQUIA) >= 0, "La tienda ofrece una reliquia")
	# Si el escuadrón está lleno no se ofrece reclutar.
	var poseidas: Array[String] = []
	var llena: Tienda = Tienda.generar(31, 3, poseidas, false)
	_assert_true(_indice_articulo(llena, ArticuloTienda.Tipo.RECLUTA) == -1, "Sin hueco en el escuadrón no se ofrecen reclutas")
	# Al salir, el nodo cuenta como completado.
	run_a.salir_tienda()
	_assert_true(run_a.tienda_actual == null and run_a.nodos_mapa[run_a.nodo_actual_id].completado, "Salir de la tienda completa el nodo")

func _test_compras() -> void:
	var run: ControladorRun = _run_con_tienda(31, 0)
	var t: Tienda = run.tienda_actual
	var i_mejora: int = _indice_articulo(t, ArticuloTienda.Tipo.MEJORA)
	var i_botiquin: int = _indice_articulo(t, ArticuloTienda.Tipo.BOTIQUIN)
	var i_recluta: int = _indice_articulo(t, ArticuloTienda.Tipo.RECLUTA)

	var r0: Dictionary = run.comprar(i_mejora, 1)
	_assert_true(not bool(r0["ok"]), "Sin chatarra no se puede comprar")
	_assert_true(not t.articulos[i_mejora].vendido and run.chatarra == 0, "Una compra rechazada no cambia nada")

	run.chatarra = 500
	var precio: int = run.precio_final(t.articulos[i_mejora].precio)
	var mejoras_antes: int = run.escuadron[0].mejoras.size()
	var r1: Dictionary = run.comprar(i_mejora, run.escuadron[0].id)
	_assert_true(bool(r1["ok"]), "Con chatarra suficiente se compra la mejora")
	_assert_true(run.chatarra == 500 - precio, "Se descuenta el precio de la mejora")
	_assert_true(run.escuadron[0].mejoras.size() == mejoras_antes + 1, "La mejora llega al soldado elegido")
	_assert_true(t.articulos[i_mejora].vendido, "El artículo queda marcado como vendido")
	_assert_true(not bool(run.comprar(i_mejora, run.escuadron[0].id)["ok"]), "No se puede comprar dos veces el mismo artículo")
	_assert_true(not bool(run.comprar(99, 1)["ok"]), "Un artículo inexistente se rechaza")

	# Botiquín: rechazado con la vida completa; con un herido cura 50 sin pasar del máximo.
	var chatarra_antes: int = run.chatarra
	_assert_true(not bool(run.comprar(i_botiquin, run.escuadron[1].id)["ok"]), "El botiquín no se vende para alguien con la vida completa")
	_assert_true(run.chatarra == chatarra_antes and not t.articulos[i_botiquin].vendido, "Un botiquín rechazado no cobra")
	var herido: Unidad = run.escuadron[1]
	herido.vida = 10
	_assert_true(bool(run.comprar(i_botiquin, herido.id)["ok"]), "El botiquín cura a un herido")
	_assert_true(herido.vida == mini(herido.vida_max, 10 + Constantes.CURA_BOTIQUIN), "El botiquín cura %d PV" % Constantes.CURA_BOTIQUIN)

	# Reclutar: crea un soldado nuevo con id propio; con el escuadrón lleno se rechaza.
	var tam_antes: int = run.escuadron.size()
	_assert_true(bool(run.comprar(i_recluta, -1)["ok"]), "Se puede reclutar con hueco en el escuadrón")
	_assert_true(run.escuadron.size() == tam_antes + 1, "El recluta se une al escuadrón")
	var ids: Dictionary = {}
	for u: Unidad in run.escuadron:
		ids[u.id] = true
	_assert_true(ids.size() == run.escuadron.size(), "Todos los soldados tienen id distinto")

	var run2: ControladorRun = _run_con_tienda(31, 500)
	run2.escuadron.append(Unidad.new(40, 0, Vector2i.ZERO, "Extra"))
	var i_rec2: int = _indice_articulo(run2.tienda_actual, ArticuloTienda.Tipo.RECLUTA)
	_assert_true(run2.escuadron.size() == Constantes.TAMANO_MAX_ESCUADRON, "Escuadrón lleno para la prueba")
	_assert_true(not bool(run2.comprar(i_rec2, -1)["ok"]), "Con el escuadrón lleno no se puede reclutar")
	_assert_true(run2.chatarra == 500, "El reclutamiento rechazado no cobra")

func _test_descuento_y_reliquias() -> void:
	var run: ControladorRun = _run_con_tienda(31, 1000)
	_assert_true(run.precio_final(100) == 100, "Sin reliquias el precio es el de lista")
	for r: Reliquia in Reliquia.catalogo():
		if r.id == "intendencia":
			run.reliquias.append(r)
	_assert_true(run.precio_final(100) == 80, "Intendencia Eficiente rebaja un 20%")
	_assert_true(run.precio_final(1) >= 1, "Ningún precio baja de 1 chatarra")

	# Una reliquia de estadísticas llega a todo el escuadrón y a los reclutas posteriores.
	var run2: ControladorRun = _run_con_tienda(31, 5000)
	var doctrina: Reliquia = null
	for r: Reliquia in Reliquia.catalogo():
		if r.id == "doctrina_trincheras":
			doctrina = r
	var art := ArticuloTienda.de_reliquia(doctrina)
	run2.tienda_actual.articulos.append(art)
	var i_rel: int = run2.tienda_actual.articulos.size() - 1
	for u: Unidad in run2.escuadron:
		_assert_approx(u.bono_cobertura_m, 0.0, 1e-9, "Antes de la reliquia no hay bono de cobertura")
	_assert_true(bool(run2.comprar(i_rel, -1)["ok"]), "Se compra la reliquia")
	for u: Unidad in run2.escuadron:
		_assert_approx(u.bono_cobertura_m, 0.20, 1e-9, "La reliquia da +0.20 m de cobertura a %s" % u.nombre)
		_assert_true(u.mejoras_propias().is_empty(), "El bono de reliquia no se lista como mejora propia")
	_assert_true(not bool(run2.comprar(i_rel, -1)["ok"]), "La misma reliquia no se compra dos veces")
	art.vendido = false
	_assert_true(not bool(run2.comprar(i_rel, -1)["ok"]), "Tampoco aunque el artículo se reponga: ya se tiene")
	var nuevo: Unidad = run2._reclutar()
	_assert_approx(nuevo.bono_cobertura_m, 0.20, 1e-9, "Los reclutas heredan las reliquias de estadísticas")

func _test_reroll_de_tienda() -> void:
	var run: ControladorRun = _run_con_tienda(31, 200)
	var t: Tienda = run.tienda_actual
	_assert_true(t.precio_reroll == Constantes.PRECIO_REROLL_BASE, "El primer reroll cuesta el precio base")
	var i_mejora: int = _indice_articulo(t, ArticuloTienda.Tipo.MEJORA)
	run.comprar(i_mejora, run.escuadron[0].id)
	var nombre_comprado: String = t.articulos[i_mejora].nombre
	var chatarra_antes: int = run.chatarra
	var r: Dictionary = run.reroll_tienda()
	_assert_true(bool(r["ok"]), "Se puede cambiar el stock con chatarra")
	_assert_true(run.chatarra == chatarra_antes - Constantes.PRECIO_REROLL_BASE, "El reroll cobra su precio")
	_assert_true(t.precio_reroll == Constantes.PRECIO_REROLL_BASE + Constantes.PRECIO_REROLL_INCREMENTO, "El siguiente reroll es más caro")
	var mejoras: int = 0
	var vendidas: int = 0
	for a: ArticuloTienda in t.articulos:
		if a.tipo == ArticuloTienda.Tipo.MEJORA:
			mejoras += 1
			if a.vendido:
				vendidas += 1
	_assert_true(mejoras == Tienda.MEJORAS_EN_STOCK, "Tras el reroll sigue habiendo %d mejoras" % Tienda.MEJORAS_EN_STOCK)
	_assert_true(vendidas == 1, "El reroll conserva lo ya vendido")
	var sigue_vendida: bool = false
	for a: ArticuloTienda in t.articulos:
		if a.vendido and a.nombre == nombre_comprado:
			sigue_vendida = true
	_assert_true(sigue_vendida, "La mejora comprada no reaparece a la venta")
	run.chatarra = 3
	_assert_true(not bool(run.reroll_tienda()["ok"]), "Sin chatarra no se puede cambiar el stock")
	_assert_true(run.chatarra == 3, "Un reroll rechazado no cobra")

func _test_recompensa_se_reclama_una_vez() -> void:
	var run := ControladorRun.new()
	run.iniciar_nueva_run(5)
	var rng: RandomNumberGenerator = Azar.rng_campana(5, 1, "TEST")
	run.recompensa_pendiente = Mejora.elegir_aleatorias(rng, 1, 3)
	_assert_true(run.recompensa_pendiente.size() == 3, "La recompensa ofrece 3 mejoras")
	var ids: Dictionary = {}
	for m: Mejora in run.recompensa_pendiente:
		ids[m.id] = true
	_assert_true(ids.size() == 3, "Las 3 mejoras ofrecidas son distintas")
	var opciones: Array[Mejora] = run.recompensa_pendiente.duplicate()
	_assert_true(not run.reclamar_recompensa(999, opciones[0]), "No se puede dar la mejora a un soldado inexistente")
	_assert_true(run.reclamar_recompensa(2, opciones[0]), "Se reclama la recompensa")
	_assert_true(run.escuadron[1].mejoras.size() == 1, "La mejora elegida llega al soldado")
	_assert_true(run.recompensa_pendiente.is_empty(), "Al elegir se descartan las demás opciones")
	_assert_true(not run.reclamar_recompensa(2, opciones[1]), "No se puede reclamar una segunda vez")
	var chatarra: int = run.chatarra
	run.saltar_recompensa()
	_assert_true(run.chatarra == chatarra, "Saltar sin recompensa pendiente no da chatarra")
	run.recompensa_pendiente = Mejora.elegir_aleatorias(rng, 1, 3)
	run.saltar_recompensa()
	_assert_true(run.chatarra == chatarra + ControladorRun.CHATARRA_POR_SALTAR and run.recompensa_pendiente.is_empty(), "Saltar la recompensa da chatarra")

func _test_muerte_permanente_y_botin() -> void:
	var run := ControladorRun.new()
	run.iniciar_nueva_run(8)
	var fin: Dictionary = { "terminada": false, "victoria": true }
	run.run_terminada.connect(func(v: bool, _e: int) -> void:
		fin["terminada"] = true
		fin["victoria"] = v)
	run.nodo_actual_id = 0
	run.etapa_actual = 1
	var chatarra_antes: int = run.chatarra
	run.escuadron[1].vida = 0   # el Tirador cae en combate
	run.escuadron[0].vida = 30
	run.procesar_fin_combate(0)
	_assert_true(run.escuadron.size() == 2 and run.bajas == 1, "Un soldado caído se pierde para siempre")
	_assert_true(run.nodos_mapa[0].completado and run.combates_ganados == 1, "El combate ganado completa el nodo")
	var esperado: int = ControladorRun.CHATARRA_BASE + ControladorRun.CHATARRA_POR_ETAPA * 1
	_assert_true(run.chatarra == chatarra_antes + esperado, "El botín de la etapa 1 es %d chatarra" % esperado)
	_assert_true(run.escuadron[0].vida == 30 + int(round(float(run.escuadron[0].vida_max) * ControladorRun.CURA_POST_COMBATE_PCT)), "Los supervivientes se curan tras el combate")
	_assert_true(run.recompensa_pendiente.size() == 3 and not bool(fin["terminada"]), "Tras ganar se ofrece recompensa y la campaña sigue")

	# Reliquia chatarrero: más botín
	var run2 := ControladorRun.new()
	run2.iniciar_nueva_run(8)
	for r: Reliquia in Reliquia.catalogo():
		if r.id == "chatarrero":
			run2.reliquias.append(r)
	run2.nodo_actual_id = 0
	run2.etapa_actual = 1
	var base2: int = run2.chatarra
	run2.procesar_fin_combate(0)
	_assert_true(run2.chatarra == base2 + int(round(float(esperado) * 1.3)), "Chatarrero Veterano da +30% de chatarra")

	# Perder el combate, o perder a todo el escuadrón, termina la campaña.
	var run3 := ControladorRun.new()
	run3.iniciar_nueva_run(8)
	var fin3: Dictionary = { "terminada": false, "victoria": true }
	run3.run_terminada.connect(func(v: bool, _e: int) -> void:
		fin3["terminada"] = true
		fin3["victoria"] = v)
	run3.nodo_actual_id = 0
	run3.etapa_actual = 1
	run3.procesar_fin_combate(1)
	_assert_true(bool(fin3["terminada"]) and not bool(fin3["victoria"]) and not run3.en_curso, "Perder un combate termina la campaña en derrota")

func _test_fin_de_campana() -> void:
	var run := ControladorRun.new()
	run.iniciar_nueva_run(12)
	var fin: Dictionary = { "terminada": false, "victoria": false, "etapa": -1 }
	run.run_terminada.connect(func(v: bool, e: int) -> void:
		fin["terminada"] = true
		fin["victoria"] = v
		fin["etapa"] = e)
	var jefe: NodoRuta = run.nodos_mapa[run.nodos_mapa.size() - 1]
	_assert_true(jefe.tipo == NodoRuta.TipoNodo.JEFE, "El último nodo es el jefe")
	run.nodo_actual_id = jefe.id
	run.etapa_actual = Constantes.ETAPAS_CAMPANA
	run.procesar_fin_combate(0)
	_assert_true(bool(fin["terminada"]) and bool(fin["victoria"]) and int(fin["etapa"]) == Constantes.ETAPAS_CAMPANA, "Derrotar al jefe gana la campaña")
	_assert_true(not run.en_curso and run.recompensa_pendiente.is_empty(), "Tras el jefe no hay recompensa ni campaña en curso")
	var esperado: int = int(round(float(ControladorRun.CHATARRA_BASE + ControladorRun.CHATARRA_POR_ETAPA * Constantes.ETAPAS_CAMPANA) * ControladorRun.MULT_CHATARRA_JEFE))
	_assert_true(run.ultimo_botin["chatarra"] == esperado, "El jefe da botín triple")

## Juega una campaña entera con la IA en ambos bandos y compras automáticas. Devuelve un resumen.
func _jugar_campana_automatica(semilla: int) -> String:
	var run := ControladorRun.new()
	var estado: Dictionary = { "ctrl": null, "fin": false, "victoria": false }
	run.combate_preparado.connect(func(c: ControladorTactico, _n: NodoRuta) -> void: estado["ctrl"] = c)
	run.run_terminada.connect(func(v: bool, _e: int) -> void:
		estado["fin"] = true
		estado["victoria"] = v)
	run.iniciar_nueva_run(semilla)
	var pasos: int = 0
	while not bool(estado["fin"]) and pasos < 60:
		pasos += 1
		if not run.recompensa_pendiente.is_empty():
			run.reclamar_recompensa(run.escuadron[pasos % run.escuadron.size()].id, run.recompensa_pendiente[0])
			continue
		if run.tienda_actual != null:
			for i: int in range(run.tienda_actual.articulos.size()):
				var a: ArticuloTienda = run.tienda_actual.articulos[i]
				if a.tipo == ArticuloTienda.Tipo.MEJORA or a.tipo == ArticuloTienda.Tipo.RELIQUIA:
					run.comprar(i, run.escuadron[0].id)
			run.salir_tienda()
			continue
		var disp: Array[NodoRuta] = run.obtener_nodos_disponibles()
		if disp.is_empty():
			break
		estado["ctrl"] = null
		run.seleccionar_nodo(disp[0].id)
		var ctrl: ControladorTactico = estado["ctrl"]
		if ctrl != null:
			var vueltas: int = 0
			while not ctrl.partida_finalizada and ctrl.turno_actual <= 40 and vueltas < 120:
				IABasica.ejecutar_turno(ctrl)
				vueltas += 1
			var vivos: Dictionary = {}
			for u: Unidad in ctrl.unidades:
				if u.esta_viva():
					vivos[u.equipo] = true
			run.procesar_fin_combate(int(vivos.keys()[0]) if vivos.size() == 1 else -1)
	return "fin=%s victoria=%s etapa=%d combates=%d bajas=%d chatarra=%d/%d reliquias=%d escuadron=%d" % [
		str(estado["fin"]), str(estado["victoria"]), run.etapa_actual, run.combates_ganados, run.bajas,
		run.chatarra, run.chatarra_total_ganada, run.reliquias.size(), run.escuadron.size()]

func _test_campana_completa_determinista() -> void:
	var a: String = _jugar_campana_automatica(2024)
	var b: String = _jugar_campana_automatica(2024)
	_assert_true(a == b, "La misma semilla reproduce la campaña entera (%s | %s)" % [a, b])
	_assert_true(a.begins_with("fin=true"), "Una campaña automática llega a su fin (%s)" % a)
	var distinta: String = _jugar_campana_automatica(2025)
	print("  campaña 2024: ", a)
	print("  campaña 2025: ", distinta)
