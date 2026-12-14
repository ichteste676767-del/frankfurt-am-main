extends "res://play/stand.gd"
## Four live exposures inside the booth. No second camera or texture
## readback while walking, and nothing is saved until the player asks.
const Seat=preload("res://play/atelier_pose.gd")
const Soles=preload("res://world/tram_schuhe.gd")
const Box=preload("res://play/silberbild_anzeige.gd")
const COST:=400
const NAMES:=["Passfoto","Grinsen","Schokoladenseite","Dicke Luft"]
const STORE:="user://Silberbild/"
var prints: Array[ImageTexture]=[]
var negative: Array[Image]=[]
var archive: Array[Image]=[]
var title:=""
var message:=""
var duration:=.0
var frame:=0
var pose:=0
var colour:=false
var flash:=.0
var delay:=.0
var phase:=""
var clock:=.0
var _sit: Seat
var _attachment: Vector3
var _transform: Transform3D
var _fov: float
var _mode: int
var _layers: int
var _target: Vector3
var _zoom:=.0
var _bearing:=.0
var _ready_for_stick:=false
var _lamp: OmniLight3D
var _click: AudioStreamPlayer
var _saved: String
var _subject: String
var _roll: int
var _in_flight:=false
var _prev_time: String
var _lens: Vector3
var _next:=.0
var _prior: Vector2

func stations() -> Dictionary:
    return {"foto_portrait":["Fotokabine · vier Bilder",1.77],"foto_seat":["Auf den Fotohocker setzen",1.27],
        "foto_print":["Silberbild · Fotostreifen",1.58],"foto_gallery":["Fotowand ansehen",1.24]}

func _mechanism() -> void:
    if _click:
        return
    _click=AudioStreamPlayer.new()
    add_child(_click)
    var sample:=AudioStreamWAV.new()
    sample.mix_rate=24000
    sample.format=AudioStreamWAV.FORMAT_16_BITS
    var buffer:=PackedByteArray()
    var noise:=RandomNumberGenerator.new()
    noise.seed=641969
    var v:=.0
    buffer.resize(2*6500)
    for i in 6500:
        var t:=float(i)/24000.
        var click:=exp(-t*142.)+.73*exp(-absf(t-.043)*266.)+.5*exp(-absf(t-.106)*173.)
        var drive:=smoothstep(.085,.136,t)*smoothstep(.0,.13,.245-t)
        v=lerpf(v,noise.randf_range(-1.,1.),.61)
        var a:=click*(v+.29*sin(7106.*t))+.17*drive*(v+.35*sin(t*(2360.-1860.*t)))
        buffer.encode_s16(2*i,clampi(roundi(a*27267.),-32767,32767))
    sample.data=buffer
    _click.stream=sample

func _photograph() -> void:
    phase="view"
    var a: Dictionary=venue.spots.foto_seat
    _sit=Seat.new()
    _sit.locate(a,true,false)
    _attachment=_sit.stage*Vector3(0,.134,.03)
    _lens=venue.spots.foto_flash.point
    _lamp=OmniLight3D.new()
    add_child(_lamp)
    _lamp.light_color=Color.html("ffeded")
    _lamp.light_cull_mask=1<<15
    _lamp.light_size=.439
    _lamp.light_energy=.24
    _lamp.omni_range=2.27
    _lamp.omni_attenuation=1.28
    _lamp.light_volumetric_fog_energy=.0
    _lamp.global_position=_sit.stage*Vector3(-.292,.94,.892)
    _bearing=.0
    _zoom=.0
    _ready_for_stick=false
    _mechanism()
    clock=.0
    pose=0
    flash=.0
    frame=0
    prints.clear()
    negative.clear()

func begin(at: String) -> void:
    super.begin(at)
    _subject=game.player.subject
    _roll+=1
    message=""
    duration=.0
    _in_flight=false
    if at in ["foto_print","foto_gallery"] and archive.size()==4:
        _show_saved()
    elif at=="foto_gallery":
        phase="gallery"
    else:
        _photograph()

