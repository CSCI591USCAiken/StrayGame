extends Node2D # Attached to the root node of your main scene

# --- Set the X and Y coordinates where your quadrants divide ---
@export var split_x: float = 1152.0
@export var split_y: float = 648.0

# 1. QUADRANT CHARACTER ARRAYS (Real World)
const QUAD_TOP_LEFT: Array[PackedScene] = [
	preload("res://11-5-frog.tscn"),
	preload("res://11_5_o.tscn"),
	preload("res://11_5_q.tscn")
]

const QUAD_TOP_RIGHT: Array[PackedScene] = [
	preload("res://11_5_f.tscn"),
	preload("res://11_5_steg.tscn"),
	preload("res://11_5_c.tscn")
]

const QUAD_BOTTOM_LEFT: Array[PackedScene] = [
	preload("res://11_5_f.tscn"),
	preload("res://11_5_tri.tscn"),
	preload("res://11_5_c.tscn")
]

const QUAD_BOTTOM_RIGHT: Array[PackedScene] = [
	preload("res://11-5-frog.tscn"),
	preload("res://11_5_o.tscn"),
	preload("res://11_5_q.tscn")
]

# 2. SINGLE CHARACTER FOR WARPED WORLD
const WARPED_CHARACTER: PackedScene = preload("res://11_5_h.tscn")
const WARPED_POOL: Array[PackedScene] = [WARPED_CHARACTER]

# Drag your Marker2D nodes here in the Inspector
@export var spawn_point: Marker2D 
@export var center_top_left: Marker2D
@export var center_top_right: Marker2D
@export var center_bottom_left: Marker2D
@export var center_bottom_right: Marker2D

@onready var world_container: Node2D = $WorldContainer
@onready var real_world: Node2D = $WorldContainer/realWorld
@onready var warped_world: Node2D = $WorldContainer/warpedWorld
@onready var camera: Camera2D = $Camera2D
@onready var end_screen: CanvasLayer = $EndScreen
@onready var stray_button: Control = $uiLayer/Stray

var current_player: CharacterBody2D = null
var current_quadrant: String = ""
var camera_tween: Tween
var is_warped: bool = false
var last_toggle_time: int = 0

func _ready() -> void:
	# 1. Start in realWorld and hide warpedWorld
	_update_world_visibility()
	
	# 2. Spawn character and set camera
	var start_pos := spawn_point.global_position if spawn_point else Vector2.ZERO
	current_quadrant = _get_quadrant_at(start_pos)
	_apply_quadrant_instant(current_quadrant, start_pos)
	end_screen.hide()

	# 3. Connect Stray button directly so both touch and emulated mouse clicks work on web
	if is_instance_valid(stray_button):
		stray_button.mouse_filter = Control.MOUSE_FILTER_STOP
		if not stray_button.gui_input.is_connected(_on_stray_gui_input):
			stray_button.gui_input.connect(_on_stray_gui_input)

func _on_stray_gui_input(event: InputEvent) -> void:
	var is_tap: bool = (event is InputEventScreenTouch and event.pressed)
	var is_click: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	
	if is_tap or is_click:
		toggle_reality()
		stray_button.accept_event()

func _input(event: InputEvent) -> void:
	# Laptop keyboard shortcut
	if event.is_action_pressed("warp_reality"):
		toggle_reality()
		get_viewport().set_input_as_handled()

func toggle_reality() -> void:
	# Prevent double-firing when a single tap sends both Touch + Emulated Mouse Click
	var now := Time.get_ticks_msec()
	if now - last_toggle_time < 250:
		return
	last_toggle_time = now

	is_warped = !is_warped
	_update_world_visibility()
	print("WARPED STATE: ", is_warped)
	
	# Swap character immediately when toggling reality
	if is_instance_valid(current_player):
		var saved_pos := current_player.global_position
		var saved_vel := current_player.velocity
		
		if is_warped:
			spawn_character_from_pool(WARPED_POOL, saved_pos, saved_vel, false)
		else:
			spawn_character_from_pool(_get_pool_for_quadrant(current_quadrant), saved_pos, saved_vel, false)

func _update_world_visibility() -> void:
	real_world.visible = !is_warped
	warped_world.visible = is_warped
	
	real_world.process_mode = Node.PROCESS_MODE_DISABLED if is_warped else Node.PROCESS_MODE_INHERIT
	warped_world.process_mode = Node.PROCESS_MODE_INHERIT if is_warped else Node.PROCESS_MODE_DISABLED

func _on_end_trigger_body_entered(body: Node2D) -> void:
	if body == current_player:
		end_screen.show()

