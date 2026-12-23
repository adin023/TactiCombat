class_name Reliquia
extends RefCounted
## Objeto pasivo de toda la campaña (no pertenece a un soldado). Se compra en la tienda.

enum Efecto { CHATARRA_PCT, CURA_POST_COMBATE, DESCUENTO_PCT, STAT_ESCUADRON }

var id: String
var nombre: String
var descripcion: String
var efecto: Efecto
var valor: float
var precio: int
## Para STAT_ESCUADRON: la mejora que se aplica a todos los soldados (actuales y futuros).
var mejora: Mejora = null

func _init(p_id: String, p_nombre: String, p_desc: String, p_efecto: Efecto, p_valor: float, p_precio: int, p_mejora: Mejora = null) -> void:
	id = p_id
	nombre = p_nombre
	descripcion = p_desc
	efecto = p_efecto
	valor = p_valor
	precio = p_precio
	mejora = p_mejora
	if mejora != null:
		mejora.de_reliquia = true

static func catalogo() -> Array[Reliquia]:
	return [
		Reliquia.new("chatarrero", "Chatarrero Veterano", "+30% de chatarra tras cada combate", Efecto.CHATARRA_PCT, 0.30, 90),
		Reliquia.new("botiquin", "Botiquín de Campaña", "Cura 15 PV a todo el escuadrón tras cada combate", Efecto.CURA_POST_COMBATE, 15.0, 100),
		Reliquia.new("intendencia", "Intendencia Eficiente", "-20% en todos los precios de la tienda", Efecto.DESCUENTO_PCT, 0.20, 110),
		Reliquia.new("radio_mando", "Radio de Mando", "+8 UT máximas a todo el escuadrón", Efecto.STAT_ESCUADRON, 8.0, 120,
			Mejora.new("rel_radio", "Radio de Mando", "+8 UT máximas", Mejora.Tipo.STAT_UT_MAX, 8.0, Mejora.Rareza.RARA)),
		Reliquia.new("doctrina_trincheras", "Doctrina de Trincheras", "+0.20 m de cobertura a todo el escuadrón", Efecto.STAT_ESCUADRON, 0.20, 120,
			Mejora.new("rel_trincheras", "Doctrina de Trincheras", "+0.20 m de cobertura", Mejora.Tipo.STAT_COBERTURA, 0.20, Mejora.Rareza.RARA)),
		Reliquia.new("cartuchos_reforzados", "Cartuchos Reforzados", "+2 daño por impacto a todo el escuadrón", Efecto.STAT_ESCUADRON, 2.0, 130,
			Mejora.new("rel_cartuchos", "Cartuchos Reforzados", "+2 daño por impacto", Mejora.Tipo.DANO_EXTRA, 2.0, Mejora.Rareza.RARA))
	]
