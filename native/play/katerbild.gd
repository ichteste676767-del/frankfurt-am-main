extends RefCounted
## A street photographer keeps a print of the player's actual encounter.
## No screen overlay or file is created while taking the shot.
var print_in_window: MeshInstance3D
var photo: ImageTexture
var lifetime:=.0
var show_clock:=.0
var _lens: Camera3D
var _pending:=false
var _snap:=false
var _release:=.0
var _azimuth:=.0
var _pitch:=.0
var _eye:=Vector3.ZERO
var _aim:=Vector3.ZERO
var _body:=Vector3.ZERO
var _over:=false
var _quality:=0.
var _swing:=.0
var _held:=.0
var _ray:=PhysicsRayQueryParameters3D.new()

func setup(shop: Node3D) -> void:
    _ray.collision_mask=1
    print_in_window=MeshInstance3D.new()
    var paper:=QuadMesh.new()
    paper.size=Vector2(.368,.254)
    print_in_window.mesh=paper
    print_in_window.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    print_in_window.visible=false
    print_in_window.visibility_range_end=17.
    shop.add_child(print_in_window)
    # Match the middle print, including the small rotation on the string.
    # Keep the new emulsion behind the glass and the clothes peg.
    var window:=Transform3D(Basis(Vector3.UP,PI-.0822),Vector3(28.856,0.,16.529))
    var card:=Transform3D(Basis(Vector3.UP,.154*cos(5.71)),Vector3(20.828,1.771,.267))
    print_in_window.transform=window*card*Transform3D(Basis.IDENTITY,Vector3(0.,-.154,.019))

func begin(game,yaw: float) -> void:
    _lens=game.camera
    _azimuth=game.camera.yaw
    _pitch=game.camera.pitch
    var stance:=Basis(Vector3.UP,yaw)
    _body=game.player.global_position
    _aim=_body+stance*Vector3(-.14,.58,.29)
    _over=false
    _snap=false
    _release=1.
    _quality=game.camera.movement_amount
    if game.camera.mode==2 or _quality<.05:
        _release=.0
        return
    var state:=_lens.get_world_3d().direct_space_state
    _ray.from=_aim
    var best:=-INF
    var stem:=_lens.global_position-_aim
    _held=atan2(stem.x,stem.z)
    var priority:=.0
    # Look across the reaching forearm. Keep the table, shelter and
    # advertising column in front of the camera even when space is tight.
    for offset: Vector3 in [Vector3(-1.54,.252,.34),Vector3(-1.5,.29,-.46),Vector3(-1.22,.31,.957),Vector3(-1.23,.38,-1.),Vector3(1.23,.29,1.09),Vector3(1.53,.39,.45),Vector3(1.51,.39,-.445)]:
        var eye:=_aim+stance*offset
        var azimuth:=atan2(eye.x-_aim.x,eye.z-_aim.z)
        var swing:=wrapf(azimuth-_held,-PI,PI)
        _ray.to=eye
        var hit:=state.intersect_ray(_ray)
        if hit:
            var point: Vector3=hit.position
            eye=point.move_toward(_aim,.24)
        # Sweeping in the ground plane keeps the lens below sunshades.
        # Prefer an unobstructed quarter-turn instead of crossing over
        # the actor's head if the cat comes up from the other side.
        var advantage:=minf(1.55,eye.distance_to(_aim))-.115*priority-.26*absf(swing)-1.4*smoothstep(1.7,2.77,absf(swing))
        var flat:=Vector2(stem.x,stem.z).length()
        for i in range(1,8):
            var u:=i/8.
            var angle:=_held+u*swing
            var radius:=lerpf(flat,1.56,u)
            _ray.to=_aim+Vector3(sin(angle)*radius,lerpf(stem.y,offset.y,u),cos(angle)*radius)
            var wall:=state.intersect_ray(_ray)
            if wall:
                advantage-=.38
        priority+=1.
        if advantage>best:
            _eye=eye
            _swing=swing
            best=advantage

