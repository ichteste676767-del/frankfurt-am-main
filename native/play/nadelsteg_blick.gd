extends Node3D
## A shared fixture per shop. Both decks, the register stack and two sleeves
## at the front of the bin stay on the same shelves before, during and after
## an interaction. Local dimensions match tools/native/kaiser-vinyl.mjs.
const BIN:=Vector3(4.404,.86,-4.986)
const SPOT:=Vector3(4.399,.0,-4.238)
var _camera: Camera3D
var _transform: Transform3D
var _mask:=0
var _fov:=.0
var _view:=""
var _page:=0
var _carry:=.0
var _pan_start:=Transform3D.IDENTITY
var _pan_goal:=Vector3.INF
var _pan_lens:=.0
var _pan:=.0
var _turning:=false
var _side:=.0
var _intro:=.0
var _next: Texture2D
var _queued: Texture2D
var _faces: Array[StandardMaterial3D]=[]
var _rotors: Array[Node3D]=[]
var _front:=Node3D.new()
var _back:=Node3D.new()
var _print: StandardMaterial3D
var _behind: StandardMaterial3D
var _counter: StandardMaterial3D
var _lamp: MeshInstance3D
var _lift:=.0
var _flip:=.0
var _brake:=.0
var _rpm:=.0
var _elapsed:=.0
var _last_angle:=.0
var _index:=0
var slider:=.0
var stroke:=.0
var touch:=.0

func _part(parent: Node3D,mesh: Mesh,material: StandardMaterial3D,p: Vector3) -> MeshInstance3D:
    var item:=MeshInstance3D.new()
    item.mesh=mesh
    item.material_override=material
    item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    item.layers=1<<15
    item.position=p
    parent.add_child(item)
    return item

func _paint(ink: Color,strength: float) -> StandardMaterial3D:
    var ink_=StandardMaterial3D.new()
    ink_.albedo_color=ink
    ink_.emission_enabled=true
    ink_.emission=ink
    ink_.emission_energy_multiplier=strength
    return ink_

func _rim(rotor: Node3D,radius: float,ink: Color,rise: float) -> void:
    var disk:=CylinderMesh.new()
    disk.top_radius=radius
    disk.bottom_radius=radius
    disk.height=.00065
    disk.radial_segments=56
    _part(rotor,disk,_paint(ink,.55),Vector3.UP*rise)

func _face(parent: Node3D,p: Vector3,size:=.325) -> StandardMaterial3D:
    var art:=StandardMaterial3D.new()
    art.emission_enabled=true
    art.emission=Color.WHITE
    art.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
    art.emission_energy_multiplier=.3
    art.metallic_specular=.18
    art.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    art.roughness=.51
    var face:=QuadMesh.new()
    face.size=Vector2.ONE*size
    _part(parent,face,art,p)
    return art

func _jacket(node: Node3D) -> StandardMaterial3D:
    add_child(node)
    var sleeve:=BoxMesh.new()
    sleeve.size=Vector3(.326,.326,.008)
    _part(node,sleeve,_paint(Color("efe1b6"),.37),Vector3(0,0,-.0045))
    return _face(node,Vector3.ZERO)

func _deck(side: int) -> void:
    var art:=_face(self,Vector3(.739*side,1.414,-5.4855))
    _faces.append(art)
    var rotor:=Node3D.new()
    add_child(rotor)
    _rotors.append(rotor)
    rotor.position=Vector3(.474*side-.042,1.2148,-5.225)
    _rim(rotor,.0511,Color("f7dfb3"),.0)
    var stamp:=SurfaceTool.new()
    stamp.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in 64:
        for j in [Vector2.ZERO,Vector2.from_angle(i*TAU/64.),Vector2.from_angle((i+1)*TAU/64.)]:
            stamp.set_uv(Vector2(.5,.5)+j*.498)
            stamp.set_normal(Vector3.UP)
            stamp.add_vertex(Vector3(j.x*.048,.0006,j.y*.048))
    _part(rotor,stamp.commit(),art,Vector3.ZERO)
    _rim(rotor,.0108,Color("f6efdb"),.0011)
    _rim(rotor,.0061,Color("1a1918"),.0017)
    var tab:=BoxMesh.new()
    tab.size=Vector3(.0051,.00072,.0076)
    _part(rotor,tab,_paint(Color("fffbdf"),.67),Vector3(.047,.00078,.0))

