extends Control
## Pantalla de campaña roguelike: mapa de ruta por etapas, recompensas, tienda y fin de partida.
## Todo el estado vive en ControladorRun; aquí solo se dibuja y se reenvían los clics.

const COLOR_FONDO: Color = Color(0.085, 0.095, 0.125)
const COLOR_CHATARRA: Color = Color(1.0, 0.82, 0.30)
const ANCHO_TARJETA: float = 262.0
const COLORES_NODO: Dictionary = {
	NodoRuta.TipoNodo.COMBATE: Color(0.25, 0.36, 0.58),
	NodoRuta.TipoNodo.ELITE: Color(0.68, 0.26, 0.20),
	NodoRuta.TipoNodo.TALLER: Color(0.22, 0.52, 0.32),
	NodoRuta.TipoNodo.TIENDA: Color(0.70, 0.52, 0.14),
	NodoRuta.TipoNodo.JEFE: Color(0.52, 0.22, 0.64)
}
const DESCRIPCION_NODO: Dictionary = {
	NodoRuta.TipoNodo.COMBATE: "Combate: gana chatarra y eliges 1 de 3 mejoras.",
	NodoRuta.TipoNodo.ELITE: "Élite: un enemigo más y más duros, pero más chatarra.",
	NodoRuta.TipoNodo.TALLER: "Taller: cura al escuadrón (45% de su vida máxima).",
	NodoRuta.TipoNodo.TIENDA: "Tienda: compra mejoras, botiquines, reliquias y reclutas.",
	NodoRuta.TipoNodo.JEFE: "Jefe: el combate final de la campaña."
}

var run := ControladorRun.new()
var escena_batalla_packed: PackedScene = preload("res://escena/batalla.tscn")
var batalla_activa: Node2D = null

## Soldado que recibe las mejoras y botiquines que se elijan o compren.
var unidad_sel_id: int = -1
## Último aviso (compra rechazada, etc.).
var mensaje: String = ""
## {} mientras la campaña sigue; { "victoria": bool, "etapa": int } al terminar.
var resultado_final: Dictionary = {}

var _caja_superior: HBoxContainer = null
var _caja_reliquias: HFlowContainer = null
var _caja_escuadron: HBoxContainer = null
var _caja_principal: VBoxContainer = null

func _ready() -> void:
	randomize()
	_construir_esqueleto()
	run.estado_cambiado.connect(_redibujar)
	run.combate_preparado.connect(_iniciar_combate_tactico)
	run.run_terminada.connect(_on_run_terminada)
	run.iniciar_nueva_run(randi())

# ------------------------------------------------------------------------------ esqueleto

func _construir_esqueleto() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = COLOR_FONDO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)

	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado: String in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 14)
	add_child(margen)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margen.add_child(layout)

	_caja_superior = HBoxContainer.new()
	_caja_superior.add_theme_constant_override("separation", 18)
	layout.add_child(_caja_superior)

	_caja_reliquias = HFlowContainer.new()
	_caja_reliquias.add_theme_constant_override("h_separation", 10)
	layout.add_child(_caja_reliquias)

	_caja_escuadron = HBoxContainer.new()
	_caja_escuadron.add_theme_constant_override("separation", 8)
	layout.add_child(_caja_escuadron)

	layout.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)

	_caja_principal = VBoxContainer.new()
	_caja_principal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_caja_principal.add_theme_constant_override("separation", 10)
	scroll.add_child(_caja_principal)

# ------------------------------------------------------------------------------ utilidades de UI

static func _vaciar(nodo: Node) -> void:
	for hijo: Node in nodo.get_children():
		nodo.remove_child(hijo)
		hijo.queue_free()

static func _estilo(fondo: Color, borde: Color = Color(0, 0, 0, 0), ancho_borde: int = 0, radio: int = 6) -> StyleBoxFlat:
	var e := StyleBoxFlat.new()
	e.bg_color = fondo
	e.border_color = borde
	e.set_border_width_all(ancho_borde)
	e.set_corner_radius_all(radio)
	e.content_margin_left = 10
	e.content_margin_right = 10
	e.content_margin_top = 8
	e.content_margin_bottom = 8
	return e

