extends MeshInstance3D
## Click on the shield: this script finds where the mouse's ray meets the sphere, and tells shield.gdshader
## where (hit_dir) and how long ago (hit_age). Put it on the MeshInstance3D with the SphereMesh and the
## ShaderMaterial using shield.gdshader. radius must match the SphereMesh's radius (scale is taken into account).

@export var radius := 1.6
var age := 100.0

func _process(delta: float) -> void:
	age += delta
	(get_active_material(0) as ShaderMaterial).set_shader_parameter("hit_age", age)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cam := get_viewport().get_camera_3d()
		var o := cam.project_ray_origin(event.position)
		var d := cam.project_ray_normal(event.position)
		# Ray and sphere, as in chapter 18: |o + t d - c| = R, a quadratic in t.
		var c := global_position
		var r := radius * global_transform.basis.get_scale().x
		var b := (o - c).dot(d)
		var h := b * b - (o - c).length_squared() + r * r
		if h < 0.0:
			return
		var p := o + (-b - sqrt(h)) * d
		var local := to_local(p)
		(get_active_material(0) as ShaderMaterial).set_shader_parameter("hit_dir", local.normalized())
		age = 0.0
