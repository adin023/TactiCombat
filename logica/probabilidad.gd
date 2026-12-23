class_name Probabilidad
extends RefCounted

static func erf(x: float) -> float:
	var signo: float = 1.0 if x >= 0.0 else -1.0
	var ax: float = absf(x)
	var t: float = 1.0 / (1.0 + 0.3275911 * ax)
	var y: float = 1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-ax * ax)
	return signo * y

static func calcular_sigma_lin(distancia: float, kappa_modo: float, precision_arma: float, punteria: float) -> float:
	var denom: float = maxf(0.0001, precision_arma * punteria)
	return (Constantes.FACTOR_G * Constantes.SIGMA_0 * kappa_modo * distancia) / denom

static func probabilidad_impacto(sigma_lin: float, ha: float) -> float:
	if ha <= 0.0 or sigma_lin <= 0.0:
		return 0.0
	var raiz2_sigma: float = sqrt(2.0) * sigma_lin
	var px: float = erf(Constantes.SEMIANCHO_SILUETA / raiz2_sigma)
	var py: float = erf(ha / raiz2_sigma)
	return clampf(px * py, 0.0, 1.0)

static func resolver_proyectil(rng: RandomNumberGenerator, sigma_lin: float, ha: float, origen_3d: Vector3, mira_3d: Vector3) -> Dictionary:
	var err_x: float = rng.randfn(0.0, sigma_lin)
	var err_y: float = rng.randfn(0.0, sigma_lin)
	
	var impacto: bool = absf(err_x) <= Constantes.SEMIANCHO_SILUETA and absf(err_y) <= ha
	
	var dir: Vector3 = (mira_3d - origen_3d).normalized()
	var derecha: Vector3 = Vector3(-dir.z, 0.0, dir.x).normalized()
	var punto_impacto_3d: Vector3 = mira_3d + (derecha * err_x) + (Vector3.UP * err_y)
	
	return {
		"impacto": impacto,
		"error_m": Vector2(err_x, err_y),
		"traza_inicio": origen_3d,
		"traza_fin": punto_impacto_3d
	}
