extends Node3D
## Lotte und ihr Schoppephon, just inside the bollards of St Katharinen.
const Instrument=preload("res://musikant/instrument.gd")
const Musician=preload("res://musikant/lotte.gd")
const Sound=preload("res://musikant/ton.gd")
const Score=preload("res://musikant/partitur.gd")
const Duet=preload("res://musikant/duett.gd")
const Sheet=preload("res://musikant/notenblatt.gd")
const ORT:=Vector3(215.46,.0,-521.52)
const RICHTUNG:=-.88
const OFFER:="Mit Lotte Schoppephon spielen"
var game
var active:=false
var lotte: Musician
var prop: Instrument
var sound: Sound
var score: Score
var duet:=Duet.new()
var _sheet: Sheet
var _time:=.0
var _last:=-.01
var _dt:=.0
var _bus:=false
var _playing:=false
var _loaded: Dictionary={}
var _job:=-1
var _path:=preload("res://musikant/gehweg.gd").new()
var _framing:=false
var _entry_angles:=Vector2.ZERO
var _quiet:=false
var _resume:=-1.
var _notice:=.0
var _listener: Node3D
var _watch:=Vector3.INF

func setup(world) -> void:
    game=world
    set_process(false)
    position=ORT
    rotation.y=RICHTUNG
    Instrument.layout(self)
    if "leben" in game and game.leben:
        _path.occupy(game.leben.ways,ORT,RICHTUNG)

func _read() -> void:
    _loaded=Instrument.data()

func _join() -> void:
    if _job>=0:
        WorkerThreadPool.wait_for_task_completion(_job)
        _job=-1

func _exit_tree() -> void:
    _join()
    _path.release()

func _open() -> void:
    _join()
    if not _loaded: _read()
    score=Score.new()
    prop=Instrument.new()
    add_child(prop)
    prop.setup(_loaded)
    _loaded={}
    lotte=Musician.new()
    add_child(lotte)
    lotte.place(prop)
    sound=Sound.new()
    add_child(sound)
    var channel:=&"Master"
    if game.klang.mix and AudioServer.get_bus_index(game.klang.mix.exterior)>0:
        channel=game.klang.mix.exterior
        _bus=true
    sound.setup(channel,game.manual)
    _last=_time-.001
    set_process(not game.manual)

func _process(_delta: float) -> void:
    # While the map or menu is up there is no city tick. The city bus
    # already mutes its output. Freeze these local cursors as well.
    if _playing: sound.pause(game.screen!="play")


func _close() -> void:
    if not prop: return
    set_process(false)
    reset()
    for node in [prop,lotte,sound]:
        node.queue_free()
    prop=null
    lotte=null
    sound=null
    score=null
    _bus=false
    _dt=.0
    _quiet=false
    _resume=-1.

func _foot() -> bool:
    return game.player.state=="foot" and not game.club.in_club and not game.fahren.active \
        and not game.lens_scope.engaged and not game.kaiser.active and not game.markt.active \
        and not game.sprueche.active and game.encounter.remaining<=.0 \
        and not ("rad" in game and game.rad.active)

func _within(p: Vector3) -> bool:
    var local:=to_local(p)
    if local.z<.26 or absf(local.y)>.59 or local.distance_squared_to(Vector3(.17,.0,.55))>3.7*3.7:
        return false
    var to_stage:=global_position+global_basis.z*.46-p
    to_stage.y=.0
    var facing:=Vector3(sin(game.camera.yaw),.0,cos(game.camera.yaw))
    return to_stage.normalized().dot(facing)>.25

func use() -> bool:
    if active:
        _leave()
        return true
    if not game or not _within(game.player.global_position) or not _foot(): return false
    if game.prompt!="" and game.prompt!=OFFER and not game.prompt.begins_with("Grüßen"): return false
    if not prop: _open()
    active=true
    if game.camera is Camera3D and game.camera.mode<=1:
        _framing=true
        _entry_angles=Vector2(game.camera.yaw,game.camera.pitch)
    duet.greet(_time)
    sound.prepare_keys()
    lotte.respond(.9)
    game.prompt=""
    game.hud.queue_redraw()
    return true