func _process(_delta: float) -> void:
	if not is_instance_valid(current_player):
		return
		
	var detected_quadrant := _get_quadrant_at(current_player.global_position)
	
	if detected_quadrant != current_quadrant:
		print("Crossed border at ", current_player.global_position, " -> Switching from ", current_quadrant, " to ", detected_quadrant)
		_switch_to_quadrant(detected_quadrant)

# Determines which quadrant any given coordinate belongs to
func _get_quadrant_at(pos: Vector2) -> String:
	var is_right := pos.x >= split_x
	var is_bottom := pos.y >= split_y
	
	if not is_right and not is_bottom:
		return "top_left"
	elif is_right and not is_bottom:
		return "top_right"
	elif not is_right and is_bottom:
		return "bottom_left"
	else:
		return "bottom_right"

func _get_pool_for_quadrant(quad_name: String) -> Array[PackedScene]:
	match quad_name:
		"top_left": return QUAD_TOP_LEFT
		"top_right": return QUAD_TOP_RIGHT
		"bottom_left": return QUAD_BOTTOM_LEFT
		"bottom_right": return QUAD_BOTTOM_RIGHT
	return QUAD_TOP_LEFT

# Used at startup so the camera snaps immediately without sliding
func _apply_quadrant_instant(quad_name: String, start_pos: Vector2) -> void:
	var view_size := get_viewport_rect().size
	spawn_character_from_pool(_get_pool_for_quadrant(quad_name), start_pos, Vector2.ZERO, true)
	
	match quad_name:
		"top_left":
			camera.global_position = center_top_left.global_position if center_top_left else Vector2(split_x - view_size.x * 0.5, split_y - view_size.y * 0.5)
		"top_right":
			camera.global_position = center_top_right.global_position if center_top_right else Vector2(split_x + view_size.x * 0.5, split_y - view_size.y * 0.5)
		"bottom_left":
			camera.global_position = center_bottom_left.global_position if center_bottom_left else Vector2(split_x - view_size.x * 0.5, split_y + view_size.y * 0.5)
		"bottom_right":
			camera.global_position = center_bottom_right.global_position if center_bottom_right else Vector2(split_x + view_size.x * 0.5, split_y + view_size.y * 0.5)

# Used during gameplay when crossing off-screen into another quadrant
func _switch_to_quadrant(quad_name: String) -> void:
	current_quadrant = quad_name
	var saved_pos := current_player.global_position
	var saved_vel := current_player.velocity
	
	var pool_to_use: Array[PackedScene] = WARPED_POOL if is_warped else _get_pool_for_quadrant(quad_name)
	spawn_character_from_pool(pool_to_use, saved_pos, saved_vel, false)
	
	var view_size := get_viewport_rect().size
	var target_cam_pos := camera.global_position
	
	match quad_name:
		"top_left":
			target_cam_pos = center_top_left.global_position if center_top_left else Vector2(split_x - view_size.x * 0.5, split_y - view_size.y * 0.5)
		"top_right":
			target_cam_pos = center_top_right.global_position if center_top_right else Vector2(split_x + view_size.x * 0.5, split_y - view_size.y * 0.5)
		"bottom_left":
			target_cam_pos = center_bottom_left.global_position if center_bottom_left else Vector2(split_x - view_size.x * 0.5, split_y + view_size.y * 0.5)
		"bottom_right":
			target_cam_pos = center_bottom_right.global_position if center_bottom_right else Vector2(split_x + view_size.x * 0.5, split_y + view_size.y * 0.5)
			
	print("Sliding camera to: ", target_cam_pos)
	slide_camera_to(target_cam_pos)

func spawn_character_from_pool(pool: Array[PackedScene], target_pos: Vector2, keep_velocity: Vector2, is_initial_spawn: bool = false) -> void:
	if pool.is_empty():
		return
		
	var chosen_scene: PackedScene = pool.pick_random()
	var new_player := chosen_scene.instantiate() as CharacterBody2D
	
	# Set position BEFORE adding to tree so _process never sees (0, 0)
	new_player.position = target_pos
	new_player.velocity = keep_velocity
	
	if is_initial_spawn:
		add_child(new_player)
	else:
		add_child.call_deferred(new_player)
	
	if current_player:
		current_player.queue_free()
		
	current_player = new_player

func slide_camera_to(target_pos: Vector2) -> void:
	if camera_tween and camera_tween.is_valid():
		camera_tween.kill()
		
	camera_tween = create_tween()
	camera_tween.tween_property(camera, "global_position", target_pos, 0.45)\
		.set_trans(Tween.TRANS_CUBIC)\
		.set_ease(Tween.EASE_OUT)

func _on_stray_pressed() -> void:
	pass
