class_name Constantes
extends RefCounted

const ALTURA_NIVEL: float = 0.5
const ALTURA_ARMA: float = 1.5
const ALTURA_SILUETA: float = 1.8
const SEMIANCHO_SILUETA: float = 0.25
const EXPOSICION_MINIMA: float = 0.1

const FACTOR_G: float = 1.0925
const SIGMA_0: float = 0.010

const UT_MAXIMAS: int = 100
const COSTO_ORTOGONAL: int = 4
const COSTO_DIAGONAL: int = 6
const COSTO_SUBIDA_NIVEL: int = 2

const VIDA_BASE: int = 100
## Daño de un proyectil. Con la precisión base de abajo, un soldado necesita ~7 impactos para
## abatir a otro: los combates duran varios turnos y la cobertura tiene tiempo de importar.
const DANO_IMPACTO: int = 15
## Precisión del fusil estándar (multiplica a 1 / sigma). Con 1.0 el acierto a 10 m era ~98 % incluso
## tras un árbol, es decir, la cobertura no cambiaba nada.
const PRECISION_ARMA_BASE: float = 0.4

# --- Coberturas ---------------------------------------------------------------------------
enum TipoCobertura { NINGUNA = 0, ARBUSTO = 1, ROCA = 2, ARBOL = 3 }

## altura (m) = cuánto de la silueta tapa; hp = resistencia antes de destruirse.
const COBERTURAS: Dictionary = {
	TipoCobertura.ARBUSTO: { "nombre": "Arbusto", "altura": 0.9, "hp": 45 },
	TipoCobertura.ROCA: { "nombre": "Roca", "altura": 1.0, "hp": 120 },
	TipoCobertura.ARBOL: { "nombre": "Árbol", "altura": 1.5, "hp": 90 }
}
## Daño que recibe una cobertura por cada proyectil que choca contra ella.
const DANO_A_COBERTURA: int = 15
## Fracción de la silueta tapada a partir de la cual la cobertura cuenta como parcial / fuerte.
const UMBRAL_COBERTURA_PARCIAL: float = 0.10
const UMBRAL_COBERTURA_FUERTE: float = 0.45
## Con bonos de cobertura nunca se llega a ocultar del todo: siempre queda esta altura visible.
const ALTURA_VISIBLE_MINIMA_CON_BONO: float = 0.25

# --- Campaña ------------------------------------------------------------------------------
const ETAPAS_CAMPANA: int = 7
const TAMANO_MAX_ESCUADRON: int = 4
const CHATARRA_INICIAL: int = 70
const PRECIO_REROLL_BASE: int = 15
const PRECIO_REROLL_INCREMENTO: int = 10
const PRECIO_BOTIQUIN: int = 25
const PRECIO_RECLUTA: int = 90
const CURA_BOTIQUIN: int = 50

enum ModoDisparo { SIMPLE, RAFAGA, PRECISION }

const MODOS: Dictionary = {
	ModoDisparo.SIMPLE: { "nombre": "Simple", "proyectiles": 1, "ut": 20, "kappa": 1.0 },
	ModoDisparo.RAFAGA: { "nombre": "Ráfaga", "proyectiles": 3, "ut": 45, "kappa": 1.4 },
	ModoDisparo.PRECISION: { "nombre": "Precisión", "proyectiles": 1, "ut": 50, "kappa": 0.4 }
}
