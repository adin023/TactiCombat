class_name GeneradorMapa
extends RefCounted

enum Arquetipo {
	PRADERA_COLINAS,
	MESETA_CENTRAL,
	PASO_CAMINO,
	BOSQUE_DENSO,
	TERRAZAS_ESCALONADAS
}

## `num_jugadores` = cuántos spawns aliados (el escuadrón puede crecer con reclutas).
## `num_enemigos` < 0 usa la fórmula antigua (2 + dificultad, entre 2 y 5).
static func generar_encuentro(semilla: int, ancho: int, alto: int, dificultad: int, num_jugadores: int = 3, num_enemigos: int = -1) -> Dictionary:
	var rng: RandomNumberGenerator = Azar.rng_campana(semilla, dificultad, "MAPA_TACTICO")
	var mapa := Mapa.new(ancho, alto)
	
	var arquetipo: Arquetipo = rng.randi_range(0, 4) as Arquetipo
	match arquetipo:
		Arquetipo.PRADERA_COLINAS:
			mapa.nombre_arquetipo = "Pradera con Colinas"
			_gen_colinas(mapa, rng)
		Arquetipo.MESETA_CENTRAL:
			mapa.nombre_arquetipo = "Meseta Central"
			_gen_meseta(mapa, rng)
		Arquetipo.PASO_CAMINO:
			mapa.nombre_arquetipo = "Paso del Camino"
			_gen_camino(mapa, rng)
		Arquetipo.BOSQUE_DENSO:
			mapa.nombre_arquetipo = "Bosque Táctico"
			_gen_bosque(mapa, rng)
		Arquetipo.TERRAZAS_ESCALONADAS:
			mapa.nombre_arquetipo = "Terrazas Escalonadas"
			_gen_terrazas(mapa, rng)
			
	# Posiciones de spawn aleatorizadas dentro de las zonas izquierda y derecha
	var spawns_jugador: Array[Vector2i] = []
	var spawns_enemigos: Array[Vector2i] = []
	
	var filas_j: Array[int] = _elegir_filas(alto, clampi(num_jugadores, 1, alto - 2), rng)
	for i: int in range(filas_j.size()):
		var sj := Vector2i(rng.randi_range(0, 1), filas_j[i])
		_limpiar_zona_spawn(mapa, sj)
		spawns_jugador.append(sj)
		
	var n_enemigos: int = clampi(2 + dificultad, 2, 5) if num_enemigos < 0 else clampi(num_enemigos, 1, alto - 2)
	var filas_e: Array[int] = _elegir_filas(alto, n_enemigos, rng)
	for i: int in range(filas_e.size()):
		var se := Vector2i(rng.randi_range(ancho - 2, ancho - 1), filas_e[i])
		_limpiar_zona_spawn(mapa, se)
		spawns_enemigos.append(se)
		
	# Suavizar saltos mayores a 1 nivel para que siempre existan rutas transitables.
	# Va al final porque _limpiar_zona_spawn también modifica niveles.
	_suavizar_desniveles(mapa)

	# Las coberturas aleatorias (sobre todo en el Bosque) pueden formar un muro continuo que
	# encierra a un bando: si pasa, se abre un pasillo.
	_garantizar_conectividad(mapa, spawns_jugador[0], spawns_enemigos)

	return {
		"mapa": mapa,
		"spawns_jugador": spawns_jugador,
		"spawns_enemigos": spawns_enemigos,
		"arquetipo": mapa.nombre_arquetipo
	}

