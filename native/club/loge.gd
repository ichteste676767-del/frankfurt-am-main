extends "res://club/saal.gd"
## Separate geometry and lighting. The active player and camera stay in the
## same World3D. No second viewport, video, world light or reflection probe.
const Performer=preload("res://club/tanz.gd")
const SEAT:=Vector3(.0,.017,2.41)
const SEAT_PITCH:=-.063
const FINISHES={
    "shade":["","211824",.79,.0,0],
    "wall":["wallpaper","b7c5d5",.71,.0,0],
    "walnut":["walnut","f2dbcb",.42,.0,0],
    "onyx":["marble","a38983",.26,.08,0],
    "brass":["","d6a467",.29,.74,0],
    "velours":["velvet_blue","989dc5",.76,.0,3],
    "parquet":["floor","e1d3cb",.32,.0,4],
    "silk":["","fff5ed",.73,.0,2],
    "skyline":["","ffffff",.9,.0,1]
}
var performer:=Performer.new()
var artist:=3
var cast: Dictionary
var contacts:=preload("res://fx/kontakt.gd").new()
var rim: SpotLight3D
var time:=.0
var style:=0
var _mode:=-1
var cinema:=false
var _focus:=Vector3.ZERO
var _pose_center:=Vector3.ZERO
var _close:=.0
var _headroom:=.0

func _finish(key: String) -> ShaderMaterial:
    var row: Array=FINISHES[key]
    var material:=ShaderMaterial.new()
    material.shader=preload("res://club/loge.gdshader")
    material.set_shader_parameter("main_view",texture("mainblick"))
    if row[0]!="":
        material.set_shader_parameter("fabric",texture(row[0]))
    material.set_shader_parameter("tint",Color(row[1]))
    material.set_shader_parameter("finish",row[2])
    material.set_shader_parameter("metal",row[3])
    material.set_shader_parameter("kind",row[4])
    return material

func build(hall,level: int,assets,stage: Array) -> void:
    name="Mainloge"
    add_child(shell)
    add_child(blockers)
    box(Vector3(0.,-.12,0.),Vector3(6.6,.24,6.6))
    textures=hall.textures
    var file: Packed=assets.take("loge")
    for key: String in file.header.surfaces:
        var arrays:=[]
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX]=file.next()
        arrays[Mesh.ARRAY_NORMAL]=file.next()
        arrays[Mesh.ARRAY_TEX_UV]=file.next()
        arrays[Mesh.ARRAY_INDEX]=file.next()
        var mesh:=ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        mesh.surface_set_material(0,_finish(key))
        var item:=MeshInstance3D.new()
        item.name=key
        item.mesh=mesh
        item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(item)
    assert(file.done())
    env=hall.env.duplicate() as Environment
    env.ambient_light_color=Color("d4b8da")
    env.ambient_light_energy=.183
    env.fog_enabled=false
    _spot(Vector3(-1.68,2.87,1.84),Vector3(-.12,1.18,.0),Color("ffe1c8"),4.93,36.,5.47,true)
    _spot(Vector3(2.18,2.2,1.54),Vector3(.13,1.37,.04),Color("ebdde7"),1.46,41.,5.06)
    # Cool grazing light from the window complements the table lamps.
    _spot(Vector3(-2.04,2.07,-1.91),Vector3(-.14,1.16,.0),Color("779aff"),7.93,32.,5.38)
    rim=_spot(Vector3(.97,2.91,-2.16),Vector3(.0,1.25,.04),Color("ff1e57"),6.65,29.,5.28)
    for s: float in [-1.,1.]:
        _pool(Vector3(2.045*s,1.18,-1.19),Color("ff204b"),3.1,2.81)
        _pool(Vector3(2.42*s,1.65,2.18),Color("f95e61"),1.53,2.63)
    quality(level)
    add_child(performer)
    performer.setup("nadia",3,true,assets)
    for i in stage.size():
        var next:=Performer.new()
        next.hide()
        add_child(next)
        next.setup(assets.ARTISTS[i],i,true,assets,stage[i])
        cast[i]=next
    cast[3]=performer
    add_child(contacts)
    contacts.top_level=true
    contacts.global_transform=Transform3D.IDENTITY

func begin(game,index:=3) -> void:
    artist=index
    cinema=false
    performer.hide()
    performer=cast[index]
    performer.gratitude=.0
    performer.teasing=false
    performer.speech=.0
    performer.show()
    show()
    time=.0
    _mode=-1
    performer.seek(.0)
    game.player.warp(to_global(SEAT),PI)
    game.player.play_event("sit",performer.duration+1.,.0)
    game.camera.environment=env
    game.camera.mode=2
    game.camera.reset()
    game.camera.pitch=SEAT_PITCH
    _view(game.camera)

