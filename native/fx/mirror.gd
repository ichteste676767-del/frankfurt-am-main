extends Node
## A second camera reflected at the measured water plane. It is rendered only
## on approaches to the Main, or reused for wet streets inland. No surface
## samples its own viewport. A single reflected view has a single owner.
# Sub-centimetre profiles disappear in the filtered 512 px street image.
# Keep the shells, balconies, windows, signs and moving silhouettes.
const FINE_DETAIL := 1<<16
var view: SubViewport
var camera: Camera3D
var river
var world_env: Environment
var host: Camera3D
var _source: Environment
var _last := Vector3.ZERO
var _dir := Vector3.ZERO
var _age := 10.
var _active := false
var _quality := 0
var _street: Node3D
var _ground:=false
enum Surface { NONE, STREET, MAIN }
var _wanted:=Surface.NONE
var _opacity:=.0
var _projection:=Projection()
const FADE_SECONDS:=.18

func setup(primary: Camera3D,water,env: Environment,quality: int,ground: Node3D=null) -> void:
    _street = ground
    host = primary
    _source = env
    river = water
    _quality = quality
    if not water:
        return
    view = SubViewport.new()
    view.name = "Mainspiegelung"
    view.world_3d = primary.get_world_3d()
    view.size = Vector2i(640,400)
    view.render_target_update_mode = SubViewport.UPDATE_DISABLED
    view.use_taa = false
    view.use_occlusion_culling = true
    view.positional_shadow_atlas_size = 0
    view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
    add_child(view)
    camera = Camera3D.new()
    view.add_child(camera)
    camera.current = true
    camera.cull_mask = host.cull_mask & ~((1 << 19) | (1 << 17))
    camera.far = 1280.
    world_env = env.duplicate()
    world_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    world_env.adjustment_enabled = false
    world_env.ssr_enabled = false
    world_env.ssao_enabled = false
    world_env.ssil_enabled = false
    world_env.glow_enabled = false
    world_env.volumetric_fog_enabled = false
    world_env.tonemap_exposure = 1.
    camera.environment = world_env

func set_quality(q: int) -> void:
    _quality = q
    _age = 10.

func _disable() -> void:
    if _active:
        if _ground:
            _street.set_reflection(null,Projection(),.0)
        else:
            river.set_reflection(null,Projection(),.0)
        _active=false
    _opacity=.0

func _publish() -> void:
    if _ground:
        _street.set_reflection(view.get_texture(),_projection,.94*_opacity)
    else:
        river.set_reflection(view.get_texture(),_projection,.89*_opacity)

func _over_water(p: Vector3,facing: Vector3,wet_street: bool) -> bool:
    if p.z <= -350. or p.z >= 960. or p.y <= -3.935:
        return false
    if river.water_at(p):
        return true
    var cap := 55. if _quality == 2 else 95.
    var edges:=0
    for offset in [0.,-.59,.59]:
        var d := facing.rotated(Vector3.UP,offset)
        var close: bool=river.water_at(p+d*4.) or river.water_at(p+d*14.)
        if not (close or river.water_at(p+d*cap)):
            continue
        # A sliver of river in a distant corner shouldn't take the mirror
        # away from the whole street. Keep it a little longer on the quay.
        if not wet_street or offset==.0 or (close and _active and not _ground):
            return true
        edges+=1
    return edges==2

func update(dt: float,forced := false) -> void:
    if not view:
        return
    var p := host.global_position
    var facing := -host.global_basis.z
    _age += dt
    if _quality<2 or p.y>33. or p.y<=-3.935:
        _disable()
        return
    var near_river:=p.z > -350. and p.z < 960. and p.y > -3.935
    var inland:=_active and _ground
    var wet_street: bool = _street!=null and p.y>.32 and p.y<(6.65 if inland else 6.2) and facing.y<(.39 if inland else .34) and _street.reflection_needed()
    var goal := .030 if _quality>=3 else .047
    if _ground and wet_street:
        goal=.045 if _quality>=3 else .086
    var moved:=p.distance_squared_to(_last)
    var alignment:=_dir.dot(facing)
    var snap:=forced or moved>64. or (inland and p.y<.2)
    var hold:=_active and not snap and (
        (_age<goal and moved<(1.44 if _ground else .21) and alignment>.994)
        or (_age<.119 and moved<.001 and alignment>.99996))
    if not hold:
        _wanted=Surface.STREET if wet_street else Surface.NONE
        if near_river and _over_water(p,facing,wet_street):
            _wanted=Surface.MAIN

    # One physical target for both planes. Fade to the normal environment
    # first, then change projection and recipient at zero contribution.
    # Advance every physics tick, including ticks without a new capture.
    var previous:=_opacity
    var handoff:=false
    var current:=Surface.STREET if _ground else Surface.MAIN
    if _active and _wanted!=current:
        _opacity=.0 if snap else move_toward(_opacity,.0,dt/FADE_SECONDS)
        if _opacity<=.0:
            _disable()
            handoff=true
    if not _active:
        if _wanted==Surface.NONE:
            return
        _ground=_wanted==Surface.STREET
        _active=true
        hold=false
    if not handoff or snap:
        if _wanted==(Surface.STREET if _ground else Surface.MAIN):
            _opacity=1. if snap else move_toward(_opacity,1.,dt/FADE_SECONDS)
    if hold:
        if previous!=_opacity:
            _publish()
        return
    var distance:=p.y if _ground else p.y+4.
    camera.cull_mask=(host.cull_mask|(1<<10)|(1<<11)) & ~((1<<19)|(1<<17)|(1<<18))
    if _ground and _quality==2:
        camera.cull_mask &= ~FINE_DETAIL
    camera.far=(126. if _quality==3 else 78.) if _ground else 1280.
    _age = 0.
    _dir = facing
    _last = p
    var size := host.get_viewport().get_visible_rect().size
    var width := mini(roundi(size.x*.69),1088) if _quality >= 3 else mini(roundi(size.x*.51),744)
    if _ground:
        width=mini(width,728 if _quality>=3 else 512)
    width = maxi(width,272)
    var target := Vector2i(width,maxi(158,roundi(size.y*width/maxf(size.x,1.))))
    if view.size != target:
        view.size = target
    # Reflect both forward and up axes; the projected sample uses this exact
    # camera matrix, so a change of heading does not slide the reflected city.
    var mirror := Vector3(1.,-1.,1.)
    var eye := p - Vector3.UP*2.*distance
    camera.fov = minf(119.,host.fov+11.5)
    camera.near = maxf(.055,distance-.12)
    camera.look_at_from_position(eye,eye+facing*mirror,host.global_basis.y*mirror)
    world_env.fog_light_color = _source.fog_light_color
    world_env.fog_light_energy = _source.fog_light_energy
    world_env.fog_density = _source.fog_density
    world_env.ambient_light_color = _source.ambient_light_color
    world_env.ambient_light_energy = _source.ambient_light_energy
    view.render_target_update_mode = SubViewport.UPDATE_ONCE
    _projection = camera.get_camera_projection()*Projection(camera.global_transform.affine_inverse())
    _publish()

func _exit_tree() -> void:
    if is_instance_valid(_street) and is_instance_valid(river):
        _disable()