## `ajustar` = partir el texto en varias líneas. Solo debe usarse dentro de una caja vertical
## (ancho definido); en una caja horizontal el texto se comprimiría a una letra de ancho.
static func _etiqueta(texto: String, tam: int = 16, color: Color = Color(1, 1, 1), ajustar: bool = true) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	if ajustar:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Panel con borde y una caja vertical dentro; devuelve la caja para ir añadiendo contenido.
static func _tarjeta(padre: Node, fondo: Color, borde: Color = Color(0, 0, 0, 0), ancho_borde: int = 0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _estilo(fondo, borde, ancho_borde))
	padre.add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 4)
	panel.add_child(caja)
	return caja

static func _boton(texto: String, al_pulsar: Callable, habilitado: bool = true, tooltip: String = "") -> Button:
	var b := Button.new()
	b.text = texto
	b.disabled = not habilitado
	b.tooltip_text = tooltip
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _estilo(Color(0.20, 0.26, 0.36), Color(0.42, 0.52, 0.68), 1, 5))
	b.add_theme_stylebox_override("hover", _estilo(Color(0.28, 0.36, 0.50), Color(0.75, 0.85, 1.0), 1, 5))
	b.add_theme_stylebox_override("pressed", _estilo(Color(0.14, 0.18, 0.26), Color(0.75, 0.85, 1.0), 1, 5))
	b.add_theme_stylebox_override("disabled", _estilo(Color(0.12, 0.14, 0.18), Color(0.22, 0.25, 0.31), 1, 5))
	b.pressed.connect(al_pulsar)
	return b

func _soldado_seleccionado() -> Unidad:
	for u: Unidad in run.escuadron:
		if u.id == unidad_sel_id:
			return u
	return null

# ------------------------------------------------------------------------------ dibujo general

func _redibujar() -> void:
	# Que el soldado elegido siga existiendo (puede haber muerto en el combate).
	if _soldado_seleccionado() == null:
		unidad_sel_id = run.escuadron[0].id if not run.escuadron.is_empty() else -1
	_dibujar_barra_superior()
	_dibujar_reliquias()
	_dibujar_escuadron()
	_vaciar(_caja_principal)
	if not resultado_final.is_empty():
		_dibujar_fin()
	elif run.tienda_actual != null:
		_dibujar_tienda()
	elif not run.recompensa_pendiente.is_empty():
		_dibujar_recompensa()
	else:
		_dibujar_ruta()

func _dibujar_barra_superior() -> void:
	_vaciar(_caja_superior)
	var etapa: int = clampi(run.etapa_actual, 0, Constantes.ETAPAS_CAMPANA)
	_caja_superior.add_child(_etiqueta("CAMPAÑA  |  Etapa %d / %d" % [maxi(1, etapa), Constantes.ETAPAS_CAMPANA], 20, Color(1, 1, 1), false))
	var relleno := Control.new()
	relleno.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_caja_superior.add_child(relleno)
	_caja_superior.add_child(_etiqueta("Chatarra: %d" % run.chatarra, 20, COLOR_CHATARRA, false))
	_caja_superior.add_child(_etiqueta("Semilla %d" % run.semilla_maestra, 12, Color(1, 1, 1, 0.45), false))

func _dibujar_reliquias() -> void:
	_vaciar(_caja_reliquias)
	_caja_reliquias.visible = not run.reliquias.is_empty()
	if run.reliquias.is_empty():
		return
	_caja_reliquias.add_child(_etiqueta("Reliquias:", 14, Color(1, 1, 1, 0.7), false))
	for r: Reliquia in run.reliquias:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", _estilo(Color(0.30, 0.20, 0.42), Color(0.78, 0.55, 1.0), 1, 10))
		chip.tooltip_text = r.descripcion
		chip.add_child(_etiqueta(r.nombre, 13, Color(1, 1, 1), false))
		_caja_reliquias.add_child(chip)

