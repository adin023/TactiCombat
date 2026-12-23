class_name Azar
extends RefCounted

static func rng_accion(semilla: int, turno: int, id_unidad: int, num_accion: int) -> RandomNumberGenerator:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var cadena: String = "%d:%d:%d:%d" % [semilla, turno, id_unidad, num_accion]
	ctx.update(cadena.to_utf8_buffer())
	var digest: PackedByteArray = ctx.finish()
	
	var rng := RandomNumberGenerator.new()
	rng.seed = digest.decode_s64(0)
	return rng

static func rng_campana(semilla_maestra: int, etapa: int, contexto: String) -> RandomNumberGenerator:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var cadena: String = "RUN:%d:ETAPA:%d:%s" % [semilla_maestra, etapa, contexto]
	ctx.update(cadena.to_utf8_buffer())
	var digest: PackedByteArray = ctx.finish()
	
	var rng := RandomNumberGenerator.new()
	rng.seed = digest.decode_s64(0)
	return rng
