class_name ControladorTactico
extends RefCounted

signal turno_iniciado(equipo: int, num_turno: int)
signal unidad_movida(id_unidad: int, ruta: Array[Vector2i], ut_restantes: int)
signal disparo_resuelto(resultado: Dictionary)
signal partida_terminada(equipo_ganador: int)
## Un proyectil chocó contra una cobertura: hp restante y si esa cobertura quedó destruida.
signal cobertura_danada(celda: Vector2i, hp: int, destruida: bool)

var mapa: Mapa
var unidades: Array[Unidad] = []
var semilla_inicial: int = 0
var turno_actual: int = 1
var equipos: Array[int] = []
var idx_equipo_activo: int = 0
var contador_acciones: int = 0
var partida_finalizada: bool = false
var registro: Array[Dictionary] = []

func iniciar(p_mapa: Mapa, p_unidades: Array[Unidad], p_semilla: int) -> void:
	# Se trabaja sobre una copia: las coberturas se destruyen durante el combate y el mapa original
	# debe quedar intacto para poder reproducir la partida (reproducir()).
	mapa = p_mapa.clonar()
	unidades.clear()
	equipos.clear()
	registro.clear()
	semilla_inicial = p_semilla
	turno_actual = 1
	contador_acciones = 0
	partida_finalizada = false
	
	for u: Unidad in p_unidades:
		unidades.append(u)
		if not equipos.has(u.equipo):
			equipos.append(u.equipo)
	equipos.sort()
	idx_equipo_activo = 0
	_iniciar_turno_equipo()

func _iniciar_turno_equipo() -> void:
	var eq: int = equipo_activo()
	for u: Unidad in unidades:
		if u.esta_viva() and u.equipo == eq:
			u.ut = u.ut_max
	turno_iniciado.emit(eq, turno_actual)

func equipo_activo() -> int:
	return equipos[idx_equipo_activo] if equipos.size() > 0 else -1

func obtener_unidad(id_u: int) -> Unidad:
	for u: Unidad in unidades:
		if u.id == id_u:
			return u
	return null

func _celdas_ocupadas(excluir_id: int = -1) -> Dictionary:
	var oc: Dictionary = {}
	for u: Unidad in unidades:
		if u.esta_viva() and u.id != excluir_id:
			oc[u.celda] = u.id
	return oc

func consultar_alcance(id_unidad: int) -> Dictionary:
	var u: Unidad = obtener_unidad(id_unidad)
	if not u or not u.esta_viva() or u.equipo != equipo_activo():
		return { "costos": {}, "padres": {} }
	return Movimiento.calcular_alcance(mapa, u.celda, u.ut, _celdas_ocupadas(u.id))

func evaluar_disparo(id_atacante: int, origen_hipotetico: Vector2i, ut_disponibles: int, id_objetivo: int) -> Dictionary:
	var atk: Unidad = obtener_unidad(id_atacante)
	var obj: Unidad = obtener_unidad(id_objetivo)
	if not atk or not obj or not atk.esta_viva() or not obj.esta_viva():
		return { "valido": false }
		
	var los: Dictionary = Visibilidad.evaluar_los(mapa, origen_hipotetico, obj.celda, obj.bono_cobertura_m)
	if not bool(los["visible"]):
		return { "valido": false, "los": los }
		
	var modos_info: Dictionary = {}
	var dist: float = float(los["distancia"])
	var ha: float = float(los["ha"])
	
	for modo_key: int in Constantes.MODOS:
		var cfg: Dictionary = Constantes.MODOS[modo_key]
		var sigma: float = Probabilidad.calcular_sigma_lin(dist, float(cfg["kappa"]), atk.precision_arma, atk.punteria)
		var prob: float = Probabilidad.probabilidad_impacto(sigma, ha)
		var proyectiles: int = int(cfg["proyectiles"])
		var costo_ut: int = int(cfg["ut"])
		
		modos_info[modo_key] = {
			"nombre": String(cfg["nombre"]),
			"ut": costo_ut,
			"alcanza_ut": ut_disponibles >= costo_ut,
			"sigma_m": sigma,
			"probabilidad_proyectil": prob,
			"impactos_esperados": prob * float(proyectiles),
			"proyectiles": proyectiles
		}
		
	return {
		"valido": true,
		"los": los,
		"origen_3d": los["origen_3d"],
		"punto_de_mira_3d": los["punto_de_mira_3d"],
		"bloqueador": los["bloqueador"],
		"cobertura_efectiva": los["cobertura_efectiva"],
		"modos": modos_info
	}