func _dibujar_escuadron() -> void:
	_vaciar(_caja_escuadron)
	if run.escuadron.is_empty():
		_caja_escuadron.add_child(_etiqueta("Sin supervivientes.", 16, Color(1.0, 0.5, 0.5), false))
		return
	for u: Unidad in run.escuadron:
		_caja_escuadron.add_child(_tarjeta_soldado(u))

func _tarjeta_soldado(u: Unidad) -> Control:
	var seleccionado: bool = (u.id == unidad_sel_id)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _estilo(
		Color(0.16, 0.19, 0.25) if seleccionado else Color(0.12, 0.14, 0.18),
		Color(1.0, 0.85, 0.30) if seleccionado else Color(0.28, 0.32, 0.40), 2 if seleccionado else 1))
	panel.tooltip_text = "Clic para elegir a este soldado: recibirá las mejoras y botiquines."
	var id_u: int = u.id
	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			unidad_sel_id = id_u
			_redibujar()
	)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 3)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(caja)

	caja.add_child(_etiqueta("%s  ·  %s" % [u.nombre, u.rol], 15, Color(1.0, 0.92, 0.55) if seleccionado else Color(1, 1, 1)))

	var barra := ProgressBar.new()
	barra.min_value = 0.0
	barra.max_value = float(u.vida_max)
	barra.value = float(u.vida)
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0, 12)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ratio: float = float(u.vida) / float(u.vida_max)
	var color_vida: Color = Color(0.35, 0.85, 0.40) if ratio > 0.6 else (Color(0.95, 0.78, 0.25) if ratio > 0.3 else Color(0.92, 0.32, 0.30))
	barra.add_theme_stylebox_override("fill", _estilo(color_vida, Color(0, 0, 0, 0), 0, 3))
	barra.add_theme_stylebox_override("background", _estilo(Color(0.05, 0.06, 0.09), Color(0, 0, 0, 0), 0, 3))
	caja.add_child(barra)

	caja.add_child(_etiqueta("PV %d/%d   UT %d" % [u.vida, u.vida_max, u.ut_max], 12, Color(1, 1, 1, 0.85)))
	caja.add_child(_etiqueta("Punt. x%.2f  Prec. x%.2f  Cob. +%.2f m  Daño %d" % [u.punteria, u.precision_arma, u.bono_cobertura_m, Constantes.DANO_IMPACTO + u.bono_dano], 12, Color(1, 1, 1, 0.7)))

	var propias: Array[Mejora] = u.mejoras_propias()
	for i: int in range(mini(propias.size(), 4)):
		var l := _etiqueta("• " + propias[i].nombre, 12, Mejora.color_rareza(propias[i].rareza))
		l.tooltip_text = propias[i].descripcion
		caja.add_child(l)
	if propias.size() > 4:
		caja.add_child(_etiqueta("+%d más..." % (propias.size() - 4), 12, Color(1, 1, 1, 0.6)))
	return panel

# ------------------------------------------------------------------------------ vista: ruta

func _dibujar_ruta() -> void:
	var disponibles: Array[NodoRuta] = run.obtener_nodos_disponibles()
	var ids_disp: Array[int] = []
	for n: NodoRuta in disponibles:
		ids_disp.append(n.id)

	var titulo: String = "Elige dónde empezar" if run.nodo_actual_id == -1 else "Elige tu próximo destino"
	_caja_principal.add_child(_etiqueta(titulo, 24, Color(1.0, 0.92, 0.55)))
	if run.combates_ganados == 0:
		_caja_principal.add_child(_etiqueta("Cada victoria da chatarra y una mejora. Las bajas son permanentes: cuida a tus soldados, aprovecha las coberturas y gasta la chatarra en la tienda. Sobrevive a %d etapas y derrota al jefe." % Constantes.ETAPAS_CAMPANA, 14, Color(1, 1, 1, 0.75)))
	elif not run.ultimo_botin.is_empty():
		_caja_principal.add_child(_etiqueta("Último combate: +%d chatarra; el escuadrón recuperó el %d%% de su vida." % [int(run.ultimo_botin["chatarra"]), int(run.ultimo_botin["cura_pct"])], 14, Color(1, 1, 1, 0.75)))

	var columnas := HBoxContainer.new()
	columnas.add_theme_constant_override("separation", 10)
	_caja_principal.add_child(columnas)

	for e: int in range(Constantes.ETAPAS_CAMPANA):
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columnas.add_child(col)
		col.add_child(_etiqueta("Etapa %d" % (e + 1), 14, Color(1, 1, 1, 0.6)))
		for n: NodoRuta in run.nodos_mapa:
			if n.etapa == e:
				col.add_child(_boton_nodo(n, ids_disp.has(n.id)))

	var leyenda := VBoxContainer.new()
	leyenda.add_theme_constant_override("separation", 2)
	_caja_principal.add_child(leyenda)
	for tipo: int in DESCRIPCION_NODO:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		var cuadro := ColorRect.new()
		cuadro.color = COLORES_NODO[tipo]
		cuadro.custom_minimum_size = Vector2(12, 12)
		cuadro.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(cuadro)
		fila.add_child(_etiqueta(String(DESCRIPCION_NODO[tipo]), 12, Color(1, 1, 1, 0.7), false))
		leyenda.add_child(fila)

