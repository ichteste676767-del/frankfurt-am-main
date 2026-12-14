extends RefCounted
## One city clock, shared by the main view, mirror and sky radiance.
## Updating a global avoids marking the incremental sky dirty on every
## physics step. The ordinary sky uniforms still schedule cubemap updates.
static var _registered:=false

static func bind(sky: ShaderMaterial) -> void:
    if not _registered:
        RenderingServer.global_shader_parameter_add(&"ffm_wolken",RenderingServer.GLOBAL_VAR_TYPE_VEC4,Vector4(0.,1.,0.,0.))
        _registered=true
    # The global must exist before Godot parses the sky shader.
    sky.shader=load("res://fx/sky.gdshader")
    sky.set_shader_parameter("wind",preload("res://packed.gd").texture("res://content/wolken/wind.png"))

static func sync_sun(axis: Vector3,hours: float) -> void:
    RenderingServer.global_shader_parameter_set(&"ffm_wolken",Vector4(axis.x,axis.y,axis.z,hours/24.))