func _frame(dt: float) -> void:
    if not _framing: return
    var cam=game.camera
    # The camera owns the zoom, obstacle sweep and return to walking.
    # Never steer yaw/pitch. A manual pan releases the shot for this visit.
    if cam.mode>1 or Vector2(cam.yaw,cam.pitch).distance_squared_to(_entry_angles)>.000007:
        cam.conversation(Vector3.INF)
        _framing=false
        return
    # The stock conversation shot is normally framed on two eyes. Here the
    # subject also includes the instrument down to waist height. A closer
    # target on the same ray widens the shot without changing any settings.
    var p: Vector3=game.player.global_position
    var forward:=Vector3(sin(cam.yaw),.0,cos(cam.yaw))
    var right:=forward.cross(Vector3.UP)
    # Allow for the width of the instrument. Bias the existing follow
    # spring before its next sweep. The normal follow update still owns
    # collision clearance, damping on exit, and the neutral-camera option.
    var weight:=smoothstep(.0,.84,cam._push_in)
    var close:=1.-smoothstep(1.19,2.15,p.distance_to(ORT))
    var side:=.55+(.242+.457*close)*weight
    if weight>.0 and cam.movement_amount>.0:
        var spring:=weight*(1.-exp(-dt*29.))
        cam._side=lerpf(cam._side,.927+.706*close,spring)
        if close>.0:
            cam._distance=lerpf(cam._distance,.73+.59*close,spring)
    var eye:=p+Vector3.UP*1.526+right*side-forward*(.73+.386*close)
    var subject:=to_global(Vector3(.015,1.013+.029*close,.29))
    var focus:=eye.lerp(subject,.621)+Vector3.UP*.135+right*.186
    cam.conversation(focus)

# Follow the answering glasses with the player’s eyes. Primary attention
# (e.g. another conversation) always takes priority in the human rig.
func _release_eyes() -> void:
    if is_instance_valid(_listener) and _listener.street_attention==_watch:
        _listener.street_attention=Vector3.INF
    _listener=null
    _watch=Vector3.INF

func _listen(dt: float) -> void:
    if not ("avatar" in game.player): return
    var human=game.player.avatar
    if not _framing or human!=_listener or game.player.pace>.58:
        _release_eyes()
    if not _framing or game.player.pace>.58 or not is_instance_valid(human): return
    if human.street_attention.is_finite() and human.street_attention!=_watch: return
    var towards: Vector3=ORT-game.player.global_position
    if human.global_basis.z.dot(towards.normalized())<.18:
        _release_eyes()
        return
    var target:=to_global(Vector3(.0,1.455,.08))
    if duet.latest>=0 and _time<duet.flash_until+.22:
        target=to_global(Vector3(.891+(duet.latest-1.5)*.123,.628,.465))
    elif duet.mode==Duet.ANSWER and duet.listening(_time):
        target=to_global(Vector3(.0,1.045,.585))
    _listener=human
    _watch=_watch.lerp(target,1.-exp(-dt*12.)) if _watch.is_finite() else target
    human.street_attention=_watch

func _leave() -> void:
    _release_eyes()
    if _framing: game.camera.conversation(Vector3.INF)
    _framing=false
    active=false
    duet.reset()
    if game and game.prompt==OFFER:
        game.prompt=""
    if game and is_instance_valid(game.hud):
        game.hud.queue_redraw()

func key(k: Key) -> bool:
    if not active: return false
    if k==KEY_E or k==KEY_ESCAPE:
        _leave()
        return true
    if k in [KEY_1,KEY_2,KEY_3,KEY_4]:
        var number:=int(k)-KEY_1
        var hit:=duet.press(_time,number,score)
        prop.flash(10+number)
        sound.tap(number,true,1.)
        if hit: lotte.respond(.44 if duet.mode!=Duet.ANSWER else .83)
    elif k==KEY_R:
        if duet.mode==Duet.ANSWER: return true
        duet.capture(_time)
        lotte.respond(.81)
    elif k in [KEY_ENTER,KEY_KP_ENTER]:
        duet.challenge(_time,score)
        lotte.respond(1.)
    else:
        return false
    game.hud.queue_redraw()
    return true