func _setting() -> void:
    var cam: Camera3D=game.camera
    _transform=cam.global_transform
    _fov=cam.fov
    _mode=game.camera.mode
    _layers=cam.cull_mask
    game.camera.mode=0
    cam.set_cull_mask_value(11,true)
    cam.set_cull_mask_value(12,true)
    var actor=game.player.avatar
    _prior=Vector2(actor.anger,actor.speak)
    _sit.take(game.player)
    # The booth cuts to its own lens with the subject already in place.
    # Skip the head-down search for the seat used in the hair salon.
    actor.play("sit",.0,.76,true)
    actor.elapsed=.327
    _target=_sit.stage*Vector3(.0,.838,.08)
    cam.global_position=_lens
    cam.look_at(_target)
    cam.fov=34.
    cam.reset_physics_interpolation()

func _notice(what: String) -> void:
    message=what
    duration=2.55

func _show_saved() -> void:
    negative.assign(archive)
    title=_prev_time
    _print()
    phase="album"

func _print() -> void:
    prints.clear()
    for original in negative:
        var image:=original.duplicate() as Image
        if not colour:
            image.adjust_bcs(.98,1.18,.0)
        prints.append(ImageTexture.create_from_image(image))

func _file() -> void:
    if _saved!="":
        _notice("Bereits gespeichert  ·  "+_saved)
        return
    if prints.size()!=4 or (game.manual and not OS.has_environment("ASTRA_SHOTS")):
        return
    # The player explicitly chose to keep the strip. Use the private
    # game directory, never a camera, Photos library or network service.
    var dest:=OS.get_environment("ASTRA_SHOTS")+"/" if game.manual else ProjectSettings.globalize_path(STORE)
    if DirAccess.make_dir_recursive_absolute(dest)!=OK:
        _notice("Ordner nicht verfügbar")
        return
    var roll:=Image.create_empty(432,2084,false,Image.FORMAT_RGB8)
    roll.fill(Color("faefda"))
    for i in 4:
        var shot:=prints[i].get_image()
        shot.convert(Image.FORMAT_RGB8)
        roll.blit_rect(shot,Rect2i(0,0,400,500),Vector2i(16,16+i*516))
    var file:="Frankfurt-"+Time.get_datetime_string_from_system().replace(":",".")+"-"+str(Time.get_ticks_usec()%100000)+".png"
    if roll.save_png(dest+file)==OK:
        _saved=file
        _notice("Gespeichert im Ordner Silberbild")
    else:
        _notice("Schreiben fehlgeschlagen")

func _select() -> void:
    if phase=="view":
        if game.cash<COST:
            _notice("Dir fehlen "+game.euro(COST-game.cash))
            return
        phase="rolling"
        delay=2.45
        _next=clock+.38
    elif phase=="rolling":
        if clock>=_next: delay=minf(delay,.141)
    elif phase=="album":
        _file()
    elif phase=="gallery":
        _photograph()

func key(k: Key) -> void:
    if not active:
        return
    if k in [KEY_SPACE,KEY_E,KEY_ENTER,KEY_KP_ENTER]:
        _select()
    elif k in [KEY_BACKSPACE,KEY_ESCAPE]:
        finish()
    elif k==KEY_C or k==KEY_UP:
        colour=not colour
        _saved=""
        _print()
    elif k in [KEY_LEFT,KEY_RIGHT]:
        pose=wrapi(pose+(1 if k==KEY_RIGHT else -1),0,4)
    elif k>=KEY_1 and k<=KEY_4:
        pose=k-KEY_1
    elif k in [KEY_R,KEY_DOWN] and phase=="album":
        _leave()
        _photograph()
    elif k in [KEY_D,KEY_F] and phase=="album" and not game.manual:
        if _saved!="":
            OS.shell_open(ProjectSettings.globalize_path(STORE))

func _trigger() -> void:
    if _in_flight:
        return
    if DisplayServer.get_name()=="headless":
        _notice("Fotokabine braucht eine Bildausgabe")
        phase="view"
        return
    _in_flight=true
    _lamp.light_energy=.694
    RenderingServer.frame_post_draw.connect(_expose.bind(_roll),CONNECT_ONE_SHOT)

