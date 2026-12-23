class_name ControladorRun
extends RefCounted
## Campaña roguelike: mapa de nodos por etapas, escuadrón con muerte permanente, chatarra como
## moneda, tienda de mejoras, reliquias y enemigos que escalan. Toda la aleatoriedad sale de
## `semilla_maestra`, así que una campaña se puede repetir exactamente.

signal run_iniciada(semilla: int)
signal combate_preparado(controlador_tactico: ControladorTactico, nodo: NodoRuta)
signal recompensa_generada(opciones: Array[Mejora])
signal tienda_abierta(tienda: Tienda)
## Cambió algo que la interfaz debe redibujar (chatarra, escuadrón, reliquias, nodo completado...).
signal estado_cambiado
signal run_terminada(victoria: bool, etapa_alcanzada: int)

# Recompensas de combate
const CHATARRA_BASE: int = 22
const CHATARRA_POR_ETAPA: int = 8
const MULT_CHATARRA_ELITE: float = 1.6
const MULT_CHATARRA_JEFE: float = 3.0
const CHATARRA_POR_SALTAR: int = 15
const CURA_TALLER_PCT: float = 0.45
## Los supervivientes se recuperan un poco tras cada victoria (la muerte es permanente, las heridas no).
const CURA_POST_COMBATE_PCT: float = 0.30

var semilla_maestra: int = 0
var etapa_actual: int = 0
var escuadron: Array[Unidad] = []
var nodos_mapa: Array[NodoRuta] = []
var nodo_actual_id: int = -1
var en_curso: bool = false

var chatarra: int = 0
var reliquias: Array[Reliquia] = []
var tienda_actual: Tienda = null
## Mejoras ofrecidas tras el último combate y todavía sin elegir (vacío = nada pendiente).
var recompensa_pendiente: Array[Mejora] = []

# Estadísticas de la campaña (pantalla final)
var chatarra_total_ganada: int = 0
var combates_ganados: int = 0
var bajas: int = 0
var ultimo_botin: Dictionary = {}

var _siguiente_id_unidad: int = 4

func iniciar_nueva_run(p_semilla: int) -> void:
	semilla_maestra = p_semilla
	etapa_actual = 0
	nodo_actual_id = -1
	en_curso = true
	chatarra = Constantes.CHATARRA_INICIAL
	reliquias.clear()
	tienda_actual = null
	recompensa_pendiente.clear()
	chatarra_total_ganada = 0
	combates_ganados = 0
	bajas = 0
	ultimo_botin = {}
	_siguiente_id_unidad = 4

	var vanguardia := Unidad.new(1, 0, Vector2i.ZERO, "Vanguardia")
	vanguardia.rol = "Asalto"
	vanguardia.ut_max = 110
	vanguardia.ut = 110
	vanguardia.vida_max = 120
	vanguardia.vida = 120
	vanguardia.punteria_base = 0.95

	var tirador := Unidad.new(2, 0, Vector2i.ZERO, "Tirador")
	tirador.rol = "Francotirador"
	tirador.punteria_base = 1.25
	tirador.vida_max = 90
	tirador.vida = 90

	var apoyo := Unidad.new(3, 0, Vector2i.ZERO, "Apoyo")
	apoyo.rol = "Apoyo"
	apoyo.precision_arma_base = Constantes.PRECISION_ARMA_BASE * 1.2

	escuadron = [vanguardia, tirador, apoyo]
	_generar_arbol_nodos(Constantes.ETAPAS_CAMPANA)
	run_iniciada.emit(semilla_maestra)
	estado_cambiado.emit()

# ------------------------------------------------------------------------------ mapa de ruta

func _generar_arbol_nodos(total_etapas: int) -> void:
	nodos_mapa.clear()
	var rng: RandomNumberGenerator = Azar.rng_campana(semilla_maestra, 0, "ARBOL_NODOS")
	var id_counter: int = 0
	var por_etapa: Array[Array] = []

	for e: int in range(total_etapas):
		var fila: Array[NodoRuta] = []
		for tipo: NodoRuta.TipoNodo in _tipos_de_etapa(e, total_etapas, rng):
			var nodo := NodoRuta.new(id_counter, e, tipo)
			id_counter += 1
			nodos_mapa.append(nodo)
			fila.append(nodo)
		por_etapa.append(fila)

	for e: int in range(total_etapas - 1):
		for nodo_origen: NodoRuta in por_etapa[e]:
			for nodo_destino: NodoRuta in por_etapa[e + 1]:
				nodo_origen.siguientes.append(nodo_destino.id)