func _boton_nodo(n: NodoRuta, disponible: bool) -> Button:
	var color: Color = COLORES_NODO[n.tipo]
	var es_actual: bool = (n.id == run.nodo_actual_id)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 46)
	b.text = n.nombre_tipo()
	b.tooltip_text = String(DESCRIPCION_NODO[n.tipo])
	var base: Color = color if (disponible or es_actual) else color.darkened(0.55)
	b.add_theme_stylebox_override("normal", _estilo(base, Color(1.0, 0.92, 0.55) if disponible else color.lightened(0.15), 2 if (disponible or es_actual) else 1))
	b.add_theme_stylebox_override("hover", _estilo(color.lightened(0.18), Color(1, 1, 1), 2))
	b.add_theme_stylebox_override("pressed", _estilo(color.darkened(0.2), Color(1, 1, 1), 2))
	b.add_theme_stylebox_override("disabled", _estilo(base, color.lightened(0.15) if es_actual else Color(0, 0, 0, 0), 1))
	if n.completado:
		b.text = n.nombre_tipo() + " (hecho)"
	elif es_actual:
		b.text = n.nombre_tipo() + " (actual)"
	b.disabled = not disponible
	var id_n: int = n.id
	b.pressed.connect(func() -> void:
		mensaje = ""
		run.seleccionar_nodo(id_n)
	)
	return b

# ------------------------------------------------------------------------------ vista: recompensa

func _dibujar_recompensa() -> void:
	var u: Unidad = _soldado_seleccionado()
	_caja_principal.add_child(_etiqueta("¡Victoria!", 26, Color(0.55, 0.95, 0.55)))
	_caja_principal.add_child(_etiqueta("+%d chatarra. El escuadrón recuperó el %d%% de su vida." % [int(run.ultimo_botin.get("chatarra", 0)), int(run.ultimo_botin.get("cura_pct", 0))], 15, Color(1, 1, 1, 0.8)))
	_caja_principal.add_child(_etiqueta("Elige una mejora para %s (clic en otra tarjeta de arriba para cambiar de soldado):" % (u.nombre if u != null else "?"), 16, Color(1.0, 0.92, 0.55)))

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	_caja_principal.add_child(fila)
	for m: Mejora in run.recompensa_pendiente:
		var caja: VBoxContainer = _tarjeta(fila, Color(0.13, 0.15, 0.20), Mejora.color_rareza(m.rareza), 2)
		caja.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caja.add_child(_etiqueta(m.nombre_rareza.to_upper(), 12, Mejora.color_rareza(m.rareza)))
		caja.add_child(_etiqueta(m.nombre, 18))
		caja.add_child(_etiqueta(m.descripcion, 14, Color(1, 1, 1, 0.8)))
		var mejora_ref: Mejora = m
		caja.add_child(_boton("Elegir", func() -> void:
			if run.reclamar_recompensa(unidad_sel_id, mejora_ref):
				mensaje = ""
		, u != null))
	_caja_principal.add_child(_boton("Saltar (+%d chatarra)" % ControladorRun.CHATARRA_POR_SALTAR, func() -> void: run.saltar_recompensa()))

