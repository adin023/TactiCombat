class_name NodoRuta
extends RefCounted

enum TipoNodo { COMBATE, ELITE, TALLER, JEFE, TIENDA }

const NOMBRES: Dictionary = {
	TipoNodo.COMBATE: "Combate",
	TipoNodo.ELITE: "Élite",
	TipoNodo.TALLER: "Taller",
	TipoNodo.JEFE: "Jefe",
	TipoNodo.TIENDA: "Tienda"
}

var id: int
var etapa: int
var tipo: TipoNodo
var siguientes: Array[int] = []
var completado: bool = false

func _init(p_id: int, p_etapa: int, p_tipo: TipoNodo) -> void:
	id = p_id
	etapa = p_etapa
	tipo = p_tipo

func nombre_tipo() -> String:
	return String(NOMBRES[tipo])