## Tipos de nodo de una etapa. Siempre hay una tienda en la etapa 3 y un descanso en la 4; la
## penúltima etapa ofrece elegir entre taller y tienda antes del jefe.
func _tipos_de_etapa(e: int, total: int, rng: RandomNumberGenerator) -> Array[NodoRuta.TipoNodo]:
	var tipos: Array[NodoRuta.TipoNodo] = []
	if e == 0:
		tipos.append(NodoRuta.TipoNodo.COMBATE)
		return tipos
	if e == total - 1:
		tipos.append(NodoRuta.TipoNodo.JEFE)
		return tipos
	if e == total - 2:
		tipos.append(NodoRuta.TipoNodo.TALLER)
		tipos.append(NodoRuta.TipoNodo.TIENDA)
		_mezclar(tipos, rng)
		return tipos

	var cantidad: int = rng.randi_range(2, 3)
	var obligatorios: Array[NodoRuta.TipoNodo] = []
	if e == 2:
		obligatorios.append(NodoRuta.TipoNodo.TIENDA)
	elif e == 3:
		obligatorios.append(NodoRuta.TipoNodo.TALLER)
	elif e == 4 and rng.randf() < 0.4:
		obligatorios.append(NodoRuta.TipoNodo.TIENDA)
	tipos.append_array(obligatorios)

	var hay_elite: bool = false
	while tipos.size() < cantidad:
		if e >= 2 and not hay_elite and rng.randf() < 0.35:
			tipos.append(NodoRuta.TipoNodo.ELITE)
			hay_elite = true
		else:
			tipos.append(NodoRuta.TipoNodo.COMBATE)
	_mezclar(tipos, rng)
	return tipos

