extends Node3D
## Pocket camera. Input, fixed steps and drawing belong to the game. This node
## has no process callbacks and owns no render or sound nodes when put away.
const Optics=preload("res://linse/optik.gd")
const Portrait=preload("res://linse/portraet.gd")
const Roll=preload("res://linse/film.gd")
const Finder=preload("res://linse/sucher.gd")
const Sound=preload("res://linse/klick.gd")
const DRIVE:=["Einzelbild","3 Sekunden","Dreierstreifen"]
var game
var active:=false
var optics: Optics
var roll:=Roll.new()
var album:=false
var clean:=false
var grid:=false
var help:=false
var film:=0
var format:=0
var exposure:=0
var drive:=0
var posture:=0
var expression:=0
var countdown:=.0
var flash:=.0
var preview:=.0
var message:=""
var message_time:=.0
var inspect:=1.
var pan:=Vector2.ZERO
var _post:=false
var _hud_visible:=false
var _armed:=false
var _sound: Sound
var _size:=Vector2.ZERO
var _start:=Vector3.ZERO
var _prior_speed:=Vector3.ZERO
var _prior_pace:=.0
var _prior_yaw:=.0
var _prior_pitch:=.0
var _subject:=""
var _detail:=""

func setup(app) -> void:
    game=app
    if not game.departing.is_connected(reset): game.departing.connect(reset)

func _redraw() -> void:
    if is_instance_valid(game.hud): game.hud.queue_redraw()

func _notice(what: String,duration:=1.75) -> void:
    message=what
    message_time=duration
    _redraw()

func begin() -> bool:
    if active or not is_inside_tree() or game.screen!="play": return false
    var player=game.player
    if player.state!="foot" or player.avatar.lock_pose or player.social_lock>.0: return false
    if player._takeoff or player.avatar.jump_weight>.18: return false
    if game.lens_scope.engaged or game.club.in_club or game.kaiser.active or game.markt.active or game.wohnung.active or game.hbf.at_counter(): return false
    if game.streit.selected!=game.streit.HANDS or game.streit._action!=game.streit.FREE or game.streit._pending!=game.streit.FREE:
        game.hud.notice("Für die Kamera brauchst du freie Hände.",2.)
        return false
    game.kaiser.release_camera()
    game.hbf.schalter.release_camera()
    _subject=player.subject
    _start=player.global_position
    _prior_speed=player.velocity
    _prior_pace=player.pace
    _prior_yaw=game.camera.yaw
    _prior_pitch=game.camera.pitch
    player.pace=.0
    player.velocity=Vector3.ZERO
    active=true
    album=false
    help=false
    clean=false
    _size=get_viewport().get_visible_rect().size
    optics=Optics.new()
    optics.take(self,game)
    optics.stock(film,format,exposure)
    optics.frame(.0,posture,expression,format,false)
    if DisplayServer.get_name()!="headless":
        _sound=Sound.new()
        add_child(_sound)
        if game.klang.mix: _sound.bus=game.klang.mix.output
    _redraw()
    return true

func _cancel() -> void:
    countdown=.0
    _armed=false
    roll.strips.clear()
    if RenderingServer.frame_post_draw.is_connected(_read_frame):
        RenderingServer.frame_post_draw.disconnect(_read_frame)
    _restore_hud()

func reset() -> void:
    if not active: return
    active=false
    _cancel()
    if is_instance_valid(_sound):
        _sound.stop()
        _sound.free()
    _sound=null
    if is_instance_valid(game.player) and game.player.avatar==optics.actor and game.player.state=="foot" and _start.is_equal_approx(game.player.global_position):
        game.player.pace=_prior_pace
        game.player.velocity=_prior_speed
    optics.release()
    optics=null
    if is_instance_valid(game.camera):
        game.camera.yaw=_prior_yaw
        game.camera.pitch=_prior_pitch
    album=false
    flash=.0
    preview=.0
    message_time=.0
    _redraw()

func _exit_tree() -> void:
    if _post: _cancel()
    if active and is_instance_valid(game) and game.is_inside_tree() and not game.is_queued_for_deletion():
        reset()

func turn(delta: Vector2) -> void:
    if not active or help or _post: return
    if album:
        if inspect>1.:
            pan=(pan+delta*1.6/_size).clampf(-1.,1.)
        return
    optics.turn(delta,game.camera.sensitivity,game.camera.invert_y)