# ------------------------------------------------------------------------------ vista: tienda

func _dibujar_tienda() -> void:
	var t: Tienda = run.tienda_actual
	var u: Unidad = _soldado_seleccionado()
	var cabecera := HBoxContainer.new()
	cabecera.add_theme_constant_override("separation", 12)
	_caja_principal.add_child(cabecera)
	var titulo: Label = _etiqueta("Tienda de campaña", 26, COLOR_CHATARRA, false)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(titulo)
	var costo_reroll: int = t.precio_reroll
	cabecera.add_child(_boton("Cambiar mejoras (%d chatarra)" % costo_reroll, func() -> void:
		mensaje = ""   # si la acción sale bien, ControladorRun redibuja con el aviso ya vacío
		var r: Dictionary = run.reroll_tienda()
		if not bool(r["ok"]):
			mensaje = String(r["motivo"])
			_redibujar()
	, run.chatarra >= costo_reroll, "Renueva las mejoras que no hayas comprado."))
	cabecera.add_child(_boton("Salir de la tienda", func() -> void:
		mensaje = ""
		run.salir_tienda()
	))
	if mensaje != "":
		_caja_principal.add_child(_etiqueta(mensaje, 15, Color(1.0, 0.6, 0.5)))
	_caja_principal.add_child(_etiqueta("Soldado elegido: %s (clic en una tarjeta de arriba para cambiarlo). Las mejoras y botiquines son para él." % (u.nombre if u != null else "?"), 14, Color(1, 1, 1, 0.8)))

	var rejilla := HFlowContainer.new()
	rejilla.add_theme_constant_override("h_separation", 10)
	rejilla.add_theme_constant_override("v_separation", 10)
	_caja_principal.add_child(rejilla)
	for i: int in range(t.articulos.size()):
		rejilla.add_child(_tarjeta_articulo(i, t.articulos[i], u))

func _tarjeta_articulo(indice: int, a: ArticuloTienda, u: Unidad) -> Control:
	var color_borde: Color = Color(0.35, 0.40, 0.50)
	var etiqueta_tipo: String = ""
	match a.tipo:
		ArticuloTienda.Tipo.MEJORA:
			color_borde = Mejora.color_rareza(a.mejora.rareza)
			etiqueta_tipo = "MEJORA · " + a.mejora.nombre_rareza.to_upper()
		ArticuloTienda.Tipo.BOTIQUIN:
			color_borde = Color(0.40, 0.85, 0.50)
			etiqueta_tipo = "BOTIQUÍN"
		ArticuloTienda.Tipo.RECLUTA:
			color_borde = Color(0.40, 0.75, 1.0)
			etiqueta_tipo = "REFUERZO"
		ArticuloTienda.Tipo.RELIQUIA:
			color_borde = Color(0.78, 0.55, 1.0)
			etiqueta_tipo = "RELIQUIA"

	var holder := Control.new()
	var caja: VBoxContainer = _tarjeta(holder, Color(0.13, 0.15, 0.20).darkened(0.3) if a.vendido else Color(0.13, 0.15, 0.20), color_borde if not a.vendido else color_borde.darkened(0.6), 2)
	var panel: PanelContainer = caja.get_parent() as PanelContainer
	holder.remove_child(panel)
	holder.free()
	panel.custom_minimum_size = Vector2(ANCHO_TARJETA, 0)
	caja.add_child(_etiqueta(etiqueta_tipo, 12, color_borde))
	var l_nombre: Label = _etiqueta(a.nombre, 17)
	l_nombre.custom_minimum_size = Vector2(ANCHO_TARJETA - 24, 0)
	caja.add_child(l_nombre)
	var l_desc: Label = _etiqueta(a.descripcion, 13, Color(1, 1, 1, 0.78))
	l_desc.custom_minimum_size = Vector2(ANCHO_TARJETA - 24, 0)
	caja.add_child(l_desc)

	var precio: int = run.precio_final(a.precio)
	var txt_precio: String = "%d chatarra" % precio if precio == a.precio else "%d chatarra (antes %d)" % [precio, a.precio]
	caja.add_child(_etiqueta(txt_precio, 14, COLOR_CHATARRA))

	var texto_boton: String = "Comprar"
	var habilitado: bool = (not a.vendido) and run.chatarra >= precio
	match a.tipo:
		ArticuloTienda.Tipo.MEJORA:
			texto_boton = "Comprar para %s" % (u.nombre if u != null else "?")
			habilitado = habilitado and u != null
		ArticuloTienda.Tipo.BOTIQUIN:
			texto_boton = "Curar a %s" % (u.nombre if u != null else "?")
			habilitado = habilitado and u != null
		ArticuloTienda.Tipo.RECLUTA:
			texto_boton = "Reclutar"
	if a.vendido:
		texto_boton = "VENDIDO"
	var tip: String = "" if habilitado or a.vendido else "No tienes suficiente chatarra."
	caja.add_child(_boton(texto_boton, func() -> void:
		mensaje = ""
		var r: Dictionary = run.comprar(indice, unidad_sel_id)
		if not bool(r["ok"]):
			mensaje = String(r["motivo"])
			_redibujar()
	, habilitado, tip))
	return panel