static func _mezclar(lista: Array, rng: RandomNumberGenerator) -> void:
	for i: int in range(lista.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = lista[i]
		lista[i] = lista[j]
		lista[j] = tmp

func obtener_nodos_disponibles() -> Array[NodoRuta]:
	var disponibles: Array[NodoRuta] = []
	if not en_curso:
		return disponibles
	if nodo_actual_id == -1:
		for n: NodoRuta in nodos_mapa:
			if n.etapa == 0:
				disponibles.append(n)
		return disponibles

	var actual: NodoRuta = nodos_mapa[nodo_actual_id]
	if not actual.completado:
		return disponibles
	for sig_id: int in actual.siguientes:
		disponibles.append(nodos_mapa[sig_id])
	return disponibles

## true mientras hay algo que resolver antes de poder elegir otro nodo (recompensa o tienda abierta).
func hay_pendiente() -> bool:
	return not recompensa_pendiente.is_empty() or tienda_actual != null

func seleccionar_nodo(id_nodo: int) -> void:
	if hay_pendiente():
		return
	var elegido: NodoRuta = null
	for n: NodoRuta in obtener_nodos_disponibles():
		if n.id == id_nodo:
			elegido = n
			break
	if elegido == null:
		return

	nodo_actual_id = elegido.id
	etapa_actual = elegido.etapa + 1

	match elegido.tipo:
		NodoRuta.TipoNodo.TALLER:
			for u: Unidad in escuadron:
				if u.esta_viva():
					u.curar(int(round(float(u.vida_max) * CURA_TALLER_PCT)))
			elegido.completado = true
			estado_cambiado.emit()
		NodoRuta.TipoNodo.TIENDA:
			var poseidas: Array[String] = []
			for r: Reliquia in reliquias:
				poseidas.append(r.id)
			tienda_actual = Tienda.generar(semilla_maestra, etapa_actual, poseidas, escuadron.size() < Constantes.TAMANO_MAX_ESCUADRON)
			estado_cambiado.emit()
			tienda_abierta.emit(tienda_actual)
		_:
			_preparar_combate(elegido)

# ------------------------------------------------------------------------------ combate

## Enemigos por etapa (1..7): pocos al principio para que las primeras victorias sean claras.
const ENEMIGOS_POR_ETAPA: Array[int] = [2, 3, 3, 4, 4, 5, 5]

func _numero_de_enemigos(tipo: NodoRuta.TipoNodo) -> int:
	var n: int = ENEMIGOS_POR_ETAPA[clampi(etapa_actual - 1, 0, ENEMIGOS_POR_ETAPA.size() - 1)]
	if tipo == NodoRuta.TipoNodo.ELITE:
		n += 1
	elif tipo == NodoRuta.TipoNodo.JEFE:
		n = 4   # el comandante y tres de escolta
	return n

func _preparar_combate(elegido: NodoRuta) -> void:
	# Semilla única para cada escenario del mapa de ruta
	var semilla_combate: int = int(absi(semilla_maestra ^ ((elegido.id + 1) * 7919) ^ (etapa_actual * 104729)))
	var dificultad: int = etapa_actual + (1 if elegido.tipo == NodoRuta.TipoNodo.ELITE else 0)
	var rng_dim: RandomNumberGenerator = Azar.rng_campana(semilla_combate, etapa_actual, "DIMENSIONES")
	var ancho_mapa: int = rng_dim.randi_range(11, 15)
	var alto_mapa: int = rng_dim.randi_range(9, 12)

	var vivos: Array[Unidad] = []
	for u: Unidad in escuadron:
		if u.esta_viva():
			vivos.append(u)

	var gen: Dictionary = GeneradorMapa.generar_encuentro(semilla_combate, ancho_mapa, alto_mapa, dificultad, vivos.size(), _numero_de_enemigos(elegido.tipo))

	var unidades_batalla: Array[Unidad] = []
	var spawns_j: Array[Vector2i] = gen["spawns_jugador"]
	for i: int in range(vivos.size()):
		vivos[i].celda = spawns_j[i % spawns_j.size()]
		unidades_batalla.append(vivos[i])

	var rng_enemigos: RandomNumberGenerator = Azar.rng_campana(semilla_combate, etapa_actual, "ENEMIGOS")
	var spawns_e: Array[Vector2i] = gen["spawns_enemigos"]
	var next_id: int = 100
	for i: int in range(spawns_e.size()):
		var comandante: bool = (elegido.tipo == NodoRuta.TipoNodo.JEFE and i == 0)
		unidades_batalla.append(_crear_enemigo(next_id, spawns_e[i], elegido.tipo, rng_enemigos, comandante, i + 1))
		next_id += 1

	var ctrl_tactico := ControladorTactico.new()
	ctrl_tactico.iniciar(gen["mapa"], unidades_batalla, semilla_combate)
	combate_preparado.emit(ctrl_tactico, elegido)

## Enemigos con distintos roles que escalan con la etapa. Los élites son más duros y el jefe
## lleva un comandante.
func _crear_enemigo(id_u: int, celda: Vector2i, tipo_nodo: NodoRuta.TipoNodo, rng: RandomNumberGenerator, comandante: bool, numero: int) -> Unidad:
	var e: float = float(etapa_actual)
	var rol: String = "Fusilero"
	var tirada: float = rng.randf()
	# Los roles fuertes aparecen poco a poco: pesados desde la etapa 4, francotiradores desde la 3.
	var tope_pesado: float = 0.20 if etapa_actual >= 4 else 0.0
	var tope_francotirador: float = tope_pesado + (0.25 if etapa_actual >= 3 else 0.0)
	if comandante:
		rol = "Comandante"
	elif tirada < tope_pesado:
		rol = "Pesado"
	elif tirada < tope_francotirador:
		rol = "Francotirador"

	var vida: float = 60.0 + 5.0 * e
	var punteria: float = 0.80 + 0.03 * e
	var precision: float = Constantes.PRECISION_ARMA_BASE
	var ut: int = 100
	var dano_extra: int = 0
	match rol:
		"Francotirador":
			vida = 55.0 + 4.0 * e
			punteria += 0.25
			precision *= 1.35
			ut = 90
		"Pesado":
			vida = 115.0 + 9.0 * e
			punteria -= 0.10
			precision *= 0.9
			ut = 80
			dano_extra = 2
		"Comandante":
			vida = 150.0 + 6.0 * e
			punteria += 0.25
			precision *= 1.20
			ut = 110
			dano_extra = 3
	if tipo_nodo == NodoRuta.TipoNodo.ELITE:
		vida *= 1.25
		punteria += 0.10

	var u := Unidad.new(id_u, 1, celda, "%s %d" % [rol, numero])
	u.rol = rol
	u.vida_max = int(round(vida))
	u.vida = u.vida_max
	u.punteria_base = punteria
	u.precision_arma_base = precision
	u.ut_max = ut
	u.ut = ut
	u.bono_dano = dano_extra
	return u

func procesar_fin_combate(ganador: int) -> void:
	var sobrevivientes: Array[Unidad] = []
	for u: Unidad in escuadron:
		if u.esta_viva():
			sobrevivientes.append(u)
	bajas += escuadron.size() - sobrevivientes.size()
	escuadron = sobrevivientes

	if ganador != 0 or escuadron.is_empty():
		en_curso = false
		run_terminada.emit(false, etapa_actual)
		return

	var nodo: NodoRuta = nodos_mapa[nodo_actual_id]
	nodo.completado = true
	combates_ganados += 1

	# Botín: chatarra (con bono de reliquias) y cura de reliquias
	var mult: float = 1.0
	if nodo.tipo == NodoRuta.TipoNodo.ELITE:
		mult = MULT_CHATARRA_ELITE
	elif nodo.tipo == NodoRuta.TipoNodo.JEFE:
		mult = MULT_CHATARRA_JEFE
	var bono_reliquias: float = 0.0
	var cura_reliquias: int = 0
	for r: Reliquia in reliquias:
		if r.efecto == Reliquia.Efecto.CHATARRA_PCT:
			bono_reliquias += r.valor
		elif r.efecto == Reliquia.Efecto.CURA_POST_COMBATE:
			cura_reliquias += int(r.valor)
	var botin: int = int(round(float(CHATARRA_BASE + CHATARRA_POR_ETAPA * etapa_actual) * mult * (1.0 + bono_reliquias)))
	chatarra += botin
	chatarra_total_ganada += botin
	for u: Unidad in escuadron:
		u.curar(int(round(float(u.vida_max) * CURA_POST_COMBATE_PCT)) + cura_reliquias)
	ultimo_botin = { "chatarra": botin, "cura_pct": int(CURA_POST_COMBATE_PCT * 100.0), "cura_reliquias": cura_reliquias }

	if nodo.tipo == NodoRuta.TipoNodo.JEFE:
		en_curso = false
		estado_cambiado.emit()
		run_terminada.emit(true, etapa_actual)
		return

	var rng: RandomNumberGenerator = Azar.rng_campana(semilla_maestra, etapa_actual, "RECOMPENSA")
	recompensa_pendiente = Mejora.elegir_aleatorias(rng, etapa_actual, 3)
	estado_cambiado.emit()
	recompensa_generada.emit(recompensa_pendiente)

## Elige una mejora de la recompensa para un soldado. false si no hay recompensa o el soldado no existe.
func reclamar_recompensa(id_unidad: int, mejora: Mejora) -> bool:
	if recompensa_pendiente.is_empty() or not recompensa_pendiente.has(mejora):
		return false
	var u: Unidad = _soldado(id_unidad)
	if u == null:
		return false
	u.aplicar_mejora(mejora.duplicar())
	recompensa_pendiente.clear()
	estado_cambiado.emit()
	return true

## Rechaza las mejoras a cambio de un poco de chatarra.
func saltar_recompensa() -> void:
	if recompensa_pendiente.is_empty():
		return
	recompensa_pendiente.clear()
	chatarra += CHATARRA_POR_SALTAR
	chatarra_total_ganada += CHATARRA_POR_SALTAR
	estado_cambiado.emit()

# ------------------------------------------------------------------------------ tienda

func _soldado(id_unidad: int) -> Unidad:
	for u: Unidad in escuadron:
		if u.id == id_unidad and u.esta_viva():
			return u
	return null

func _descuento() -> float:
	var d: float = 0.0
	for r: Reliquia in reliquias:
		if r.efecto == Reliquia.Efecto.DESCUENTO_PCT:
			d += r.valor
	return clampf(d, 0.0, 0.6)

func precio_final(precio_lista: int) -> int:
	return maxi(1, int(round(float(precio_lista) * (1.0 - _descuento()))))

func tiene_reliquia(id_reliquia: String) -> bool:
	for r: Reliquia in reliquias:
		if r.id == id_reliquia:
			return true
	return false

## Compra el artículo `indice` de la tienda abierta. Mejoras y botiquines necesitan `id_unidad`.
## Devuelve { "ok": bool, "motivo": String }.
func comprar(indice: int, id_unidad: int = -1) -> Dictionary:
	if tienda_actual == null:
		return { "ok": false, "motivo": "No hay ninguna tienda abierta" }
	if indice < 0 or indice >= tienda_actual.articulos.size():
		return { "ok": false, "motivo": "Artículo inexistente" }
	var art: ArticuloTienda = tienda_actual.articulos[indice]
	if art.vendido:
		return { "ok": false, "motivo": "Ya vendido" }
	var precio: int = precio_final(art.precio)
	if chatarra < precio:
		return { "ok": false, "motivo": "Chatarra insuficiente (%d/%d)" % [chatarra, precio] }

	match art.tipo:
		ArticuloTienda.Tipo.MEJORA:
			var u: Unidad = _soldado(id_unidad)
			if u == null:
				return { "ok": false, "motivo": "Elige un soldado" }
			u.aplicar_mejora(art.mejora.duplicar())
		ArticuloTienda.Tipo.BOTIQUIN:
			var herido: Unidad = _soldado(id_unidad)
			if herido == null:
				return { "ok": false, "motivo": "Elige un soldado" }
			if herido.vida >= herido.vida_max:
				return { "ok": false, "motivo": "%s ya tiene la vida completa" % herido.nombre }
			herido.curar(Constantes.CURA_BOTIQUIN)
		ArticuloTienda.Tipo.RECLUTA:
			if escuadron.size() >= Constantes.TAMANO_MAX_ESCUADRON:
				return { "ok": false, "motivo": "El escuadrón está completo" }
			_reclutar()
		ArticuloTienda.Tipo.RELIQUIA:
			if tiene_reliquia(art.reliquia.id):
				return { "ok": false, "motivo": "Ya tienes esa reliquia" }
			reliquias.append(art.reliquia)
			if art.reliquia.mejora != null:
				for s: Unidad in escuadron:
					s.aplicar_mejora(art.reliquia.mejora.duplicar())

	chatarra -= precio
	art.vendido = true
	estado_cambiado.emit()
	return { "ok": true, "motivo": "" }

func _reclutar() -> Unidad:
	var nombres: Array[String] = ["Recluta", "Cabo", "Explorador", "Granadero", "Zapador"]
	var u := Unidad.new(_siguiente_id_unidad, 0, Vector2i.ZERO, "%s %d" % [nombres[(_siguiente_id_unidad - 4) % nombres.size()], _siguiente_id_unidad - 3])
	_siguiente_id_unidad += 1
	u.rol = "Recluta"
	for r: Reliquia in reliquias:
		if r.mejora != null:
			u.aplicar_mejora(r.mejora.duplicar())
	escuadron.append(u)
	return u

func reroll_tienda() -> Dictionary:
	if tienda_actual == null:
		return { "ok": false, "motivo": "No hay ninguna tienda abierta" }
	var costo: int = tienda_actual.precio_reroll
	if chatarra < costo:
		return { "ok": false, "motivo": "Chatarra insuficiente (%d/%d)" % [chatarra, costo] }
	chatarra -= costo
	tienda_actual.reponer()
	estado_cambiado.emit()
	return { "ok": true, "motivo": "" }

func salir_tienda() -> void:
	if tienda_actual == null:
		return
	nodos_mapa[nodo_actual_id].completado = true
	tienda_actual = null
	estado_cambiado.emit()
