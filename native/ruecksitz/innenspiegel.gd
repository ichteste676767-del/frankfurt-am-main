extends Node3D
## Replaces the small, solid mirror in the fleet mesh.
## +Z points out of the silvered face towards the occupants.
const Human=preload("res://humans/swimmer.gd")
const HERE:=Vector3(.0,1.352,.374)
const BENCH:=Vector3(-.032,1.194,-.557)
const DRIVER:=Vector3(.382,1.223,.148)
const SIZE:=Vector2(.257,.090)
const RESOLUTION:=Vector2i(320,128)
const FIELDS:=[&"expression",&"mimic",&"vergence",&"head_frame",&"accent"]
var _glass:=ShaderMaterial.new()
var _window:=ShaderMaterial.new()
var _image: SubViewport
var _stage: Node3D
var _eye: Camera3D
var _key: DirectionalLight3D
var _sun: DirectionalLight3D
var _face: MeshInstance3D
var _scalp: MeshInstance3D
var _actor: Human
var reflecting:=false

static func plane() -> Transform3D:
    # Fixed setting. The reflected face leaves the glass as the viewer
    # actually leans to the window. A pan from one spot cannot move it.
    var normal:=(HERE.direction_to(BENCH)+HERE.direction_to(DRIVER)).normalized()
    return Transform3D(Basis.looking_at(-normal,Vector3.UP),HERE)

static func reflected(point: Vector3) -> Vector3:
    var n:=plane().basis.z
    return point-2.*n.dot(point-HERE)*n

func build(pilot: Human) -> void:
    name="Innenspiegel"
    transform=plane()
    _actor=pilot
    _glass.shader=preload("res://ruecksitz/innenspiegel.gdshader")
    _glass.set_shader_parameter("pane",SIZE)
    var panel:=QuadMesh.new()
    panel.size=SIZE
    panel.material=_glass
    _part(panel)
    _housing()

func _part(mesh: Mesh) -> void:
    var model:=MeshInstance3D.new()
    model.mesh=mesh
    model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(model)

func _housing() -> void:
    # A thin raised lip, machined reveal, soft black shell tapering back
    # to the mount. Radii are in metres, independent of the window size.
    var strip:=SurfaceTool.new()
    strip.begin(Mesh.PRIMITIVE_TRIANGLES)
    var corners:=[Vector2(1.,1.),Vector2(-1.,1.),Vector2(-1.,-1.),Vector2(1.,-1.)]
    const STEPS:=7
    const COUNT:=4*STEPS
    var ring:=0
    var previous:=[]
    for profile: Vector3 in [Vector3(-.007,-.002,.013),Vector3(-.005,.002,.014),
            Vector3(-.003,.003,.015),Vector3(-.001,.002,.016),Vector3(.0,-.002,.017),
            Vector3(-.001,-.017,.017),Vector3(-.006,-.028,.018),Vector3(-.016,-.035,.019),
            Vector3(-.022,-.036,.018)]:
        var w:=SIZE*.5+Vector2.ONE*(profile.x-profile.z)
        var outline:=[]
        for c in 4:
            for j in STEPS:
                var a:=(c+float(j)/(STEPS-1))*PI*.5
                var p: Vector2=w*corners[c]+Vector2(cos(a),sin(a))*profile.z
                outline.append(Vector3(p.x,p.y,profile.y))
        var tint:=Color("232329") if ring!=2 else Color("78756d")
        if ring!=0:
            for i in COUNT:
                var k: int=(i+1)%COUNT
                for v: Vector3 in [previous[i],previous[k],outline[i],outline[i],previous[k],outline[k]]:
                    strip.set_color(tint)
                    strip.add_vertex(v)
        previous=outline
        ring+=1
    for i in COUNT:
        for v: Vector3 in [Vector3(.0,.0,-.036),previous[i],previous[(i+1)%COUNT]]:
            strip.set_color(Color("202127"))
            strip.add_vertex(v)
    strip.generate_normals()
    var trim:=StandardMaterial3D.new()
    trim.vertex_color_use_as_albedo=true
    trim.vertex_color_is_srgb=true
    trim.cull_mode=BaseMaterial3D.CULL_DISABLED
    trim.roughness=.38
    strip.set_material(trim)
    _part(strip.commit())

# The private scenario contains only the head and a defocused side window.
# Both instances read the same live skeleton and original mesh resources.
func _copy_surface(original: MeshInstance3D) -> MeshInstance3D:
    var copy:=MeshInstance3D.new()
    copy.mesh=original.mesh
    copy.skeleton=NodePath()
    copy.custom_aabb=original.custom_aabb
    copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _stage.add_child(copy)
    RenderingServer.instance_attach_skeleton(copy.get_instance(),_actor.skeleton)
    return copy