static func _gen_colinas(mapa: Mapa, rng: RandomNumberGenerator) -> void:
	var num_colinas: int = rng.randi_range(2, 4)
	for _k: int in range(num_colinas):
		var cx: int = rng.randi_range(2, mapa.ancho - 3)
		var cy: int = rng.randi_range(1, mapa.alto - 2)
		var radio: float = rng.randf_range(1.6, 3.0)
		var pico: int = rng.randi_range(1, 2)
		for y: int in range(mapa.alto):
			for x: int in range(mapa.ancho):
				var d: float = Vector2(x - cx, y - cy).length()
				if d <= radio:
					var idx: int = y * mapa.ancho + x
					var n: int = pico if d <= radio * 0.5 else 1
					mapa.niveles[idx] = maxi(mapa.niveles[idx], n)
	_poblar_coberturas(mapa, rng, 0.16, 0.45)

static func _gen_meseta(mapa: Mapa, rng: RandomNumberGenerator) -> void:
	var x0: int = rng.randi_range(3, 4)
	var x1: int = mapa.ancho - rng.randi_range(4, 5)
	var y0: int = rng.randi_range(2, 3)
	var y1: int = mapa.alto - rng.randi_range(3, 4)
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			mapa.niveles[y * mapa.ancho + x] = 1
	# Rampas de acceso en lados opuestos
	var ry: int = clampi((y0 + y1) / 2, 1, mapa.alto - 2)
	if mapa.en_limites(Vector2i(x0 - 1, ry)):
		mapa.rampas[ry * mapa.ancho + (x0 - 1)] = 1
	if mapa.en_limites(Vector2i(x1 + 1, ry)):
		mapa.rampas[ry * mapa.ancho + (x1 + 1)] = 2
	_poblar_coberturas(mapa, rng, 0.15, 0.5)

static func _gen_camino(mapa: Mapa, rng: RandomNumberGenerator) -> void:
	var y_curr: int = rng.randi_range(2, mapa.alto - 3)
	for x: int in range(mapa.ancho):
		var idx: int = y_curr * mapa.ancho + x
		mapa.tipos_terreno[idx] = 1
		if y_curr + 1 < mapa.alto and rng.randf() < 0.35:
			mapa.tipos_terreno[(y_curr + 1) * mapa.ancho + x] = 1
		if rng.randf() < 0.4:
			y_curr = clampi(y_curr + rng.randi_range(-1, 1), 1, mapa.alto - 2)
			
	for y: int in range(mapa.alto):
		for x: int in range(2, mapa.ancho - 2):
			var idx: int = y * mapa.ancho + x
			if mapa.tipos_terreno[idx] == 1:
				continue
			if rng.randf() < 0.20:
				mapa.niveles[idx] = 1
			if rng.randf() < 0.22:
				_cobertura_aleatoria(mapa, Vector2i(x, y), rng, 0.45)

static func _gen_bosque(mapa: Mapa, rng: RandomNumberGenerator) -> void:
	for y: int in range(mapa.alto):
		for x: int in range(mapa.ancho):
			if rng.randf() < 0.12:
				mapa.niveles[y * mapa.ancho + x] = 1
	_poblar_coberturas(mapa, rng, 0.26, 0.6)

static func _gen_terrazas(mapa: Mapa, rng: RandomNumberGenerator) -> void:
	var sentido: int = 1 if rng.randf() < 0.5 else -1
	for y: int in range(mapa.alto):
		for x: int in range(mapa.ancho):
			var banda: int = int(float(x) / maxf(1.0, float(mapa.ancho) / 3.0))
			var nivel: int = banda if sentido == 1 else (2 - banda)
			mapa.niveles[y * mapa.ancho + x] = clampi(nivel, 0, 2)
	_poblar_coberturas(mapa, rng, 0.16, 0.4)

static func _poblar_coberturas(mapa: Mapa, rng: RandomNumberGenerator, densidad: float, prob_alta: float) -> void:
	for y: int in range(mapa.alto):
		for x: int in range(2, mapa.ancho - 2):
			var idx: int = y * mapa.ancho + x
			if mapa.rampas[idx] != 0:
				continue
			if rng.randf() < densidad:
				_cobertura_aleatoria(mapa, Vector2i(x, y), rng, prob_alta)