func update(game,t: float,duration: float,dt: float) -> void:
    if _release<=.0 or not is_instance_valid(_lens): return
    var control=game.camera
    if control.mode==2 or absf(wrapf(control.yaw-_azimuth,-PI,PI))>.13 or absf(control.pitch-_pitch)>.116:
        _over=true
    if _over:
        _release=move_toward(_release,.0,dt*2.9)
    var w:=smoothstep(.0,1.32,t)*(1.-smoothstep(duration-1.11,duration-.012,t))*_release
    w*=minf(1.,_quality*1.38)
    if w<.0001: return
    var natural:=_lens.global_transform
    var subject:=_aim+Vector3.UP*(.42*(1.-smoothstep(.21,1.2,t))+.47*smoothstep(duration-1.15,duration-.2,t)-.076)
    var offset:=natural.origin-subject
    var close:=_eye-subject
    var delta:=wrapf(atan2(offset.x,offset.z)-_held,-PI,PI)
    var yaw:=_held+lerpf(delta,_swing,w)
    var r:=lerpf(Vector2(offset.x,offset.z).length(),Vector2(close.x,close.z).length(),w)
    var arm:=Vector3(sin(yaw)*r,lerpf(offset.y,close.y,w),cos(yaw)*r)
    var eye:=subject+arm
    _ray.from=subject
    _ray.to=eye
    var hit:=_lens.get_world_3d().direct_space_state.intersect_ray(_ray)
    if hit:
        eye=hit.position.move_toward(subject,.144)
    if eye.distance_to(subject)<.22: return
    var focus:=Transform3D(Basis.IDENTITY,eye).looking_at(subject)
    _lens.global_transform=Transform3D(natural.basis.slerp(focus.basis,minf(1.,w*1.86)),eye)
    if not _snap and t>2.42 and w>.94:
        _snap=true
        expose(game)

func expose(game) -> void:
    if _pending or DisplayServer.get_name()=="headless": return
    _pending=true
    RenderingServer.frame_post_draw.connect(_take.bind(game.get_viewport()),CONNECT_ONE_SHOT)

func _take(view: Viewport) -> void:
    _pending=false
    if not is_instance_valid(view): return
    var image:=view.get_texture().get_image()
    if not image or image.is_empty(): return
    var size:=Vector2(image.get_size())
    # Keep caption, map and proximity prompts outside the print even if
    # a conversation starts behind the photographer at this instant.
    var h:=minf(size.y*.574,size.x*.428)
    var span:=Vector2(h*1.45,h)
    var content:=image.get_region(Rect2i(Rect2(size*Vector2(.5,.464)-span*.5,span)))
    content.resize(580,400,Image.INTERPOLATE_LANCZOS)
    content.convert(Image.FORMAT_RGBA8)
    content.generate_mipmaps()
    photo=ImageTexture.create_from_image(content)

func hang() -> void:
    if not photo: return
    var print_material:=StandardMaterial3D.new()
    print_material.albedo_texture=photo
    print_material.emission_enabled=true
    print_material.emission_texture=photo
    print_material.emission_energy_multiplier=.26
    print_material.emission=Color(.43,.36,.33)
    print_material.roughness=.94
    print_material.metallic_specular=.04
    print_in_window.material_override=print_material
    print_in_window.visible=true

func present() -> void:
    if photo:
        lifetime=5.5
        show_clock=.0

func tick(dt: float) -> void:
    if lifetime>.0:
        lifetime=maxf(.0,lifetime-dt)
        show_clock+=dt

func draw(d) -> void:
    if not photo or lifetime<=.0: return
    var w:=minf(316.,d.size.x*.271)
    var h:=w*.69
    var alpha:=smoothstep(.0,.37,show_clock)*smoothstep(.0,.56,lifetime)
    var rect:=Rect2(Vector2(d.size.x*.969-w+(1.-alpha)*22.,d.size.y*.213),Vector2(w,h))
    var stock:=rect.grow(8.)
    stock.size.y+=31.
    d.draw_rect(Rect2(stock.position+Vector2(3,5),stock.size),Color(.01,.01,.01,.35*alpha))
    d.draw_rect(stock,Color(.965,.925,.84,alpha))
    d.draw_texture_rect(photo,rect,false,Color(1.,1.,1.,alpha))
    d.words("Bembel  ·  Kaiserstraße",Vector2(rect.position.x+3.,rect.end.y+24.),15,Color(.14,.125,.095,alpha),true)