func mount(location: Transform3D) -> void:
    global_transform=location
    _deck(-1)
    _deck(1)
    _print=_jacket(_front)
    _behind=_jacket(_back)
    var counter:=Node3D.new()
    add_child(counter)
    counter.position=Vector3(-5.763,1.132,-3.161)
    counter.rotation=Vector3(-PI*.5,.017,.0)
    _counter=_face(counter,Vector3.ZERO,.313)
    var light:=BoxMesh.new()
    light.size=Vector3(.011,.005,.006)
    _lamp=_part(self,light,_paint(Color("ff9f3c"),2.6),Vector3(-.011,1.182,-5.224))
    _sleeves()

func _show(art: StandardMaterial3D,image: Texture2D) -> void:
    if art.albedo_texture!=image:
        art.albedo_texture=image
        art.emission_texture=image

func stock(a: Texture2D,b: Texture2D,c: Texture2D) -> void:
    _show(_faces[0],a)
    _show(_faces[1],b)
    _show(_print,a)
    _show(_behind,b)
    _show(_counter,c)

func turn_page(image: Texture2D,direction: int) -> void:
    _page=direction
    _next=image
    if _view=="vinyl_browse" and direction!=0:
        # Keep the outgoing sleeve in the hand. The next one sits behind it
        # and emerges while the thumb rocks the top edge of the old one.
        if _flip>.16:
            _queued=image
        else:
            _show(_behind,image)
            if _flip<=.0: _flip=.001

func _take(camera: Camera3D) -> void:
    _camera=camera
    _transform=camera.global_transform
    _mask=camera.cull_mask
    _fov=camera.fov

func frame(store) -> void:
    if not _camera:
        _take(store.game.camera)
    var site: String=store.site
    var deck: bool=store.panel!=store.BROWSE or site.begins_with("vinyl_listen")
    var scene: String="deck" if deck else site
    var swap:=_view!=scene
    if swap:
        # When F or the ear test moves a settled view to another counter,
        # the camera flies over the clear aisle. During the original entry
        # the passage controller already owns the same camera movement.
        var settled:=_camera.global_position.distance_squared_to(_pan_goal)<.008
        _turning=_view!="" and (_turning or settled) and store.game.camera.mode!=2 and store.game.camera.movement_amount>.0
        if _turning:
            _pan_start=_camera.global_transform
            _pan_lens=_camera.fov
    _view=scene
    if swap:
        _intro=store.elapsed
        _elapsed=store.elapsed
        _last_angle=store.turn
    _side=-1. if store.left_deck else 1.
    _index=0 if store.left_deck else 1
    # The body mesh contains the real hands. The lens sits to the right of
    # the operator, clear of the head. No second pair of first-person arms.
    var operator:=site in ["vinyl_browse","vinyl_listen","vinyl_listen2"]
    var eye:=Vector3.ZERO
    var focus:=Vector3.ZERO
    var span:=1.
    var time: float=store.elapsed-_intro
    var motion: float=store.game.camera.movement_amount
    var float_in:=motion*(1.-smoothstep(.0,.68,time))
    var ratio:=_camera.get_viewport().get_visible_rect().size
    var aspect:=ratio.x/maxf(1.,ratio.y)
    match scene:
        "deck":
            var x:=.535*_side+.054
            focus=Vector3(x,1.328,-5.238)
            eye=focus+Vector3(-.052*_side,.485,.605)
            span=.831
        "vinyl_browse":
            focus=Vector3(4.404,1.208,-4.973)
            eye=focus+Vector3(.048,.359,.572)
            span=.706
        "vinyl_door":
            focus=Vector3(.15,1.376,-5.04)
            eye=Vector3(-.38,1.586,-.399)
            span=4.26
        _:
            focus=Vector3(-4.827,1.449,-4.253)
            eye=Vector3(-4.743,1.658,-2.496)
            span=1.583
    # Keep the print and stylus left of the ticket, preserving a full-size
    # camera even in third person. The player's steering angles never change.
    var shift:=Vector3.RIGHT*span*minf(.334,aspect*.179)
    shift.x+=span*.006*motion*sin(time*.78)
    eye+=shift+Vector3(.021*float_in,.016*float_in,.0)
    focus+=shift
    span*=1.+.118*float_in
    _camera.fov=clampf(rad_to_deg(2.*atan(span*.5/eye.distance_to(focus))),21.,84.)
    _camera.look_at_from_position(to_global(eye),to_global(focus))
    _pan_goal=_camera.global_position
    if _turning:
        if swap:
            _pan=clampf(.31+.104*_pan_start.origin.distance_to(_pan_goal),.32,1.04)
        var u:=smoothstep(.0,_pan,time)
        var pose:=_pan_start.interpolate_with(_camera.global_transform,u)
        pose.origin+=global_basis*Vector3(.0,.278,.387)*sin(PI*u)
        _camera.global_transform=pose
        _camera.fov=lerpf(_pan_lens,_camera.fov,u)
        if time>=_pan: _turning=false
    elif swap:
        _camera.reset_physics_interpolation()
    # Body and face are separate meshes. Showing just the body from this
    # angle leaves a detached ear at the edge of the frame on the short rig.
    if operator and store.hands:
        var head: Vector3=store.game.player.avatar.joint("Head")+Vector3.UP*.09
        operator=head.distance_squared_to(_camera.global_position)>.215*.215
    _camera.set_cull_mask_value(11,operator)
    _camera.set_cull_mask_value(12,operator)