func reset() -> void:
    if active: _leave()
    if sound and _playing:
        sound.stop()
        _playing=false
    if prop:
        prop.visible=false
        lotte.visible=false
    if game and game.prompt==OFFER: game.prompt=""

func draw(d) -> void:
    if not active or game.hide_hud: return
    if not _sheet: _sheet=Sheet.new()
    _sheet.draw(d if d is CanvasItem else d.canvas,_time,duet)

func tick(dt: float) -> void:
    var point: Vector3=game.player.global_position
    var d2:=point.distance_squared_to(ORT)
    if d2>49.*49.:
        if prop: _close()
        if _job>=0 and WorkerThreadPool.is_task_completed(_job):
            _join()
            _loaded={}
        return
    if not prop:
        if d2>36.*36.:
            if _job<0:
                _job=WorkerThreadPool.add_task(_read,false,"Schoppephon")
            return
        _open()
    if not _playing:
        sound.start(_time)
        _playing=true
        prop.visible=true
        lotte.visible=true
    var distance:=sqrt(d2)
    if active:
        if d2>5.5*5.5 or not _foot():
            _leave()
        else:
            _frame(dt)
            _listen(dt)
            game.prompt=""
    elif distance<4.4 and _within(point) and _foot():
        if game.prompt=="" or game.prompt.begins_with("Grüßen"):
            game.prompt=OFFER
    if sound._paused: sound.pause(false)
    _time=sound.advance(dt,distance,1. if _bus else game.volume,duet.silenced() or _time<_resume)
    _dt+=dt
    if distance>15. and _dt<(.065 if distance>24. else .033):
        return
    if active: duet.step(_time,sound)
    if _quiet!=duet.silenced():
        _quiet=duet.silenced()
        lotte.change_phrase()
        _resume=-1. if _quiet else _time+.164
    var bow_time:=duet.encore_end-_time
    lotte.bow=smoothstep(.04,.53,bow_time)*(1.-smoothstep(.55,1.03,bow_time))
    if distance<12. and "leben" in game:
        _passers(_dt)
    var right:=duet.around(_time,0) if duet.silenced() else score.around(_time,0)
    var left:=duet.around(_time,1) if duet.silenced() else score.around(_time,1)
    for note in [right[0],left[0]]:
        if note.x>maxf(_last,_resume) and _time-note.x<.11:
            prop.flash(roundi(note.y),note.z)
    _last=_time
    var rain: float=game.city.weather.rain
    var night: float=maxf(game.city.weather.street_lights,1.-smoothstep(.07,.87,game.city.weather.daylight))
    var focus:=point+Vector3.UP*1.52 if distance<5.7 else Vector3.INF
    lotte.perform(_dt,_time,right,left,focus,active,rain)
    prop.update(_dt,_time/Score.BEAT,night,rain)
    _dt=.0


# A passing glance, never a reservation, forced stop or animation. The
# pedestrian director expires the short interest and keeps control of gait.
func _passers(dt: float) -> void:
    _notice-=dt
    if _notice>.0: return
    _notice=.47
    var eyes:=Vector2(ORT.x,ORT.z)
    for person in game.leben.nearby(ORT,5.25):
        if person.busy or person.crossing>.0 or person.flee_time>.0 or person.rest>.0 or person.partner:
            continue
        if person.interest>.0 or person.glance>.0 or person.shared_attention.is_finite() or person.talking>.0:
            continue
        if person.uid%3==0 or person.facing.dot(eyes-person.pos)<.58 or person.avatar.clip in ["phone","text","phonewalk","textwalk"]:
            continue
        if fposmod(_time+person.phase,4.7)>(1.04 if active else .63): continue
        person.interest_at=eyes
        person.interest=.64+.15*sin(person.phase)
        break
