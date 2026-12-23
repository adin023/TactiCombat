class_name Movimiento
extends RefCounted

const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)
]

static func calcular_alcance(mapa: Mapa, origen: Vector2i, ut_disponibles: int, celdas_ocupadas: Dictionary) -> Dictionary:
	var costos: Dictionary = {}
	var padres: Dictionary = {}
	var frontera: Array = []
	
	costos[origen] = 0
	frontera.append([0, origen])
	
	while frontera.size() > 0:
		var min_idx: int = 0
		for i: int in range(1, frontera.size()):
			if int(frontera[i][0]) < int(frontera[min_idx][0]):
				min_idx = i
		var actual: Array = frontera[min_idx]
		frontera.remove_at(min_idx)
		
		var costo_actual: int = int(actual[0])
		var celda_actual: Vector2i = actual[1]
		
		if costo_actual > int(costos.get(celda_actual, 999999)):
			continue
			
		var nivel_actual: int = mapa.get_nivel(celda_actual)
		
		for d: Vector2i in DIRS:
			var vecino: Vector2i = celda_actual + d
			if not mapa.en_limites(vecino) or celdas_ocupadas.has(vecino) or mapa.get_cobertura(vecino) > 0.001:
				continue
				
			var nivel_vecino: int = mapa.get_nivel(vecino)
			var diff_nivel: int = nivel_vecino - nivel_actual
			if absi(diff_nivel) >= 2:
				continue
				
			var es_diagonal: bool = (d.x != 0 and d.y != 0)
			if es_diagonal:
				var c1 := Vector2i(celda_actual.x + d.x, celda_actual.y)
				var c2 := Vector2i(celda_actual.x, celda_actual.y + d.y)
				if _bloquea_esquina(mapa, c1, nivel_actual, celdas_ocupadas) or _bloquea_esquina(mapa, c2, nivel_actual, celdas_ocupadas):
					continue
			
			var costo_paso: int = Constantes.COSTO_DIAGONAL if es_diagonal else Constantes.COSTO_ORTOGONAL
			if diff_nivel > 0:
				costo_paso += diff_nivel * Constantes.COSTO_SUBIDA_NIVEL
				
			var nuevo_costo: int = costo_actual + costo_paso
			if nuevo_costo <= ut_disponibles and nuevo_costo < int(costos.get(vecino, 999999)):
				costos[vecino] = nuevo_costo
				padres[vecino] = celda_actual
				frontera.append([nuevo_costo, vecino])
	
	var alcanzables: Dictionary = {}
	for celda: Vector2i in costos:
		if celda != origen and mapa.es_parada_valida(celda):
			alcanzables[celda] = costos[celda]
			
	return { "costos": alcanzables, "padres": padres }

static func _bloquea_esquina(mapa: Mapa, c: Vector2i, nivel_ref: int, ocupadas: Dictionary) -> bool:
	if not mapa.en_limites(c) or ocupadas.has(c) or mapa.get_cobertura(c) > 0.001:
		return true
	return absi(mapa.get_nivel(c) - nivel_ref) >= 2

static func reconstruir_ruta(padres: Dictionary, origen: Vector2i, destino: Vector2i) -> Array[Vector2i]:
	var ruta: Array[Vector2i] = []
	var curr: Vector2i = destino
	while curr != origen and padres.has(curr):
		ruta.push_front(curr)
		curr = padres[curr]
	if curr == origen:
		ruta.push_front(origen)
	return ruta