func _sleeves() -> void:
    # The outgoing jacket rolls towards the reader, exposing a *second*
    # printed sleeve. Let the old one fall out of frame below the lip
    # before putting it back in the stack. No in-place cover replacement.
    var phase:=smoothstep(.0,.93,_flip)
    var s:=smoothstep(.0,1.,_lift)
    var lip:=BIN+Vector3(.0,.137,.067)*s
    var rest:=-.194-.095*s
    var rock:=sin(phase*PI)
    _front.rotation=Vector3(lerpf(rest,1.385,phase),.053*_page*rock,-.066*_page*rock)
    _front.position=lip+_front.basis.y*.163+Vector3(.007*_page*rock,-.119*phase,.027*rock)
    var rise:=smoothstep(.08,.98,_flip)
    _back.rotation=Vector3(rest-.071*rock,.0,.0)
    _back.position=lip+_back.basis.y*.163+Vector3(.0,-.041*(1.-rise)+.014*rock,-.019*(1.-rise))
    _carry=smoothstep(.04,.52,_flip)
    if _flip>=1.:
        var old:=_front
        _front=_back
        _back=old
        var print_:=_print
        _print=_behind
        _behind=print_
        _flip=.0
        _carry=.0
        if _queued:
            _show(_behind,_queued)
            _queued=null
            _flip=.001
        _sleeves()

func held() -> Transform3D:
    var pose:=_front.transform.interpolate_with(_back.transform,_carry)
    pose.origin-=SPOT
    return pose

func edge(side: int,thumb:=false) -> Vector3:
    var point:=Vector3(.139*side,.091,.009) if thumb else Vector3(.191*side,.066,-.009)
    var swap:=sin(_carry*PI)
    point+=Vector3(.018*side,.055,.008)*swap
    return held()*point

func _turn(dt: float,handle: bool) -> void:
    if _flip>.0:
        _flip=minf(1.,_flip+dt/(.212 if _queued else .419))
    _lift=move_toward(_lift,1. if handle else .0,dt*4.55)
    _sleeves()

func animate(store) -> void:
    if _view=="": return
    var dt:=clampf(store.elapsed-_elapsed,.0,.1)
    _elapsed=store.elapsed
    var reading:=_view=="vinyl_browse"
    var ready: bool=not store.hands or store.hands.weight>.57
    _turn(dt,reading and ready)
    if reading and _flip<=.0:
        _show(_print,_next)
    elif _view=="deck":
        _show(_faces[_index],_next)
        var arc:=angle_difference(_last_angle,store.turn)
        if dt>.0001: _rpm=arc/dt
        _last_angle=store.turn
        # Use the same signed slip cue as the audio. The player's fingertips
        # sweep a shorter arc than the accelerated playback beneath them.
        var old:=stroke
        stroke=move_toward(stroke,clampf(store.audio.slip()*2.2,-1.,1.),dt*11.)
        var next: float=.024*store.pitch
        slider=move_toward(slider,next,dt*.283)
        touch=move_toward(touch,1. if store.punch>.104 or absf(next-slider)>.001 else .0,dt*9.7)
        _rotors[_index].rotation.y-=arc+(stroke-old)*.615
        _lamp.position=Vector3(.011*_side,1.182,-5.224-.013*clampi(floori(store.progress()*10.),0,9))
    elif _view!="vinyl_door":
        _show(_counter,_next)

func rest(dt: float) -> void:
    if _lift>.0 or _flip>.0: _turn(dt,false)
    if _brake>.0:
        _brake=maxf(.0,_brake-dt)
        _rotors[_index].rotation.y-=_rpm*dt*smoothstep(.0,.59,_brake)
    stroke=move_toward(stroke,.0,dt*9.)
    touch=move_toward(touch,.0,dt*9.)

func release() -> void:
    _brake=.59 if _view=="deck" else .0
    _view=""
    _turning=false
    _pan_goal=Vector3.INF
    if is_instance_valid(_camera):
        _camera.global_transform=_transform
        _camera.cull_mask=_mask
        _camera.fov=_fov
        _camera.reset_physics_interpolation()
        _camera=null
