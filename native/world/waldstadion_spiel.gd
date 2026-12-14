extends Node3D
## A recorded possession sequence from the local football simulation.
## Animate its 23 live skeletons, ball, ground shadows, chants and score.
signal sound(key: String, gain: float)
const Human=preload("res://humans/human.gd")
const Packed=preload("res://packed.gd")
const KIT=preload("res://world/waldstadion_trikot.gdshader")
const Loader=preload("res://world/waldstadion_laden.gd")
const COUNT:=23
const TEAMS:=["heim","heim_b","gast","gast_b","tor_heim","tor_gast","schiri"]
const RATE:=25.
var _data: PackedVector4Array
var _ball_motion: PackedVector3Array
var _goal: int
var _frames: int
var _kicks: Array
var _board: ShaderMaterial
var _screens: Array[Texture2D]
var _kit: Array[ShaderMaterial]=[]
var _players: Array[Human]=[]
var _ball:=MeshInstance3D.new()
var _ball_mat:=StandardMaterial3D.new()
var _shadows:=MultiMesh.new()
var _clock:=.0
var _previous:=-1
var _phase:=-1
var _flood:=-1.
var cheer:=.0

func build(board: ShaderMaterial,screens: Array[Texture2D],loader: Loader,blob_texture: Texture2D) -> void:
    _board=board
    _screens=screens
    var movie:=loader.movie
    loader.movie=null
    _frames=movie.header.frame
    _goal=movie.header.goal
    _kicks=movie.header.kicks
    _data=movie.next()
    _ball_motion=movie.next()
    assert(movie.done() and _data.size()==COUNT*_frames and _ball_motion.size()==_frames)
    var sphere:=SphereMesh.new()
    sphere.radius=.11
    sphere.height=.22
    sphere.radial_segments=24
    sphere.rings=14
    _ball_mat.albedo_texture=loader.texture("ball.png")
    _ball_mat.emission_enabled=true
    _ball_mat.emission_texture=_ball_mat.albedo_texture
    _ball_mat.emission=Color.WHITE
    sphere.material=_ball_mat
    _ball.mesh=sphere
    add_child(_ball)
    _ball.position=_ball_motion[0]
    var shadows:=MultiMeshInstance3D.new()
    _shadows.transform_format=MultiMesh.TRANSFORM_3D
    var blob:=PlaneMesh.new()
    blob.size=Vector2(1.,1.)
    var shade:=StandardMaterial3D.new()
    shade.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    shade.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    shade.albedo_texture=blob_texture
    shade.albedo_color=Color(.0,.0,.0,.97)
    blob.material=shade
    _shadows.mesh=blob
    _shadows.instance_count=COUNT+1
    shadows.multimesh=_shadows
    shadows.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    shadows.custom_aabb=AABB(Vector3(-60.,.0,-38.),Vector3(120.,.8,76.))
    add_child(shadows)
    for i in COUNT:
        var actor:=Human.new()
        add_child(actor)
        actor.setup("fan",2,i*.182)
        actor.blend_arms()
        if i==0:
            for strip in TEAMS:
                var mat:=ShaderMaterial.new()
                mat.shader=KIT
                mat.set_shader_parameter("kit",loader.texture(strip+".jpg"))
                mat.set_shader_parameter("atlas",actor.model.materials.far.albedo_texture)
                _kit.append(mat)
        var team:=i/11
        var kit:=6 if i==22 else (4+team if i%11==0 else team*2+int(i%3==0))
        actor.parts.far.material_override=_kit[kit]
        actor.scale*=.96+.014*(i%7)
        _players.append(actor)

func _blob(i: int,pos: Vector3,size: Vector3) -> void:
    _shadows.set_instance_transform(i,Transform3D(Basis.from_scale(size),Vector3(pos.x,.057,pos.z)))

func tick(dt: float,cam: Vector3,flood: float) -> void:
    _clock=fposmod(_clock+dt*RATE,float(_frames))
    var f:=floori(_clock)
    var t:=_clock-f
    var next:=mini(_frames-1,f+1)
    if absf(flood-_flood)>.002:
        _flood=flood
        for mat in _kit:
            mat.set_shader_parameter("flood",flood)
        _ball_mat.emission_energy_multiplier=.45*flood
    var dist:=cam.distance_to(_ball.position)
    var level:=1.-smoothstep(27.,124.,dist)
    if f!=_previous:
        if f<_previous:
            _previous=-1
            if dist<130.:
                sound.emit("whistle",.24*level)
        if _previous<_goal and f>=_goal:
            sound.emit("goal",.25+.41*level)
        for k: float in _kicks:
            if k>_previous and k<=f and level>.02:
                sound.emit("kick",.43*level)
        _previous=f
    var phase:=0 if f<_goal else (1 if f<_goal+7*RATE else 2)
    if phase!=_phase:
        _phase=phase
        _board.set_shader_parameter("sheet",_screens[phase])
    cheer=move_toward(cheer,1. if phase==1 else .0,dt*(3.25 if phase==1 else .75))
    var pos:=_ball_motion[f].lerp(_ball_motion[next],t)
    var delta:=pos-_ball.position
    if delta.length_squared()<1. and delta.length_squared()>.000001:
        var axis:=Vector3.UP.cross(delta)
        if axis.length_squared()>.000001:
            _ball.rotate(axis.normalized(),delta.length()/.11)
    _ball.position=pos
    _blob(COUNT,pos,Vector3(.32,1.,.32))
    for i in COUNT:
        var actor:=_players[i]
        var a:=_data[f*COUNT+i]
        var b:=_data[next*COUNT+i]
        var p:=a.lerp(b,t)
        actor.position=Vector3(p.x,.044,p.y)
        actor.rotation.y=lerp_angle(a.z,b.z,t)
        var clip:="cheer" if p.w<.0 else "run" if p.w>4.4 else "jog" if p.w>2.1 else "walk" if p.w>.37 else "stand"
        var pace:=actor.natural_speed(clip)
        actor.play(clip,.17,clampf(p.w/pace,.62,1.55) if pace>.04 else 1.)
        actor.advance(dt)
        _blob(i,actor.position,Vector3(1.38,1.,1.16))