func consultar_disparo(id_atacante: int, id_objetivo: int) -> Dictionary:
	var atk: Unidad = obtener_unidad(id_atacante)
	if not atk:
		return { "valido": false }
	return evaluar_disparo(id_atacante, atk.celda, atk.ut, id_objetivo)

## Celdas de las unidades vivas que NO son del equipo dado (los tiradores que amenazan a ese equipo).
func celdas_enemigas_de(equipo: int) -> Array[Vector2i]:
	var celdas: Array[Vector2i] = []
	for u: Unidad in unidades:
		if u.esta_viva() and u.equipo != equipo:
			celdas.append(u.celda)
	return celdas

## Cobertura que tendría la unidad `id_unidad` si estuviera en `celda` frente a los enemigos actuales.
func cobertura_en_celda(id_unidad: int, celda: Vector2i) -> Dictionary:
	var u: Unidad = obtener_unidad(id_unidad)
	if not u:
		return { "nivel": Cobertura.Nivel.EXPUESTA, "amenazas": 0, "tapado_medio": 0.0, "peor": 0.0, "puntaje": 0.0 }
	return Cobertura.evaluar_celda(mapa, celda, celdas_enemigas_de(u.equipo), u.bono_cobertura_m)

func mover(id_unidad: int, destino: Vector2i) -> bool:
	if partida_finalizada:
		return false
	var u: Unidad = obtener_unidad(id_unidad)
	if not u or not u.esta_viva() or u.equipo != equipo_activo():
		return false
		
	var alcance: Dictionary = consultar_alcance(id_unidad)
	var costos: Dictionary = alcance["costos"]
	if not costos.has(destino):
		return false
		
	var costo_ut: int = int(costos[destino])
	var ruta: Array[Vector2i] = Movimiento.reconstruir_ruta(alcance["padres"], u.celda, destino)
	
	u.celda = destino
	u.ut -= costo_ut
	contador_acciones += 1
	
	registro.append({ "tipo": "mover", "id": id_unidad, "destino": destino })
	unidad_movida.emit(id_unidad, ruta, u.ut)
	return true

