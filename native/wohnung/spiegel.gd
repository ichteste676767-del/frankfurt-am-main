extends Node3D
## Draw just the existing player's animated layers into the nearest mirror.
## Static reflections are supplied by the apartment's parallax probes.
## The frustum is the physical mirror frame viewed from the reflected eye.
const GLASS:=[
    [Vector3(-4.35,1.752,3.081),.0,Vector2(1.055,1.055),true],
    [Vector3(-4.134,2.039,.681),-PI*.5,Vector2(1.549,1.549),true],
    [Vector3(-9.081,1.569,-1.091),-PI*.5,Vector2(.463,2.918),false]
]
var _live:=-1
var _screen:SubViewport
var _camera:Camera3D
var _front:MeshInstance3D
var _film:ShaderMaterial
var _height:=352

func _create(host:Camera3D,quality:int) -> void:
    _height=[208,284,372,448][clampi(quality,0,3)]
    _screen=SubViewport.new()
    _screen.name="Person"
    _screen.world_3d=host.get_world_3d()
    _screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
    _screen.use_taa=false
    _screen.positional_shadow_atlas_size=0
    add_child(_screen)
    _camera=Camera3D.new()
    _camera.cull_mask=(1<<10)|(1<<11)
    _screen.add_child(_camera)
    _camera.current=true
    var ambient:=Environment.new()
    ambient.background_mode=Environment.BG_COLOR
    ambient.background_color=Color(0,1,0)
    ambient.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    ambient.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
    _camera.environment=ambient
    _film=ShaderMaterial.new()
    _film.shader=preload("res://wohnung/person.gdshader")
    _film.set_shader_parameter("portrait",_screen.get_texture())
    _front=MeshInstance3D.new()
    _front.name="Spiegelfläche"
    _front.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _front.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    _front.mesh=QuadMesh.new()
    _front.material_override=_film
    add_child(_front)

func stop() -> void:
    if _live>=0:
        _screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
        _front.hide()
        _live=-1

func reflect_player(host:Camera3D,person:Vector3,quality:int) -> void:
    var local:=get_parent_node_3d().to_local(person)
    var metric:=3.73*3.73
    var index:=-1
    var origin:=Vector3.ZERO
    var eye:=Vector3.ZERO
    var parent_frame:=get_parent_node_3d().global_transform
    for i in GLASS.size():
        var m:Array=GLASS[i]
        var centre:Vector3=m[0]
        if local.distance_squared_to(centre)>metric:
            continue
        # The wall separates the wardrobe and the vanity. A head cannot
        # appear on the wrong side of the partition, even in chase view.
        if (i==0 and local.z<2.61) or (i==1 and (local.z>2.54 or local.x< -8.57)):
            continue
        var basis_:=Basis(Vector3.UP,m[1])
        var frame_:=parent_frame*Transform3D(basis_,centre)
        if host.global_basis.z.dot(frame_.basis.z)<.06:
            continue
        var viewer:=frame_.affine_inverse()*host.global_position
        var head:=basis_.transposed()*(local-centre)
        if viewer.z<.11 or head.z<.06 or viewer.z>6.1:
            continue
        var cross_at:=lerpf(viewer.x,head.x,viewer.z/(viewer.z+head.z))
        if absf(cross_at)>.5*m[2].x+.29:
            continue
        index=i
        origin=centre
        eye=viewer
        metric=local.distance_squared_to(centre)
    if index<0:
        stop()
        return
    if not _screen:
        _create(host,quality)
    var size:Vector2=GLASS[index][2]
    if _live!=index:
        _live=index
        transform=Transform3D(Basis(Vector3.UP,GLASS[index][1]),origin)
        _screen.size=Vector2i(maxi(64,roundi(_height*size.x/size.y)),_height)
        (_front.mesh as QuadMesh).size=size
        _film.set_shader_parameter("circle",bool(GLASS[index][3]))
        _front.show()
    var env:=host.get_world_3d().environment
    if env:
        _camera.environment.ambient_light_color=env.ambient_light_color
        _camera.environment.ambient_light_energy=env.ambient_light_energy
    _camera.transform=global_transform*Transform3D(Basis(Vector3.UP,PI),Vector3(eye.x,eye.y,-eye.z))
    _camera.set_frustum(size.y,Vector2(eye.x,-eye.y),eye.z,eye.z+4.38)
    _screen.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE

func _exit_tree() -> void:
    if is_instance_valid(_screen):
        _screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
    if _film:
        _film.set_shader_parameter("portrait",null)
