class_name Mapa
extends RefCounted

var ancho: int
var alto: int
var niveles: PackedInt32Array
var coberturas: PackedFloat32Array
var rampas: PackedInt32Array
var tipos_terreno: PackedInt32Array
## Tipo de cada cobertura (Constantes.TipoCobertura) y su resistencia restante. Las coberturas se
## destruyen: cuando hp llega a 0 la celda queda libre (altura 0) y se puede cruzar.
var tipos_cobertura: PackedInt32Array
var cobertura_hp: PackedInt32Array
var nombre_arquetipo: String = "Pradera"

func _init(p_ancho: int, p_alto: int) -> void:
	ancho = p_ancho
	alto = p_alto
	var total: int = ancho * alto
	niveles.resize(total)
	coberturas.resize(total)
	rampas.resize(total)
	tipos_terreno.resize(total)
	tipos_cobertura.resize(total)
	cobertura_hp.resize(total)
	niveles.fill(0)
	coberturas.fill(0.0)
	rampas.fill(0)
	tipos_terreno.fill(0) # 0 = pasto, 1 = camino, 2 = agua/obstaculo visual
	tipos_cobertura.fill(0)
	cobertura_hp.fill(0)

static func desde_tilemap(capa: TileMapLayer, p_ancho: int, p_alto: int) -> Mapa:
	var m := Mapa.new(p_ancho, p_alto)
	for y: int in range(p_alto):
		for x: int in range(p_ancho):
			var coords := Vector2i(x, y)
			var data: TileData = capa.get_cell_tile_data(coords)
			if data:
				var idx: int = y * p_ancho + x
				m.niveles[idx] = int(data.get_custom_data("nivel"))
				m.coberturas[idx] = float(data.get_custom_data("cobertura"))
				m.rampas[idx] = int(data.get_custom_data("rampa"))
	return m

func en_limites(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < ancho and c.y >= 0 and c.y < alto

func _idx(c: Vector2i) -> int:
	return c.y * ancho + c.x

func get_nivel(c: Vector2i) -> int:
	return niveles[_idx(c)] if en_limites(c) else 0

func get_cobertura(c: Vector2i) -> float:
	return coberturas[_idx(c)] if en_limites(c) else 0.0

func get_rampa(c: Vector2i) -> int:
	return rampas[_idx(c)] if en_limites(c) else 0

func get_tipo_terreno(c: Vector2i) -> int:
	return tipos_terreno[_idx(c)] if en_limites(c) else 0

func get_tipo_cobertura(c: Vector2i) -> int:
	return tipos_cobertura[_idx(c)] if en_limites(c) else 0

func get_cobertura_hp(c: Vector2i) -> int:
	return cobertura_hp[_idx(c)] if en_limites(c) else 0

## Coloca una cobertura de un tipo de Constantes.COBERTURAS con su altura y resistencia.
func poner_cobertura(c: Vector2i, tipo: int) -> void:
	if not en_limites(c) or not Constantes.COBERTURAS.has(tipo):
		return
	var cfg: Dictionary = Constantes.COBERTURAS[tipo]
	var i: int = _idx(c)
	coberturas[i] = float(cfg["altura"])
	tipos_cobertura[i] = tipo
	cobertura_hp[i] = int(cfg["hp"])

func quitar_cobertura(c: Vector2i) -> void:
	if not en_limites(c):
		return
	var i: int = _idx(c)
	coberturas[i] = 0.0
	tipos_cobertura[i] = 0
	cobertura_hp[i] = 0

## Resta resistencia a la cobertura de la celda. Devuelve { "hp": restante, "destruida": bool }
## (destruida solo es true en el golpe que la rompe).
func danar_cobertura(c: Vector2i, dano: int) -> Dictionary:
	if not en_limites(c) or coberturas[_idx(c)] <= 0.001:
		return { "hp": 0, "destruida": false }
	var i: int = _idx(c)
	cobertura_hp[i] = maxi(0, cobertura_hp[i] - dano)
	if cobertura_hp[i] <= 0:
		quitar_cobertura(c)
		return { "hp": 0, "destruida": true }
	return { "hp": cobertura_hp[i], "destruida": false }

## Copia independiente (el controlador táctico trabaja sobre una copia porque las coberturas
## se destruyen durante el combate).
func clonar() -> Mapa:
	var m := Mapa.new(ancho, alto)
	m.niveles = niveles.duplicate()
	m.coberturas = coberturas.duplicate()
	m.rampas = rampas.duplicate()
	m.tipos_terreno = tipos_terreno.duplicate()
	m.tipos_cobertura = tipos_cobertura.duplicate()
	m.cobertura_hp = cobertura_hp.duplicate()
	m.nombre_arquetipo = nombre_arquetipo
	return m

func altura_suelo_m(c: Vector2i) -> float:
	return float(get_nivel(c)) * Constantes.ALTURA_NIVEL

func es_parada_valida(c: Vector2i) -> bool:
	if not en_limites(c):
		return false
	return get_rampa(c) == 0 and get_cobertura(c) <= 0.001