func _create_image() -> void:
    _image=SubViewport.new()
    _image.name="Nuri"
    _image.size=RESOLUTION
    _image.own_world_3d=true
    _image.gui_disable_input=true
    _image.positional_shadow_atlas_size=0
    _image.render_target_update_mode=SubViewport.UPDATE_DISABLED
    add_child(_image)
    _stage=Node3D.new()
    _image.add_child(_stage)
    var light:=Environment.new()
    light.background_mode=Environment.BG_COLOR
    light.background_color=Color.BLACK
    light.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    light.ambient_light_color=Color("c5dcff")
    light.ambient_light_energy=.23
    light.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
    _eye=Camera3D.new()
    _eye.environment=light
    _stage.add_child(_eye)
    _sun=DirectionalLight3D.new()
    _image.add_child(_sun)
    _key=DirectionalLight3D.new()
    _key.light_color=Color("ffcd9d")
    _key.basis=Basis.looking_at(Vector3(.58,-.38,-1.),Vector3.UP)
    _stage.add_child(_key)
    _face=_copy_surface(_actor.parts.face)
    _face.set_instance_shader_parameter("character",_actor.parts.face.get_instance_shader_parameter("character"))
    # The scan contains ears, temples, neck and the baked silver hair.
    # Use its last mesh LOD behind the detailed eyes instead of drawing
    # another 42k triangles of individual hair strands in this tiny view.
    _scalp=_copy_surface(_actor.parts.body)
    _scalp.set_instance_shader_parameter("top_tint",_actor.parts.body.get_instance_shader_parameter("top_tint"))
    _scalp.custom_aabb=AABB(Vector3(-.25,.78,-.34),Vector3(.5,.71,.64))
    _scalp.lod_bias=.001
    _image.mesh_lod_threshold=64.
    _window.shader=preload("res://ruecksitz/gegenlicht.gdshader")
    var window:=QuadMesh.new()
    window.size=Vector2(2.6,.94)
    window.material=_window
    var plane_mesh:=MeshInstance3D.new()
    plane_mesh.mesh=window
    plane_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _stage.add_child(plane_mesh)
    plane_mesh.transform=Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(.748,1.14,.0))
    _glass.set_shader_parameter("portrait",_image.get_texture())

func _exit_tree() -> void:
    for part in [_face,_scalp]:
        if is_instance_valid(part):
            RenderingServer.instance_attach_skeleton(part.get_instance(),RID())

func sleep() -> void:
    if reflecting:
        _image.render_target_update_mode=SubViewport.UPDATE_DISABLED
        _glass.set_shader_parameter("on",false)
        reflecting=false

func sync(lens) -> void:
    if not lens.inside():
        sleep()
        return
    var cam: Camera3D=lens.cam
    var pos:=cam.to_local(global_position)
    var height:=-pos.z*tan(deg_to_rad(cam.fov*.5))
    var size:=cam.get_viewport().get_visible_rect().size
    if pos.z>=.0 or absf(pos.x)>height*size.aspect()+.21 or absf(pos.y)>height+.12:
        sleep()
        return
    if not _image: _create_image()
    if not reflecting:
        reflecting=true
        _image.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
        _glass.set_shader_parameter("on",true)
    # Aim a symmetric camera through the middle of the pane, then
    # reproject each glass fragment into it. No face tracking or UV pan.
    var origin:=to_local(cam.global_position)
    origin.z*=-1.
    var virtual_eye:=Transform3D(Basis.looking_at(-origin,Vector3.UP),origin)
    var half_height:=.071/origin.length()
    _stage.transform=get_parent().global_transform
    _eye.transform=transform*virtual_eye
    _eye.set_perspective(rad_to_deg(2.*atan(half_height)),.42,3.)
    _glass.set_shader_parameter("to_eye",virtual_eye.affine_inverse())
    _glass.set_shader_parameter("focal",Vector2(.5/Vector2(RESOLUTION).aspect(),-.5)/half_height)
    var weather=lens.ride.game.city.weather
    _window.set_shader_parameter("street",Vector3(lens.car.travel,weather.daylight,weather.street_lights))
    _window.set_shader_parameter("viewer",_eye.position)
    _sun.basis=weather.sun.global_basis
    _sun.light_color=weather.sun.light_color
    _sun.light_energy=weather.sun.light_energy*.36
    _key.light_energy=lerpf(.53,.37,weather.daylight)
    _face.transform=_actor.transform
    _scalp.transform=_face.transform
    var model: MeshInstance3D=_actor.parts.face
    for i in model.get_blend_shape_count():
        _face.set_blend_shape_value(i,model.get_blend_shape_value(i))
    for k: StringName in FIELDS:
        _face.set_instance_shader_parameter(k,model.get_instance_shader_parameter(k))
