class_name ArticuloTienda
extends RefCounted

enum Tipo { MEJORA, BOTIQUIN, RECLUTA, RELIQUIA }

var tipo: Tipo
var nombre: String
var descripcion: String
## Precio de lista (la reliquia de descuento se aplica al comprar, ver ControladorRun.precio_final).
var precio: int
var mejora: Mejora = null
var reliquia: Reliquia = null
var vendido: bool = false

func _init(p_tipo: Tipo, p_nombre: String, p_desc: String, p_precio: int) -> void:
	tipo = p_tipo
	nombre = p_nombre
	descripcion = p_desc
	precio = p_precio

## true si hay que elegir un soldado para comprarlo (mejoras y botiquín).
var requiere_soldado: bool:
	get:
		return tipo == Tipo.MEJORA or tipo == Tipo.BOTIQUIN

static func de_mejora(m: Mejora) -> ArticuloTienda:
	var a := ArticuloTienda.new(Tipo.MEJORA, m.nombre, m.descripcion, m.precio)
	a.mejora = m
	return a

static func de_reliquia(r: Reliquia) -> ArticuloTienda:
	var a := ArticuloTienda.new(Tipo.RELIQUIA, r.nombre, r.descripcion, r.precio)
	a.reliquia = r
	return a
