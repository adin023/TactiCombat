class_name IABasica
extends RefCounted
## IA de un equipo. Cada unidad:
##  1. Evalúa las celdas a su alcance (y la actual) por cobertura frente a los enemigos, si desde ahí
##     tendría línea de tiro (y UT para disparar) y, si no ve a nadie, cuánto la acerca al enemigo.
##  2. Se mueve a la mejor.
##  3. Dispara todo lo que pueda, eligiendo el modo con más impactos esperados por UT y
##     prefiriendo objetivos heridos o fáciles de acertar.

## Cuánto vale una celda con cobertura total, medido en "celdas de acercamiento".
const PESO_COBERTURA: float = 5.0
## Premio por poder disparar desde la celda (y quedarse con UT para hacerlo).
const BONO_LINEA_DE_TIRO: float = 7.0
## Peso de acercarse al enemigo cuando todavía no ve a nadie.
const PESO_ACERCAMIENTO: float = 1.0
## Penalización por UT gastadas al moverse (desempate: no andar de más).
const PESO_COSTO_UT: float = 0.02
## Mejora mínima de puntaje para abandonar la celda actual.
const MEJORA_MINIMA_PARA_MOVER: float = 0.75

static func ejecutar_turno(ctrl: ControladorTactico) -> void:
	var eq: int = ctrl.equipo_activo()
	for u: Unidad in ctrl.unidades:
		if ctrl.partida_finalizada:
			break
		if not u.esta_viva() or u.equipo != eq:
			continue
		_turno_de_unidad(ctrl, u)
	ctrl.terminar_turno()

static func _turno_de_unidad(ctrl: ControladorTactico, u: Unidad) -> void:
	var enemigos: Array[Unidad] = _enemigos_vivos(ctrl, u)
	if enemigos.is_empty():
		return

	# 1-2. Elegir celda y moverse
	var destino: Vector2i = _mejor_celda(ctrl, u, enemigos)
	if destino != u.celda:
		ctrl.mover(u.id, destino)

	# 3. Disparar
	_disparar_todo(ctrl, u)

# ---------------------------------------------------------------------------------------

static func _enemigos_vivos(ctrl: ControladorTactico, u: Unidad) -> Array[Unidad]:
	var lista: Array[Unidad] = []
	for otro: Unidad in ctrl.unidades:
		if otro.esta_viva() and otro.equipo != u.equipo:
			lista.append(otro)
	return lista

static func _costo_minimo_disparo() -> int:
	var minimo: int = 999999
	for modo_key: int in Constantes.MODOS:
		minimo = mini(minimo, int(Constantes.MODOS[modo_key]["ut"]))
	return minimo

## Mejor celda (la actual incluida) según el puntaje de _puntuar_celda.
static func _mejor_celda(ctrl: ControladorTactico, u: Unidad, enemigos: Array[Unidad]) -> Vector2i:
	var celdas_enemigas: Array[Vector2i] = []
	for e: Unidad in enemigos:
		celdas_enemigas.append(e.celda)

	var costos: Dictionary = ctrl.consultar_alcance(u.id)["costos"]
	var mejor: Vector2i = u.celda
	var puntaje_actual: float = _puntuar_celda(ctrl, u, u.celda, 0, enemigos, celdas_enemigas)
	var mejor_puntaje: float = puntaje_actual

	for celda: Vector2i in costos:
		var p: float = _puntuar_celda(ctrl, u, celda, int(costos[celda]), enemigos, celdas_enemigas)
		if p > mejor_puntaje + 0.0001:
			mejor_puntaje = p
			mejor = celda

	# Solo se mueve si compensa claramente (evita ir y venir por diferencias mínimas).
	if mejor_puntaje < puntaje_actual + MEJORA_MINIMA_PARA_MOVER:
		return u.celda
	return mejor

static func _puntuar_celda(ctrl: ControladorTactico, u: Unidad, celda: Vector2i, costo: int, enemigos: Array[Unidad], celdas_enemigas: Array[Vector2i]) -> float:
	var cob: Dictionary = Cobertura.evaluar_celda(ctrl.mapa, celda, celdas_enemigas, u.bono_cobertura_m)
	var puntaje: float = PESO_COBERTURA * float(cob["puntaje"])

	var ut_restante: int = u.ut - costo
	var puede_disparar: bool = false
	if ut_restante >= _costo_minimo_disparo():
		for e: Unidad in enemigos:
			if bool(Visibilidad.evaluar_los(ctrl.mapa, celda, e.celda, e.bono_cobertura_m)["visible"]):
				puede_disparar = true
				break
	if puede_disparar:
		puntaje += BONO_LINEA_DE_TIRO
	else:
		# Sin línea de tiro desde aquí: conviene acercarse (con cobertura de por medio).
		var d_min: float = INF
		for e: Unidad in enemigos:
			d_min = minf(d_min, Vector2(celda).distance_to(Vector2(e.celda)))
		puntaje -= PESO_ACERCAMIENTO * d_min

	return puntaje - PESO_COSTO_UT * float(costo)

# ---------------------------------------------------------------------------------------

static func _disparar_todo(ctrl: ControladorTactico, u: Unidad) -> void:
	var guardia: int = 0
	while u.ut >= _costo_minimo_disparo() and not ctrl.partida_finalizada and guardia < 20:
		guardia += 1
		var decision: Dictionary = _mejor_disparo(ctrl, u)
		if decision.is_empty():
			return
		if not ctrl.disparar(u.id, int(decision["objetivo"]), int(decision["modo"]) as Constantes.ModoDisparo):
			return

## Mejor (objetivo, modo) posible ahora: máximo de impactos esperados por UT, con un extra por
## rematar a un enemigo herido. Devuelve {} si no hay ningún disparo válido.
static func _mejor_disparo(ctrl: ControladorTactico, u: Unidad) -> Dictionary:
	var mejor: Dictionary = {}
	var mejor_valor: float = -1.0
	for e: Unidad in ctrl.unidades:
		if not e.esta_viva() or e.equipo == u.equipo:
			continue
		var ev: Dictionary = ctrl.consultar_disparo(u.id, e.id)
		if not bool(ev.get("valido", false)):
			continue
		var herido: float = 1.0 + (1.0 - float(e.vida) / float(e.vida_max))
		var modos: Dictionary = ev["modos"]
		for modo_key: int in modos:
			var info: Dictionary = modos[modo_key]
			if not bool(info["alcanza_ut"]):
				continue
			var valor: float = float(info["impactos_esperados"]) / float(info["ut"]) * herido
			if valor > mejor_valor:
				mejor_valor = valor
				mejor = { "objetivo": e.id, "modo": modo_key }
	return mejor
