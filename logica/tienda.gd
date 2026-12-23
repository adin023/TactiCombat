class_name Tienda
extends RefCounted
## Inventario de un nodo TIENDA. Se genera de forma determinista a partir de la semilla de la
## campaña, la etapa y el número de rerolls.

const MEJORAS_EN_STOCK: int = 4

var articulos: Array[ArticuloTienda] = []
var rerolls: int = 0
var etapa: int = 0
var semilla: int = 0

## `reliquias_poseidas`: ids que no deben volver a ofrecerse. `puede_reclutar`: hay hueco en el escuadrón.
static func generar(p_semilla: int, p_etapa: int, reliquias_poseidas: Array[String], puede_reclutar: bool) -> Tienda:
	var t := Tienda.new()
	t.semilla = p_semilla
	t.etapa = p_etapa
	t._reponer_mejoras()
	t._anadir_fijos(reliquias_poseidas, puede_reclutar)
	return t

func _rng(extra: String) -> RandomNumberGenerator:
	return Azar.rng_campana(semilla, etapa * 100 + rerolls, "TIENDA_" + extra)

func _reponer_mejoras() -> void:
	var rng: RandomNumberGenerator = _rng("MEJORAS")
	for m: Mejora in Mejora.elegir_aleatorias(rng, etapa, MEJORAS_EN_STOCK):
		articulos.append(ArticuloTienda.de_mejora(m))

func _anadir_fijos(reliquias_poseidas: Array[String], puede_reclutar: bool) -> void:
	articulos.append(ArticuloTienda.new(ArticuloTienda.Tipo.BOTIQUIN, "Botiquín", "Cura %d PV a un soldado" % Constantes.CURA_BOTIQUIN, Constantes.PRECIO_BOTIQUIN))
	if puede_reclutar:
		articulos.append(ArticuloTienda.new(ArticuloTienda.Tipo.RECLUTA, "Reclutar soldado", "Un nuevo soldado se une al escuadrón (máx. %d)" % Constantes.TAMANO_MAX_ESCUADRON, Constantes.PRECIO_RECLUTA))
	var disponibles: Array[Reliquia] = []
	for r: Reliquia in Reliquia.catalogo():
		if not reliquias_poseidas.has(r.id):
			disponibles.append(r)
	if not disponibles.is_empty():
		var rng: RandomNumberGenerator = Azar.rng_campana(semilla, etapa, "TIENDA_RELIQUIA")
		articulos.append(ArticuloTienda.de_reliquia(disponibles[rng.randi_range(0, disponibles.size() - 1)]))

var precio_reroll: int:
	get:
		return Constantes.PRECIO_REROLL_BASE + Constantes.PRECIO_REROLL_INCREMENTO * rerolls

## Cambia las mejoras sin vender (las vendidas y los artículos fijos se conservan).
func reponer() -> void:
	rerolls += 1
	var conservados: Array[ArticuloTienda] = []
	for a: ArticuloTienda in articulos:
		if a.tipo != ArticuloTienda.Tipo.MEJORA or a.vendido:
			conservados.append(a)
	articulos = conservados
	var rng: RandomNumberGenerator = _rng("MEJORAS")
	var excluir: Array[String] = []
	for a: ArticuloTienda in articulos:
		if a.mejora != null:
			excluir.append(a.mejora.id)
	var nuevas: Array[Mejora] = Mejora.elegir_aleatorias(rng, etapa, MEJORAS_EN_STOCK - _contar_vendidas_mejora(), excluir)
	var resultado: Array[ArticuloTienda] = []
	for m: Mejora in nuevas:
		resultado.append(ArticuloTienda.de_mejora(m))
	# Las mejoras nuevas van primero, igual que en la generación inicial.
	resultado.append_array(articulos)
	articulos = resultado

func _contar_vendidas_mejora() -> int:
	var n: int = 0
	for a: ArticuloTienda in articulos:
		if a.tipo == ArticuloTienda.Tipo.MEJORA and a.vendido:
			n += 1
	return n