func disparar(id_atacante: int, id_objetivo: int, modo: Constantes.ModoDisparo) -> bool:
	if partida_finalizada:
		return false
	var atk: Unidad = obtener_unidad(id_atacante)
	var obj: Unidad = obtener_unidad(id_objetivo)
	if not atk or not obj or not atk.esta_viva() or not obj.esta_viva():
		return false
	if atk.equipo != equipo_activo() or atk.equipo == obj.equipo:
		return false
		
	var eval: Dictionary = consultar_disparo(id_atacante, id_objetivo)
	if not bool(eval.get("valido", false)):
		return false
		
	var modos: Dictionary = eval["modos"]
	var info_modo: Dictionary = modos[modo]
	if not bool(info_modo["alcanza_ut"]):
		return false
		
	atk.ut -= int(info_modo["ut"])
	contador_acciones += 1
	var rng: RandomNumberGenerator = Azar.rng_accion(semilla_inicial, turno_actual, atk.id, contador_acciones)
	
	var trazas: Array[Dictionary] = []
	var impactos_totales: int = 0
	var sigma: float = float(info_modo["sigma_m"])
	var los: Dictionary = eval["los"]
	var ha: float = float(los["ha"])
	var origen_3d: Vector3 = eval["origen_3d"]
	var mira_3d: Vector3 = eval["punto_de_mira_3d"]
	
	# Un proyectil que falla POR DEBAJO de la parte visible de la silueta choca contra lo que
	# tapa al objetivo: daña esa cobertura (y puede destruirla).
	var bloqueador: Vector2i = los["bloqueador"]
	var hay_cobertura_tapando: bool = float(los["cobertura_efectiva"]) > 0.05 and mapa.get_cobertura(bloqueador) > 0.001
	var coberturas_afectadas: Array[Dictionary] = []
	
	for i: int in range(int(info_modo["proyectiles"])):
		var res: Dictionary = Probabilidad.resolver_proyectil(rng, sigma, ha, origen_3d, mira_3d)
		trazas.append(res)
		if bool(res["impacto"]):
			impactos_totales += 1
		elif hay_cobertura_tapando and mapa.get_cobertura(bloqueador) > 0.001 and Vector2(res["error_m"]).y < -ha:
			var estado: Dictionary = mapa.danar_cobertura(bloqueador, Constantes.DANO_A_COBERTURA)
			coberturas_afectadas.append({ "celda": bloqueador, "hp": int(estado["hp"]), "destruida": bool(estado["destruida"]) })
			cobertura_danada.emit(bloqueador, int(estado["hp"]), bool(estado["destruida"]))
			
	var dano_total: int = impactos_totales * (Constantes.DANO_IMPACTO + atk.bono_dano)
	obj.vida = maxi(0, obj.vida - dano_total)
	
	registro.append({ "tipo": "disparar", "id": id_atacante, "objetivo": id_objetivo, "modo": modo })
	
	var resultado: Dictionary = {
		"atacante": id_atacante,
		"objetivo": id_objetivo,
		"modo": modo,
		"impactos": impactos_totales,
		"dano": dano_total,
		"vida_restante": obj.vida,
		"traza": trazas,
		"coberturas": coberturas_afectadas
	}
	disparo_resuelto.emit(resultado)
	_verificar_victoria()
	return true

func terminar_turno() -> void:
	if partida_finalizada:
		return
	contador_acciones += 1
	registro.append({ "tipo": "terminar_turno" })
	
	idx_equipo_activo = (idx_equipo_activo + 1) % equipos.size()
	if idx_equipo_activo == 0:
		turno_actual += 1
	_iniciar_turno_equipo()

func _verificar_victoria() -> void:
	var equipos_vivos: Dictionary = {}
	for u: Unidad in unidades:
		if u.esta_viva():
			equipos_vivos[u.equipo] = true
	if equipos_vivos.size() <= 1:
		partida_finalizada = true
		var ganador: int = int(equipos_vivos.keys()[0]) if equipos_vivos.size() == 1 else -1
		partida_terminada.emit(ganador)

func hash_estado() -> String:
	var estado: String = "T:%d|E:%d|A:%d|" % [turno_actual, equipo_activo(), contador_acciones]
	for u: Unidad in unidades:
		estado += "U%d(%d,%d,v:%d,ut:%d);" % [u.id, u.celda.x, u.celda.y, u.vida, u.ut]
	return estado.sha256_text()

static func reproducir(p_mapa: Mapa, unidades_iniciales: Array[Unidad], p_semilla: int, acciones: Array[Dictionary]) -> ControladorTactico:
	var ctrl := ControladorTactico.new()
	var clones: Array[Unidad] = []
	for u: Unidad in unidades_iniciales:
		clones.append(u.clonar())
	ctrl.iniciar(p_mapa, clones, p_semilla)
	
	for acc: Dictionary in acciones:
		match String(acc["tipo"]):
			"mover":
				ctrl.mover(int(acc["id"]), acc["destino"])
			"disparar":
				ctrl.disparar(int(acc["id"]), int(acc["objetivo"]), int(acc["modo"]) as Constantes.ModoDisparo)
			"terminar_turno":
				ctrl.terminar_turno()
	return ctrl