func mouse(event: InputEvent) -> bool:
    if not active: return false
    if event is InputEventMouseMotion:
        turn(event.screen_relative)
    elif event is InputEventMouseButton and event.pressed:
        match event.button_index:
            MOUSE_BUTTON_LEFT: key(KEY_SPACE)
            MOUSE_BUTTON_RIGHT: key(KEY_ESCAPE if album or help else KEY_C)
            MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
                var step:=1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.
                if album:
                    _inspect(step*.38)
                elif not help and not _post:
                    optics.magnify(.129*step*maxf(.1,event.factor))
    return true

func _inspect(delta: float) -> void:
    inspect=clampf(inspect+delta,1.,4.)
    if inspect==1.: pan=Vector2.ZERO

func _browse(step: int) -> void:
    roll.browse(step)
    pan=Vector2.ZERO
    inspect=1.
    message_time=.0

func _double_exposure() -> void:
    if not roll.current():
        _notice("Nimm erst ein Foto für die Doppelbelichtung auf.",2.2)
        return
    if optics.plate==roll.current() or (not album and optics.plate):
        optics.plate=null
        _notice("Doppelbelichtung aus")
    else:
        optics.plate=roll.current()
        _notice("Doppelbelichtung   ·   Foto %03d   ·   Y zum Lösen"%optics.plate.number,2.4)
    if album:
        album=false
        clean=false
    optics.stock(film,format,exposure)

func _album_key(k: Key) -> void:
    match k:
        KEY_A,KEY_LEFT: _browse(-1)
        KEY_D,KEY_RIGHT: _browse(1)
        KEY_F8: _notice(roll.export_current(),3.4)
        KEY_Y: _double_exposure()
        KEY_H: clean=not clean
        KEY_TAB,KEY_ESCAPE,KEY_BACKSPACE,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER:
            album=false
            clean=false
            message_time=.0

func key(k: Key) -> bool:
    if not active or k in [KEY_F3,KEY_F11]: return false
    _redraw()
    if help:
        help=false
        return true
    if album:
        _album_key(k)
        return true
    if k in [KEY_ESCAPE,KEY_BACKSPACE]:
        if _armed or _post:
            _cancel()
            _notice("Aufnahme abgebrochen")
        else: reset()
        return true
    if _post: return true
    if k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
        _shutter()
        return true
    if k==KEY_H:
        clean=not clean
        return true
    if _armed and (drive==2 or k not in [KEY_Q,KEY_E,KEY_X,KEY_L,KEY_G]): return true
    match k:
        KEY_TAB:
            if roll.current():
                album=true
                clean=false
                preview=.0
                _browse(0)
            else: _notice("Noch kein Foto    ·    Leertaste zum Auslösen")
        KEY_Y: _double_exposure()
        KEY_I,KEY_F1:
            clean=false
            help=true
        KEY_B:
            optics.stand()
            preview=.0
            _notice("Stativ   ·   Q für Bewegungen" if optics.tripod else "Wieder in der Hand")
        KEY_C:
            optics.flip()
            preview=.0
            message_time=.0
        KEY_Z:
            if optics.selfie and optics.couple.available():
                optics.couple.enabled=not optics.couple.enabled
                _notice("Zusammen" if optics.couple.enabled else "Einzelporträt",1.3)
        KEY_Q,KEY_E:
            if optics.selfie:
                if k==KEY_Q: posture=(posture+1)%Portrait.POSES.size()
                else: expression=(expression+1)%Portrait.EXPRESSIONS.size()
            else:
                optics.lift=clampf(optics.lift+(.26 if k==KEY_E else -.26),-1.30,.52)
                _notice("Kamerahöhe    %.2f m"%(game.player.avatar.height-.144+optics.lift))
        KEY_X:
            if optics.selfie: optics.position=(optics.position+1)%3
            else: optics.lift=.0
        KEY_L:
            if optics.selfie:
                optics.light=(optics.light+1)%Optics.LIGHT.size()
                _notice(Optics.LIGHT[optics.light])
        KEY_V:
            optics.depth=(optics.depth+1)%Optics.DEPTH.size()
            _notice("Schärfe    ·    "+Optics.DEPTH[optics.depth])
        KEY_F: film=(film+1)%Roll.STOCK.size()
        KEY_R: format=(format+1)%Roll.FORMATS.size()
        KEY_G: grid=not grid
        KEY_T:
            drive=(drive+1)%DRIVE.size()
            if drive==2: _notice("Drei Bilder in Folge    ·    Ein Streifen",2.4)
        KEY_PLUS,KEY_EQUAL,KEY_KP_ADD: exposure=mini(6,exposure+1)
        KEY_MINUS,KEY_KP_SUBTRACT: exposure=maxi(-6,exposure-1)
        KEY_0: exposure=0
    optics.stock(film,format,exposure)
    return true