# ------------------------------------------------------------------------------ vista: fin

func _on_run_terminada(victoria: bool, etapa: int) -> void:
	resultado_final = { "victoria": victoria, "etapa": etapa }
	_redibujar()

func _dibujar_fin() -> void:
	var victoria: bool = bool(resultado_final["victoria"])
	_caja_principal.add_child(_etiqueta("¡CAMPAÑA COMPLETADA!" if victoria else "ESCUADRÓN ELIMINADO", 30, Color(0.55, 0.95, 0.55) if victoria else Color(1.0, 0.45, 0.40)))
	var caja: VBoxContainer = _tarjeta(_caja_principal, Color(0.13, 0.15, 0.20), Color(0.35, 0.40, 0.50), 1)
	caja.add_child(_etiqueta("Etapa alcanzada: %d de %d" % [int(resultado_final["etapa"]), Constantes.ETAPAS_CAMPANA], 17))
	caja.add_child(_etiqueta("Combates ganados: %d" % run.combates_ganados, 17))
	caja.add_child(_etiqueta("Soldados caídos: %d" % run.bajas, 17))
	caja.add_child(_etiqueta("Chatarra ganada en total: %d" % run.chatarra_total_ganada, 17))
	caja.add_child(_etiqueta("Reliquias reunidas: %d" % run.reliquias.size(), 17))
	caja.add_child(_etiqueta("Semilla: %d (repite la misma campaña)" % run.semilla_maestra, 13, Color(1, 1, 1, 0.55)))
	_caja_principal.add_child(_boton("Nueva campaña", func() -> void:
		resultado_final = {}
		mensaje = ""
		unidad_sel_id = -1
		run.iniciar_nueva_run(randi())
	))

# ------------------------------------------------------------------------------ combate

func _iniciar_combate_tactico(ctrl_tactico: ControladorTactico, nodo: NodoRuta) -> void:
	visible = false
	batalla_activa = escena_batalla_packed.instantiate() as Node2D
	# Debe fijarse ANTES de add_child: si no, _ready() genera un mapa libre aleatorio y deja
	# visible el botón "Nuevo mapa", que dejaría la campaña colgada.
	batalla_activa.set("iniciar_libre", false)
	batalla_activa.set("contexto", "Etapa %d/%d · %s" % [run.etapa_actual, Constantes.ETAPAS_CAMPANA, nodo.nombre_tipo()])
	get_tree().root.add_child(batalla_activa)
	batalla_activa.cargar_desde_run(ctrl_tactico)
	ctrl_tactico.partida_terminada.connect(_on_combate_finalizado, CONNECT_ONE_SHOT)

func _on_combate_finalizado(ganador: int) -> void:
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(batalla_activa):
		batalla_activa.queue_free()
	visible = true
	run.procesar_fin_combate(ganador)
