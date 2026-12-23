class_name Mejora
extends RefCounted

enum Tipo { STAT_PUNTERIA, STAT_ARMA, STAT_UT_MAX, STAT_VIDA_MAX, DANO_EXTRA, STAT_COBERTURA }
enum Rareza { COMUN, RARA, EPICA }

const NOMBRES_RAREZA: Dictionary = { Rareza.COMUN: "Común", Rareza.RARA: "Rara", Rareza.EPICA: "Épica" }
const PRECIOS: Dictionary = { Rareza.COMUN: 30, Rareza.RARA: 55, Rareza.EPICA: 95 }

var id: String
var nombre: String
var descripcion: String
var tipo: Tipo
var valor: float
var rareza: Rareza = Rareza.COMUN
## true si la mejora la aporta una reliquia (se aplica a todo el escuadrón y no se lista en la ficha).
var de_reliquia: bool = false

func _init(p_id: String, p_nombre: String, p_desc: String, p_tipo: Tipo, p_valor: float, p_rareza: Rareza = Rareza.COMUN) -> void:
	id = p_id
	nombre = p_nombre
	descripcion = p_desc
	tipo = p_tipo
	valor = p_valor
	rareza = p_rareza

var precio: int:
	get:
		return int(PRECIOS[rareza])

var nombre_rareza: String:
	get:
		return String(NOMBRES_RAREZA[rareza])

static func color_rareza(r: int) -> Color:
	match r:
		Rareza.EPICA:
			return Color(0.78, 0.45, 1.0)
		Rareza.RARA:
			return Color(0.40, 0.70, 1.0)
	return Color(0.82, 0.82, 0.82)

## Copia independiente (cada soldado recibe su propia instancia).
func duplicar() -> Mejora:
	var m := Mejora.new(id, nombre, descripcion, tipo, valor, rareza)
	m.de_reliquia = de_reliquia
	return m

static func catalogo_base() -> Array[Mejora]:
	return [
		# --- Comunes ---
		Mejora.new("mira_holo", "Mira Holográfica", "+15% puntería", Tipo.STAT_PUNTERIA, 0.15, Rareza.COMUN),
		Mejora.new("canon_estriado", "Cañón Estriado", "+20% precisión del arma", Tipo.STAT_ARMA, 0.20, Rareza.COMUN),
		Mejora.new("servos_ligeros", "Servos Ligeros", "+15 UT máximas por turno", Tipo.STAT_UT_MAX, 15.0, Rareza.COMUN),
		Mejora.new("blindaje_ceramico", "Placas Cerámicas", "+25 vida máxima", Tipo.STAT_VIDA_MAX, 25.0, Rareza.COMUN),
		Mejora.new("entrenamiento_trinchera", "Entrenamiento de Trinchera", "+0.25 m de cobertura al estar tras un obstáculo", Tipo.STAT_COBERTURA, 0.25, Rareza.COMUN),
		# --- Raras ---
		Mejora.new("municion_perforante", "Munición Perforante", "+5 daño por impacto", Tipo.DANO_EXTRA, 5.0, Rareza.RARA),
		Mejora.new("mira_laser", "Mira Láser", "+30% puntería", Tipo.STAT_PUNTERIA, 0.30, Rareza.RARA),
		Mejora.new("canon_precision", "Cañón de Precisión", "+40% precisión del arma", Tipo.STAT_ARMA, 0.40, Rareza.RARA),
		Mejora.new("servos_hidraulicos", "Servos Hidráulicos", "+30 UT máximas por turno", Tipo.STAT_UT_MAX, 30.0, Rareza.RARA),
		Mejora.new("placas_titanio", "Placas de Titanio", "+50 vida máxima", Tipo.STAT_VIDA_MAX, 50.0, Rareza.RARA),
		Mejora.new("camuflaje", "Camuflaje Adaptativo", "+0.45 m de cobertura al estar tras un obstáculo", Tipo.STAT_COBERTURA, 0.45, Rareza.RARA),
		# --- Épicas ---
		Mejora.new("visor_neural", "Visor Neural", "+60% puntería", Tipo.STAT_PUNTERIA, 0.60, Rareza.EPICA),
		Mejora.new("municion_explosiva", "Munición Explosiva", "+9 daño por impacto", Tipo.DANO_EXTRA, 9.0, Rareza.EPICA),
		Mejora.new("exoesqueleto", "Exoesqueleto Pesado", "+80 vida máxima", Tipo.STAT_VIDA_MAX, 80.0, Rareza.EPICA),
		Mejora.new("manto_sombras", "Manto de Sombras", "+0.7 m de cobertura al estar tras un obstáculo", Tipo.STAT_COBERTURA, 0.70, Rareza.EPICA)
	]

static func catalogo_por_rareza(r: Rareza) -> Array[Mejora]:
	var lista: Array[Mejora] = []
	for m: Mejora in catalogo_base():
		if m.rareza == r:
			lista.append(m)
	return lista

## Pesos de rareza (común, rara, épica) según la etapa: más adelante salen mejores objetos.
static func pesos_rareza(etapa: int) -> Array[float]:
	if etapa <= 2:
		return [70.0, 27.0, 3.0]
	if etapa <= 4:
		return [45.0, 42.0, 13.0]
	return [25.0, 48.0, 27.0]

## Elige `cantidad` mejoras distintas (por id) con los pesos de rareza de la etapa.
static func elegir_aleatorias(rng: RandomNumberGenerator, etapa: int, cantidad: int, excluir_ids: Array[String] = []) -> Array[Mejora]:
	var resultado: Array[Mejora] = []
	var usados: Array[String] = excluir_ids.duplicate()
	var pesos: Array[float] = pesos_rareza(etapa)
	var guardia: int = 0
	while resultado.size() < cantidad and guardia < 200:
		guardia += 1
		var tirada: float = rng.randf() * (pesos[0] + pesos[1] + pesos[2])
		var rareza: Rareza = Rareza.COMUN
		if tirada >= pesos[0] + pesos[1]:
			rareza = Rareza.EPICA
		elif tirada >= pesos[0]:
			rareza = Rareza.RARA
		var pool: Array[Mejora] = catalogo_por_rareza(rareza)
		var m: Mejora = pool[rng.randi_range(0, pool.size() - 1)]
		if usados.has(m.id):
			continue
		usados.append(m.id)
		resultado.append(m)
	return resultado
