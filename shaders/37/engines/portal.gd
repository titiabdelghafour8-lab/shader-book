extends MeshInstance3D
## The portal: a SubViewport, with a Camera3D inside it, draws the other world; this script puts that camera
## where the player's camera would be after walking through, and hands its drawing to portal.gdshader.
## Scene: this node (a MeshInstance3D with a QuadMesh and a ShaderMaterial using portal.gdshader), a
## SubViewport with a Camera3D child anywhere in the scene, and a Node3D in the other world marking the exit.

@export var exit_portal: Node3D        ## where you come out, in the other world
@export var sub_viewport: SubViewport
@export var portal_camera: Camera3D    ## the Camera3D inside sub_viewport

func _ready() -> void:
	var mat := get_active_material(0) as ShaderMaterial
	mat.set_shader_parameter("view_texture", sub_viewport.get_texture())

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	sub_viewport.size = Vector2i(get_viewport().get_visible_rect().size)
	portal_camera.fov = cam.fov
	# The player's camera, described relative to this portal, then placed at the same place relative to the exit.
	portal_camera.global_transform = exit_portal.global_transform * global_transform.affine_inverse() * cam.global_transform
