class_name ItemIcons
extends Node
## Takes a small picture of every item model once, for the hotbar and the inventory.

signal ready_now

var icons: Dictionary = {}         # item -> Texture2D


func make(items: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var views: Dictionary = {}
	for item: String in items:
		var view: SubViewport = SubViewport.new()
		view.size = Vector2i(128, 128)
		view.transparent_bg = true
		view.own_world_3d = true
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(view)
		var model: Node3D = ItemModels.held(item, Color(str(items[item].color)))
		var holder: Node3D = Node3D.new()
		holder.add_child(model)
		view.add_child(holder)
		var box: AABB = _bounds(model)
		model.position = -box.get_center()
		var long: bool = box.size.y > 0.5
		holder.rotation = Vector3(0.3, -0.7, 0) if not long else Vector3(0, 0.9, -0.75)
		var camera: Camera3D = Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = maxf(box.size.length() * (0.8 if long else 0.95), 0.1)
		camera.position = Vector3(0, 0, 4)
		view.add_child(camera)
		var light: DirectionalLight3D = DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-40, 35, 0)
		light.light_energy = 1.5
		view.add_child(light)
		var env: WorldEnvironment = WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
		env.environment.ambient_light_energy = 0.7
		view.add_child(env)
		views[item] = view
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for item: String in views:
		icons[item] = ImageTexture.create_from_image(views[item].get_texture().get_image())
		views[item].queue_free()
	ready_now.emit()


func _bounds(model: Node3D) -> AABB:
	var all: AABB = AABB()
	for m: Node in model.get_children():
		var part: MeshInstance3D = m
		var box: AABB = part.transform * part.mesh.get_aabb()
		all = box if all.size == Vector3.ZERO else all.merge(box)
	return all