## Árbol (alta) con probabilidad `prob_alta`; si no, arbusto (60 %) o roca (40 %, la más resistente).
static func _cobertura_aleatoria(mapa: Mapa, c: Vector2i, rng: RandomNumberGenerator, prob_alta: float) -> void:
	var tipo: int = Constantes.TipoCobertura.ARBOL
	if rng.randf() >= prob_alta:
		tipo = Constantes.TipoCobertura.ARBUSTO if rng.randf() < 0.6 else Constantes.TipoCobertura.ROCA
	mapa.poner_cobertura(c, tipo)

## Baja las celdas que superan en más de 1 nivel a cualquiera de sus 8 vecinas, repitiendo hasta
## que no quede ningún salto >= 2 (Movimiento.calcular_alcance no permite cruzarlos). Solo baja
## niveles, así que termina siempre. Antes solo se comparaba con la vecina de la izquierda y
## quedaban acantilados en vertical al solaparse colinas.
static func _suavizar_desniveles(mapa: Mapa) -> void:
	var hubo_cambio: bool = true
	var guardia: int = 0
	while hubo_cambio and guardia < 64:
		hubo_cambio = false
		guardia += 1
		for y: int in range(mapa.alto):
			for x: int in range(mapa.ancho):
				var idx: int = y * mapa.ancho + x
				for d: Vector2i in Movimiento.DIRS:
					var v: Vector2i = Vector2i(x, y) + d
					if not mapa.en_limites(v):
						continue
					var nivel_vecino: int = mapa.niveles[v.y * mapa.ancho + v.x]
					if mapa.niveles[idx] - nivel_vecino > 1:
						mapa.niveles[idx] = nivel_vecino + 1
						hubo_cambio = true

## Si algún spawn enemigo no es alcanzable desde `origen` (ignorando unidades), despeja las
## coberturas de un camino de celdas contiguas (4-conexo, sin esquinas) hasta él. Las zonas de
## spawn no tienen coberturas ni desniveles >= 2, así que un solo pasillo conecta ambos bandos.
## No toca los mapas que ya estaban conectados.
static func _garantizar_conectividad(mapa: Mapa, origen: Vector2i, destinos: Array[Vector2i]) -> void:
	for destino: Vector2i in destinos:
		var alcance: Dictionary = Movimiento.calcular_alcance(mapa, origen, 99999, {})
		var costos: Dictionary = alcance["costos"]
		if costos.has(destino):
			continue
		var c: Vector2i = origen
		var guardia: int = 0
		while c != destino and guardia < mapa.ancho * mapa.alto:
			guardia += 1
			var resto: Vector2i = destino - c
			if absi(resto.x) >= absi(resto.y):
				c.x += signi(resto.x)
			else:
				c.y += signi(resto.y)
			mapa.quitar_cobertura(c)

static func _elegir_filas(alto: int, cantidad: int, rng: RandomNumberGenerator) -> Array[int]:
	var disponibles: Array[int] = []
	for y: int in range(alto):
		disponibles.append(y)
	var elegidas: Array[int] = []
	for _i: int in range(mini(cantidad, disponibles.size())):
		var idx: int = rng.randi_range(0, disponibles.size() - 1)
		elegidas.append(disponibles[idx])
		disponibles.remove_at(idx)
	elegidas.sort()
	return elegidas

static func _limpiar_zona_spawn(mapa: Mapa, c: Vector2i) -> void:
	if mapa.en_limites(c):
		var idx: int = c.y * mapa.ancho + c.x
		mapa.quitar_cobertura(c)
		mapa.rampas[idx] = 0
		# Asegurar que al menos la celda adyacente hacia el centro esté despejada
		var vecino := Vector2i(c.x + (1 if c.x < mapa.ancho / 2 else -1), c.y)
		if mapa.en_limites(vecino):
			var vidx: int = vecino.y * mapa.ancho + vecino.x
			mapa.quitar_cobertura(vecino)
			mapa.niveles[vidx] = mapa.niveles[idx]