func toggle_camera(cam) -> void:
    cinema=not cinema
    _mode=-1
    if cinema:
        _focus=performer.joint_local("Head")
        _pose_center=performer.joint_local("Hips")
        _close=.0
        _headroom=.0
    _view(cam)

# A short arc stays between the seat and the stage. Filter the shoulders
# and pelvis independently so the lens does not bob with the downbeat.
func _dolly(cam,dt: float) -> void:
    var tempo:=time*112.5/60.
    var phase:=TAU*tempo/32.+artist*1.41
    var face:=performer.joint_local("Head")
    var pelvis:=performer.joint_local("Hips")
    _focus=_focus.lerp(face,1.-exp(-dt*5.2))
    _pose_center=_pose_center.lerp(pelvis,1.-exp(-dt*3.1))
    var low:=1.-smoothstep(.72,.93,_pose_center.y)
    var portrait:=smoothstep(-.4,.74,cos(TAU*(tempo-10.)/32.))*(1.-low)
    # Widen while a flourish rises above the crown, keep fingertips in view.
    var high:=maxf(performer.joint_local("LeftHand").y,performer.joint_local("RightHand").y)
    portrait*=1.-.49*smoothstep(1.47,1.74,high)
    _close=lerpf(_close,portrait,1.-exp(-dt*1.94))
    var target:=_pose_center.lerp(_focus,.17+.36*_close)
    target.y=lerpf(1.005-.17*low,_focus.y-.279,_close)
    var tip:=maxf(performer.joint_local("LeftFinger22").y,performer.joint_local("RightFinger22").y)
    var raise:=smoothstep(1.48,1.81,tip)
    _headroom=lerpf(_headroom,raise,1.-exp(-dt*(9. if raise>_headroom else 3.9)))
    target.y+=.157*_headroom
    target.x*=.86
    var angle:=.36*sin(phase)+.118*sin(phase*2.-.54)
    var away:=Vector3(sin(angle),.0,cos(angle))*(2.25-.42*_close-.18*low)
    away.y=.25+.096*cos(phase)-.06*low+.068*_close
    var p:=target+away
    # Player mesh is hidden here. Use the clear space above the seat,
    # leaving 13 cm before the upholstered backrest.
    p.z=minf(p.z,2.58)
    cam.global_position=to_global(p)
    cam.look_at(to_global(target))
    cam.fov=52.-10.*_close-3.*low
    cam.set_cull_mask_value(11,false)
    cam.set_cull_mask_value(12,false)
    if _mode!=-2:
        _mode=-2
        cam.reset_physics_interpolation()

func _view(cam,dt:=.0) -> void:
    if cinema:
        _dolly(cam,dt)
        return
    var first: bool=cam.mode==2
    var side: float=.0 if first else (-1. if cam.mode==1 else 1.)
    var eye:=Vector3(.0,1.224,2.252) if first else Vector3(.963*side,1.443,3.073)
    var yaw:=clampf(wrapf(cam.yaw-PI,-PI,PI),-.85,.85)
    cam.yaw=PI+yaw
    cam.pitch=clampf(cam.pitch,-.54,.38)
    var gaze:=Vector3(.0,eye.y,.0)-eye
    gaze=gaze.normalized().rotated(Vector3.UP,yaw)*cos(cam.pitch)+Vector3.UP*sin(cam.pitch)
    cam.global_position=to_global(eye)
    cam.look_at(cam.global_position+gaze)
    cam.fov=56. if first else 51. if cam.mode==3 else 43.
    cam.set_cull_mask_value(11,not first)
    cam.set_cull_mask_value(12,not first)
    if cam.mode!=_mode:
        _mode=cam.mode
        cam.reset_physics_interpolation()

func play_frame(game,dt: float) -> void:
    time+=dt
    quality(game.quality)
    performer.advance(dt)
    var pulse:=.5+.5*sin(time*TAU*112.5/480.)
    rim.light_energy=6.92+2.31*pulse+1.5*performer.gratitude
    rim.light_color=[Color("ff1551"),Color("ffab43"),Color("c238f3")][style]
    env.glow_intensity=.51+.09*pulse
    var shoulder:=performer.joint_local("Head").lerp(performer.joint_local("Hips"),.41)
    rim.look_at(to_global(shoulder))
    _view(game.camera,dt)
    contacts.update(game.camera,game.player,null)
    performer.stamp(contacts)
    contacts.multimesh.visible_instance_count=contacts.count
