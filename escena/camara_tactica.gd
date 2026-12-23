extends Camera2D

# El arte es pixel art de 32x16 px por tile: se juega ampliado (zoom por defecto = 2 en la escena).
@export var velocidad: float = 300.0
@export var zoom_min: float = 1.0
@export var zoom_max: float = 5.0
@export var paso_zoom: float = 0.25

var arrastrando: bool = false
var ultimo_mouse: Vector2 = Vector2.ZERO

func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
		
	if dir != Vector2.ZERO:
		position += dir.normalized() * (velocidad / zoom.x) * delta

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			arrastrando = mb.pressed
			ultimo_mouse = mb.position
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			acercar()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			alejar()
	elif event is InputEventMouseMotion and arrastrando:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var delta_mouse: Vector2 = mm.position - ultimo_mouse
		ultimo_mouse = mm.position
		position -= delta_mouse / zoom.x

func acercar() -> void:
	var z: float = clampf(zoom.x + paso_zoom, zoom_min, zoom_max)
	zoom = Vector2(z, z)

func alejar() -> void:
	var z: float = clampf(zoom.x - paso_zoom, zoom_min, zoom_max)
	zoom = Vector2(z, z)