func _expose(roll: int) -> void:
    if not active or roll!=_roll or phase!="rolling" or not _in_flight:
        return
    _in_flight=false
    # Frame the middle of the actual 3D viewport. The HUD leaves these
    # pixels untouched even at the smallest supported window size.
    var image: Image=game.get_viewport().get_texture().get_image()
    if not image or image.is_empty() or game.cash<COST:
        phase="view"
        negative.clear()
        prints.clear()
        frame=0
        _notice("Keine Aufnahme  ·  Kein Geld abgebucht")
        return
    var gate:=Box.gate(Vector2(image.get_size())).grow(-2.)
    var original:=image.get_region(Rect2i(gate))
    original.resize(400,500,Image.INTERPOLATE_LANCZOS)
    original.convert(Image.FORMAT_RGBA8)
    negative.append(original)
    _print()
    _click.volume_db=linear_to_db(maxf(.0001,game.volume))-4.
    _click.play()
    flash=1.
    frame+=1
    _next=clock+.56
    delay=2.24
    if frame==4:
        var t:=int(game.city.weather.hours*60.)
        title="Frankfurt am Main     %02d:%02d"%[t/60,t%60]
        _prev_time=title
        _saved=""
        archive.assign(negative)
        game.earn(-COST,"Silberbild · ein Fotostreifen")
        phase="album"

func drive(dt: float,move: Vector2) -> bool:
    if not _sit:
        return false
    if not _sit.staged:
        _setting()
    if game.player.subject!=_subject or game.player.state!="foot":
        finish()
        return false
    var actor:=_sit.actor
    var nudge:=Vector2.ZERO
    if _ready_for_stick:
        nudge=move
    elif move.length_squared()<.04 or clock>.72:
        _ready_for_stick=true
    _zoom=clampf(_zoom+dt*nudge.y,-.89,1.)
    _bearing=clampf(_bearing+dt*1.72*nudge.x,-.74,.74)
    var view: Vector3=_lens
    var turning:=.59 if pose==2 else .0
    view+=_sit.stage.basis*Vector3(_bearing+turning,.118 if pose==1 else (-.25 if pose==3 else .01),.0)
    actor.attention=view
    actor.smile=1. if pose==1 else (.54 if pose==2 else .01)
    actor.anger=.97 if pose==3 else .0
    actor.speak=.42 if pose==1 else .0
    actor.advance(dt)
    actor.global_position=_attachment-actor.global_basis*actor.matrices[0].origin
    Soles.ground(actor,_sit.stage.origin.y-.524-actor.global_position.y)
    var target:=_sit.stage.origin+Vector3.UP*(.79 if _subject=="kaan" else .737)
    target=target.lerp(actor.eyes_world()-.054*Vector3.UP,.76)
    _target=_target.lerp(target,1.-exp(-dt*3.86))
    game.camera.global_position=_lens
    game.camera.look_at(_target)
    game.camera.fov=34.-_zoom*8.
    if not _in_flight:
        _lamp.light_energy=.214+flash*.79
    return true

func step(dt: float,_move: Vector2) -> void:
    clock+=dt
    duration=maxf(.0,duration-dt)
    flash=maxf(.0,flash-dt*4.38)
    if phase=="rolling" and not _in_flight:
        delay=maxf(.0,delay-dt)
        if delay<=.0:
            _trigger()

func draw(d) -> void:
    Box.draw(d,self)

func _leave() -> void:
    if _lamp:
        _lamp.queue_free()
        _lamp=null
    if not _sit:
        return
    if _sit.staged:
        if _sit.actor==game.player.avatar:
            _sit.actor.anger=_prior.x
            _sit.actor.speak=_prior.y
            _sit.release(game.player)
        game.camera.mode=_mode
        game.camera.cull_mask=_layers
        game.camera.global_transform=_transform
        game.camera.fov=_fov
        game.camera.reset_physics_interpolation()
    _sit=null

func finish() -> void:
    if active:
        _roll+=1
        _in_flight=false
        _leave()
        phase=""
        prints.clear()
        negative.clear()
        super.finish()
