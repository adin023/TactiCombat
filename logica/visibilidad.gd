class_name Visibilidad
extends RefCounted

## `bono_cobertura_m`: metros extra que el objetivo se agacha/oculta cuando YA está detrás de
## algo (mejoras "de trinchera"). Nunca lo oculta del todo (ALTURA_VISIBLE_MINIMA_CON_BONO).
static func evaluar_los(mapa: Mapa, origen: Vector2i, objetivo: Vector2i, bono_cobertura_m: float = 0.0) -> Dictionary:
	var suelo_origen: float = mapa.altura_suelo_m(origen)
	var suelo_obj: float = mapa.altura_suelo_m(objetivo)
	
	var z_ojo: float = suelo_origen + Constantes.ALTURA_ARMA
	var z_pies_obj: float = suelo_obj
	var z_cabeza_obj: float = suelo_obj + Constantes.ALTURA_SILUETA
	
	var delta := Vector2(objetivo - origen)
	var dist_2d: float = delta.length()
	
	if dist_2d < 0.001:
		return {
			"visible": false, "horizonte_m": z_cabeza_obj, "cobertura_efectiva": Constantes.ALTURA_SILUETA,
			"ha": 0.0, "bloqueador": origen, "distancia": 0.0, "fuera_de_rango_validado": true
		}
	
	var pasos: int = ceili(maxf(absf(delta.x), absf(delta.y)) * 2.0)
	var max_pendiente: float = -INF
	var celda_bloqueadora := Vector2i(-1, -1)
	
	for i: int in range(1, pasos + 1):
		var t: float = float(i) / float(pasos)
		var pos_f: Vector2 = Vector2(origen) + Vector2(0.5, 0.5) + delta * t
		var celda := Vector2i(floori(pos_f.x), floori(pos_f.y))
		
		if celda == origen:
			continue
			
		var dist_celda: float = Vector2(celda - origen).length()
		if dist_celda <= 0.001:
			continue
			
		var techo_obstaculo: float = mapa.altura_suelo_m(celda) + mapa.get_cobertura(celda)
		var pendiente: float = (techo_obstaculo - z_ojo) / dist_celda
		if pendiente > max_pendiente:
			max_pendiente = pendiente
			celda_bloqueadora = celda

	var horizonte_m: float = clampf(z_ojo + max_pendiente * dist_2d, z_pies_obj, z_cabeza_obj)
	var cobertura_efectiva: float = horizonte_m - z_pies_obj
	if bono_cobertura_m > 0.0 and cobertura_efectiva > 0.05:
		var tope: float = Constantes.ALTURA_SILUETA - Constantes.ALTURA_VISIBLE_MINIMA_CON_BONO
		cobertura_efectiva = maxf(cobertura_efectiva, minf(cobertura_efectiva + bono_cobertura_m, tope))
		horizonte_m = z_pies_obj + cobertura_efectiva
	var altura_visible: float = Constantes.ALTURA_SILUETA - cobertura_efectiva
	var visible: bool = altura_visible >= Constantes.EXPOSICION_MINIMA
	var ha: float = maxf(0.0, altura_visible * 0.5)
	
	var z_mira: float = horizonte_m + ha
	var origen_3d := Vector3(float(origen.x) + 0.5, z_ojo, float(origen.y) + 0.5)
	var mira_3d := Vector3(float(objetivo.x) + 0.5, z_mira, float(objetivo.y) + 0.5)
	
	return {
		"visible": visible,
		"horizonte_m": horizonte_m,
		"cobertura_efectiva": cobertura_efectiva,
		"ha": ha,
		"bloqueador": celda_bloqueadora,
		"distancia": origen_3d.distance_to(mira_3d),
		"origen_3d": origen_3d,
		"punto_de_mira_3d": mira_3d,
		"fuera_de_rango_validado": dist_2d < 3.0 or dist_2d > 30.0
	}