func _shutter() -> void:
    if _armed: return
    if DisplayServer.get_name()=="headless":
        _notice("Aufnahmen brauchen eine Bildausgabe")
        return
    message_time=.0
    preview=.0
    _armed=true
    countdown=[.0,3.,.56][drive]
    if countdown>.0: _sound.cue(true)

func tick(dt: float,move: Vector2) -> void:
    if not active: return
    if game.screen!="play" or game.player.state!="foot" or game.player.avatar!=optics.actor or not game.player.global_position.is_equal_approx(_start):
        reset()
        return
    flash=maxf(.0,flash-dt)
    preview=maxf(.0,preview-dt)
    message_time=maxf(.0,message_time-dt)
    if _size!=get_viewport().get_visible_rect().size:
        _size=get_viewport().get_visible_rect().size
        optics.stock(film,format,exposure)
    if not album and not _post:
        if not help:
            optics.turn(Vector2(move.x*dt*1.49,0.),1.,false)
            optics.magnify(move.y*dt*1.34)
        var shot:=roll.strips.size()
        var pose:=posture
        var face:=expression
        if shot>0:
            pose=(posture+(1 if shot==1 else 4))%Portrait.POSES.size()
            face=(expression+(1 if shot==1 else 3))%Portrait.EXPRESSIONS.size()
        if _armed:
            var prev:=ceili(countdown)
            countdown=maxf(.0,countdown-dt)
            if drive==1 and countdown>.0 and ceili(countdown)<prev: _sound.cue(true)
        var distant:=optics.tripod
        optics.frame(dt,pose,face,format,_armed and countdown<.19)
        if distant and not optics.tripod: _notice("Zu eng fürs Stativ    ·    Selfie")
        if _armed and countdown<=.0:
            _expose()
    _redraw()

func _expose() -> void:
    # Disable the actual CanvasItem until the submitted frame is complete.
    # A cached HUD from the previous draw must never get into a negative.
    _post=true
    _hud_visible=game.hud.visible
    game.hud.visible=false
    var minutes:=int(game.city.weather.hours*60.)
    var hero:=_subject.capitalize() if optics.selfie else "Frankfurt"
    if optics.selfie:
        var other:=optics.couple.name_for_print(game.camera,Roll.gate(_size,format))
        if other!="": hero+=" & "+other
    _detail="%s   /   %s   /   %02d:%02d   /   %s"%[hero,game.nav.district,minutes/60,minutes%60,Roll.STOCK[film]]
    if optics.plate: _detail+="   /   Doppelbelichtung"
    RenderingServer.frame_post_draw.connect(_read_frame,CONNECT_ONE_SHOT)

func _restore_hud() -> void:
    if not _post: return
    _post=false
    if is_instance_valid(game.hud): game.hud.visible=_hud_visible

func _read_frame() -> void:
    if not active or not _post: return
    _restore_hud()
    var shot:=Roll.crop(get_viewport().get_texture().get_image(),format,drive==2)
    if shot==null:
        _armed=false
        roll.strips.clear()
        _notice("Aufnahme fehlgeschlagen")
        return
    _sound.cue()
    flash=.105
    if drive==2:
        roll.strips.append(shot)
        if roll.strips.size()<3:
            countdown=.83
            return
        shot=Roll.triptych(roll.strips)
        roll.strips.clear()
    _armed=false
    roll.develop(shot,_detail)
    if optics.plate:
        optics.plate=null
        optics.stock(film,format,exposure)
    preview=2.24
    _redraw()

func draw(d) -> void:
    if active and not _post: Finder.draw(d,self)
