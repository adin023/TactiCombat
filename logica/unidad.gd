class_name Unidad
extends RefCounted

var id: int
var nombre: String
var equipo: int
var celda: Vector2i
## Descripción corta del tipo de soldado ("Fusilero", "Francotirador"...) para la interfaz.
var rol: String = ""

var ut_max: int = Constantes.UT_MAXIMAS
var ut: int = Constantes.UT_MAXIMAS
var vida_max: int = Constantes.VIDA_BASE
var vida: int = Constantes.VIDA_BASE
var punteria_base: float = 1.0
var precision_arma_base: float = Constantes.PRECISION_ARMA_BASE
var bono_dano: int = 0

var mejoras: Array[Mejora] = []

func _init(p_id: int, p_equipo: int, p_celda: Vector2i, p_nombre: String = "Soldado") -> void:
	id = p_id
	equipo = p_equipo
	celda = p_celda
	nombre = p_nombre

## Las mejoras de puntería y de arma son porcentajes sobre la base ("+15 %"), así valen igual
## con cualquier valor base (antes se sumaban, lo que solo era correcto con base 1.0).
var punteria: float:
	get:
		return punteria_base * (1.0 + _sumar(Mejora.Tipo.STAT_PUNTERIA))

var precision_arma: float:
	get:
		return precision_arma_base * (1.0 + _sumar(Mejora.Tipo.STAT_ARMA))

## Metros adicionales de silueta que se ocultan cuando la unidad ya está detrás de una cobertura.
var bono_cobertura_m: float:
	get:
		return _sumar(Mejora.Tipo.STAT_COBERTURA)

func _sumar(tipo: Mejora.Tipo) -> float:
	var total: float = 0.0
	for m: Mejora in mejoras:
		if m.tipo == tipo:
			total += m.valor
	return total

func aplicar_mejora(m: Mejora) -> void:
	mejoras.append(m)
	match m.tipo:
		Mejora.Tipo.STAT_UT_MAX:
			ut_max += int(m.valor)
			ut = ut_max
		Mejora.Tipo.STAT_VIDA_MAX:
			vida_max += int(m.valor)
			vida += int(m.valor)
		Mejora.Tipo.DANO_EXTRA:
			bono_dano += int(m.valor)

## Mejoras propias (sin las que vienen de reliquias), para mostrar en la ficha del soldado.
func mejoras_propias() -> Array[Mejora]:
	var lista: Array[Mejora] = []
	for m: Mejora in mejoras:
		if not m.de_reliquia:
			lista.append(m)
	return lista

func curar(cantidad: int) -> void:
	vida = mini(vida_max, vida + cantidad)

func esta_viva() -> bool:
	return vida > 0

func clonar() -> Unidad:
	var u := Unidad.new(id, equipo, celda, nombre)
	u.rol = rol
	u.ut_max = ut_max
	u.ut = ut
	u.vida_max = vida_max
	u.vida = vida
	u.punteria_base = punteria_base
	u.precision_arma_base = precision_arma_base
	u.bono_dano = bono_dano
	u.mejoras = mejoras.duplicate()
	return u
