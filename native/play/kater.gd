extends Node3D
## Bembel can be found with or without the notice. This story belongs to
## the people on one street and never replaces an active route or job.
const Cat=preload("res://tier/bembel.gd")
const Home=preload("res://play/kater_heimat.gd")
const Pose=preload("res://play/kraulen.gd")
const Track=preload("res://play/katerpfad.gd")
const Sound=preload("res://play/katzenstimme.gd")
const Photo=preload("res://play/katerbild.gd")
enum Story { STRAY, LOOKING, FOLLOW, HOME }
const COLUMN:=Vector2(14.357,-3.154)
const POSTER:=Vector2(14.03,-2.62)
const PATROL:=[Vector2(31.3,6.65),Vector2(34.85,7.23),Vector2(36.42,8.94),
    Vector2(32.68,6.89),Vector2(29.35,6.17),Vector2(29.95,8.94)]
const RETURN:=[Home.REST,Vector2(8.35,12.99),Vector2(7.5,13.43),Vector2(9.26,12.75)]
const NEAR:=Vector3(-747.,0.,99.)
const NOSE:=Vector3.UP*.28
var game
var cat:=Cat.new()
var studio:=Home.new()
var photo:=Photo.new()
var sound:=Sound.new()
var pose:=Pose.new()
var walk:=Track.new()
var story:=Story.STRAY
var hint:=false
var active:=false
var elapsed:=.0
var places: Node3D
var option:=""
var _goal:=Vector2.INF
var _speed:=.0
var _nap:=4.3
var _visit:=0
var _alert:=.0
var _hide:=.0
var _call:=.0
var _away:=.0
var _linger:=.0
var _speech:=.0
var _frame:=.0
var _page:=""
var _saved:=""
var _here:=false
var _voice:=.0
var _cuddle:=Vector2.ZERO
var _position:=Vector3.ZERO
var _look:=.0
var _greet:=false
var _reward:=false
var _wanted:=false
var _player_yaw:=.0
var _cat_yaw:=.0
var _interrupt:=false
var _settle:=.0
var _where:=Vector2.INF
var _press:=.0
var _observed:=false

func setup(app) -> void:
    game=app
    places=game.city.sectors.kaiserstrasse
    global_transform=places.global_transform
    add_child(studio)
    studio.setup()
    photo.setup(self)
    add_child(cat)
    cat.name="Bembel"
    cat.position=_v3(PATROL[0])
    cat.rotation.y=-2.78
    cat.visible=false
    sound.setup(app.klang.mix)
    app.markt.hint=tip
    app.markt.hint_asked.connect(_asked)
    app.departing.connect(leave)

static func _v2(v: Vector3) -> Vector2:
    return Vector2(v.x,v.z)

static func _v3(v: Vector2) -> Vector3:
    return Vector3(v.x,.004,v.y)

func _ready_to_meet() -> bool:
    var player=game.player
    return player.state=="foot" and game.screen=="play" and not game.club.in_club and not game.lens_scope.engaged and not game.kaiser.active and not game.gleis.active and not game.markt.active and not game.sprueche.active and not game.nachtleben.active and not is_instance_valid(game.encounter.speaking) and game.ordnung.level()==0 and game.streit.selected==game.streit.HANDS

func speaker() -> Node3D:
    if not _here or active or studio._talk<=.0 or not _ready_to_meet():
        return null
    if studio.nadja.global_position.distance_squared_to(game.player.global_position)>9.:
        return null
    return studio.nadja

func _message(text: String) -> void:
    if _page==text: return
    _page=text
    game.hud.side_hint("Bembel" if text!="" else "",text)

func _instructions(p: Vector2) -> void:
    if story==Story.STRAY or story==Story.HOME or game.player.state!="foot" or game.kaiser.active or game.markt.active or active or _hide>0.:
        _message("")
    elif story==Story.LOOKING:
        if p.distance_to(_v2(cat.position))<5.3:
            _message("Geh langsam in seine Nähe.")
        elif hint:
            _message("Sieh bei den Fässern unterm Schirm nach.")
        else:
            _message("Frag am Obststand oder bei Rita nach.")
    elif _v2(cat.position).distance_to(p)>5.5:
        _message("Warte kurz, bis er aufgeholt hat.")
    elif p.distance_to(Home.DOOR)<3.15:
        _message("Sprich mit Nadja vor dem Fotoladen.")
    else:
        _message("Bring ihn zu Foto am Bahnhof zurück.")

func _start() -> void:
    if story==Story.STRAY:
        story=Story.LOOKING
        _alert=1.6
        _call=.7
    _hide=.0

func tip(site: String) -> String:
    if story==Story.HOME:
        return "Du hast den Schwarzen heimgebracht? Jetzt fehlt bloß noch meine Wurst." if site=="rita" else "Nadja hat schon wieder drei Rollen Film verknipst. Alles der Kater."
    if story==Story.FOLLOW:
        return "Der folgt dir ja! Geh mit ihm zur Fotografin. Vorne, die gelbe Tür." if site=="rita" else "Richtung Bahnhof, links zum Fotoladen. Nadja wartet schon."
    return "Er hat eine Rindswurst geklaut. Dann ist er zu den Apfelweinfässern getürmt." if site=="rita" else "Schwarz getigert? Da unterm Sonnenschirm bei den Fässern hat was gemauzt."

func _asked(_site: String) -> void:
    _start()
    hint=true
    _call=.64

func reset_pose() -> void:
    if not active: return
    active=false
    var player=game.player
    if player.state=="foot":
        player.social_lock=.0
        player.avatar.look_pitch=.0
        player.avatar.look_yaw=.0
        player.avatar.position=Vector3.ZERO
        player.avatar.attention=Vector3.INF
    _settle=.76

func leave() -> void:
    reset_pose()
    _settle=.0
    _press=.0
    if not _here: return
    _message("")
    option=""
    cat.visible=false
    studio.away()
    photo.lifetime=.0
    sound.silence()
    _here=false

func _choice(p: Vector2) -> String:
    if active or _press>.0 or not _ready_to_meet(): return ""
    var distance:=p.distance_to(_v2(cat.position))
    var home:=p.distance_to(Home.DOOR)
    var gaze: Vector3=global_basis.inverse()*(-game.camera.global_basis.z)
    var eyes:=_v2(gaze).normalized()
    if home<2.1 and story==Story.FOLLOW and _v2(cat.position).distance_to(Home.DOOR)<4.:
        return "Nadja den Ausreißer bringen"
    if distance<1.95 and _away<=.0 and _settle<=.0 and walk.clear(p,_v2(cat.position)):
        if distance<1.16 or eyes.dot((_v2(cat.position)-p).normalized())>-.31:
            return "Bembel streicheln"
    if home<1.97 and eyes.dot((Home.DOOR-p).normalized())>-.26:
        if story==Story.HOME: return "Nadja besuchen"
        return "Mit Nadja reden"
    var d:=p.distance_to(COLUMN)
    if d<2.45 and p.distance_to(POSTER)<d and eyes.dot((COLUMN-p).normalized())>-.16:
        return "Ein Dankeschön lesen" if story==Story.HOME else "Aushang lesen · Kater vermisst"
    if p.distance_to(Home.SHOWCASE)<2.06 and eyes.y>.21:
        return "Abzug ansehen" if story==Story.HOME and photo.photo else "Kater im Schaufenster ansehen"
    return ""

func use() -> bool:
    if active: return true
    if not _here: return false
    var p:=_v2(to_local(game.player.global_position))
    var what:=_choice(p)
    if what=="": return false
    _press=.26
    match what:
        "Bembel streicheln":
            _stroking(p)
        "Nadja den Ausreißer bringen":
            _reunion()
        "Nadja besuchen":
            studio.speak(game,"Er pennt auf den Abzügen. Die Bilder von euch hängen jetzt im Fenster.","laugh")
            photo.present()
        "Ein Dankeschön lesen":
            game.hud.caption("Am Aushang","Bembel ist wieder da! Danke an die ganze Kaiserstraße.  – Nadja",4.)
            photo.present()
        "Abzug ansehen":
            photo.present()
        "Mit Nadja reden":
            _start()
            studio.speak(game,"Bembel ist weg. Der mit dem rosa Näschen. Wenn du dich hinhockst, kommt er mit.","talk")
        "Kater im Schaufenster ansehen":
            _start()
            game.hud.caption("Foto am Bahnhof","Bembel. Seit gestern weg. Im Sommer liegt er immer da, wo’s nach Äpplern riecht.",4.5)
            hint=true
        _:
            _start()
            game.hud.caption("Kater vermisst","Hört auf Bembel. Schwarz getigert, goldene Augen. Bitte bei Nadja im Fotoladen melden.",5.)
    return true

func _reunion() -> void:
    if story!=Story.FOLLOW: return
    story=Story.HOME
    _message("")
    _goal=Home.REST
    _visit=0
    _nap=.0
    walk.reset()
    _alert=5.1
    studio.found()
    studio.speak(game,"Bembel! Ich hab die halbe Nacht gesucht. Hier, für dich. Und ein Abzug geht ins Fenster.","laugh",5.2)
    if not _reward:
        _reward=true
        game.earn(3500,"Wieder da")
    photo.hang()
    photo.present()
    sound.call_out(cat.head_position(),1.1,true)

func _stroking(p: Vector2) -> void:
    var human=game.player
    if _speed>2.65 or human.pace>3.64 or not human.is_on_floor():
        _alert=2.61
        game.hud.notice("Geh langsam auf ihn zu.",1.8)
        return
    var offset:=_v2(cat.position)-p
    var toward: float=atan2(offset.x,offset.y) if offset.length()>.126 else human.yaw-global_rotation.y
    var angle:=toward-atan2(Pose.CAT_OFFSET.x,Pose.CAT_OFFSET.z)
    var found:=false
    for extra: float in [.0,.43,-.43,.88,-.88,1.26,-1.26,1.8,-1.8,2.4,-2.4,PI]:
        var at:=p+_v2(Basis(Vector3.UP,angle+extra)*Pose.CAT_OFFSET)
        if walk.room_for(at,.05) and walk.clear(_v2(cat.position),at):
            _player_yaw=angle+extra+global_rotation.y
            _cat_yaw=angle+extra+Pose.CAT_YAW
            _cuddle=at
            found=true
            break
    if not found:
        game.hud.notice("Tritt einen Schritt zur Seite.",1.6)
        return
    active=true
    _interrupt=false
    elapsed=.0
    _position=human.global_position
    human.social_lock=Pose.DURATION+.2
    human.avatar.play("stand",.21,.95)
    human.avatar.attention=Vector3.INF
    _nap=.0
    _speed=.0
    _where=_v2(cat.position)
    _look=cat.rotation.y
    photo.begin(game,_player_yaw)
    sound.call_out(cat.head_position(),offset.length(),true)

func _stroke(dt: float,move: Vector2) -> void:
    var human=game.player
    if not _ready_to_meet() or _position.distance_to(human.global_position)>.366:
        reset_pose()
        return
    if move.length()>.38 and elapsed>.33 and elapsed<3.76:
        if elapsed<.7:
            reset_pose()
            return
        _interrupt=true
        elapsed=maxf(elapsed,3.76)
    elapsed+=dt
    human.yaw=lerp_angle(human.yaw,_player_yaw,1.-exp(-dt*9.3))
    human.avatar.rotation.y=human.yaw
    human.social_lock=maxf(.02,Pose.DURATION-elapsed)
    var t:=smoothstep(.0,.926,elapsed)
    var previous:=_v2(cat.position)
    cat.position=_v3(_where.lerp(_cuddle,t))
    cat.rotation.y=lerp_angle(_look,_cat_yaw,smoothstep(.04,1.031,elapsed))
    var pace:=previous.distance_to(_v2(cat.position))/maxf(.001,dt)
    var mood:="alert" if elapsed<1.04 else ("pet" if elapsed<3.8 else "happy")
    cat.step(dt,pace,mood,human.global_position+Vector3.UP*.986)
    pose.apply(human,cat,elapsed)
    photo.update(game,elapsed,Pose.DURATION,dt)
    sound.tick(dt,cat.head_position(),smoothstep(1.05,1.56,elapsed)*(1.-smoothstep(3.82,4.76,elapsed)))
    if not _interrupt and elapsed>3.22 and story<Story.FOLLOW:
        story=Story.FOLLOW
        _alert=5.
        _call=2.39
        game.hud.caption("Bembel","Er kommt mit. Vor dem gelben Fotoladen wartet Nadja.",3.75)
    if elapsed>=Pose.DURATION:
        reset_pose()
        if story==Story.HOME:
            photo.hang()
            _nap=4.2
        _goal=Vector2.INF
        walk.reset()

func _choose_goal(p: Vector2,dt: float) -> void:
    var at:=_v2(cat.position)
    var distance:=at.distance_to(p)
    if _away>.0: return
    if (game.player.pace>4.47 or game.player.state=="drive") and distance<2.1 and _settle<=.0:
        var aside:=at+(at-p).normalized()*3.32
        if walk.room_for(aside):
            _away=1.28
            _goal=aside
            _nap=.0
            return
    if story==Story.FOLLOW:
        if distance>2.29:
            var goal:=p+(at-p).normalized()*1.08
            if goal.x<4.2 or goal.x>45.6 or goal.y<-6.8 or goal.y>14.1:
                _linger+=dt
                if _linger>4.:
                    _goal=PATROL[0]
                    story=Story.LOOKING
                    _call=2.
                    hint=true
                    _linger=.0
                return
            _linger=.0
            _goal=goal
        elif distance<1.24:
            _goal=Vector2.INF
        return
    if story==Story.HOME and distance<3.5 and _v2(cat.position).distance_to(Home.REST)<4.:
        _goal=Vector2.INF
        _nap=3.1
        return
    if distance<3.6 and game.player.state=="foot":
        _alert=1.84
        _goal=Vector2.INF
        _nap=2.7
        return
    _nap=maxf(.0,_nap-dt)
    if _goal.is_finite() and at.distance_to(_goal)<.149:
        _goal=Vector2.INF
        _nap=5.7+(_visit%3)*1.3
    if not _goal.is_finite() and _nap<=.0:
        _visit+=1
        _goal=RETURN[_visit%RETURN.size()] if story==Story.HOME else PATROL[_visit%PATROL.size()]

func _roam(dt: float,p: Vector2,d: float) -> void:
    _choose_goal(p,dt)
    var at:=_v2(cat.position)
    var target:=walk.next(at,_goal,dt)
    var offset:=target-at
    var travel:=offset.length()
    var facing:=offset
    var speed:=.0
    var attention:=(_alert>.0 and d<8.) or d<3.2
    if travel>.025:
        speed=1. if story!=Story.HOME else .82
        if story==Story.FOLLOW:
            speed=clampf(.66+d*.516,.76,3.53)
        if _away>.0: speed=3.95
        if _goal.is_finite():
            speed=minf(speed,2.8*_goal.distance_to(at))
    elif attention:
        facing=p-at
    elif story==Story.HOME:
        facing=Home.DOOR-at
    if facing.length()>.01:
        var angle:=wrapf(atan2(facing.x,facing.y)-cat.rotation.y,-PI,PI)
        cat.rotation.y+=clampf(angle,-dt*5.2,dt*5.2)
        speed*=1.-smoothstep(.36,1.6,absf(angle))
    _speed=move_toward(_speed,speed,dt*(6.4 if speed>_speed else 9.3))
    var step:=minf(_speed*dt,travel)
    if step>.0001:
        var after:=at+offset*(step/travel)
        if walk.room_for(after,-.011):
            cat.position=_v3(after)
        else:
            _speed=.0
            walk.reset()
            _goal=Vector2.INF
    var mood:="alert" if attention else ("sit" if _nap>2.3 else "sniff")
    if _away>.0: mood="scared"
    elif story>=Story.FOLLOW and attention: mood="happy"
    var focus:=Vector3.INF
    if attention: focus=game.player.global_position+Vector3.UP*1.15
    elif story==Story.HOME and not _goal.is_finite(): focus=studio.nadja.global_position+Vector3.UP
    cat.step(dt,step/maxf(dt,.001),mood,focus)
    sound.tick(dt,cat.head_position(),.0)
    _call-=dt
    if _call<=.0 and d<19. and (story==Story.LOOKING or d<6.4):
        sound.call_out(cat.head_position(),d,d<6.4)
        _call=8.21+fposmod(_frame*.419,6.1)

func tick(dt: float,move: Vector2) -> void:
    var world: Vector3=game.player.global_position
    if world.distance_squared_to(NEAR)>65.*65.:
        if _here: leave()
        return
    var p:=_v2(to_local(world))
    if not walk.valid:
        walk.setup(places,Home.DOOR)
    if not _here:
        cat.visible=true
        _here=true
        _call=3.25
    _frame+=dt
    _press=maxf(.0,_press-dt)
    _alert=maxf(.0,_alert-dt)
    _away=maxf(.0,_away-dt)
    _settle=maxf(.0,_settle-dt)
    _hide=maxf(.0,_hide-dt)
    var d:=_v2(cat.position).distance_to(p)
    cat.wetness=move_toward(cat.wetness,game.city.weather.rain,dt*.26)
    if active:
        _stroke(dt,move)
    else:
        _roam(dt,p,d)
    studio.tick(game,dt,cat,active and d<3.)
    photo.tick(dt)
    option=_choice(p)
    if option!="": game.prompt=option
    elif active: game.prompt=""
    _instructions(p)

func draw(d) -> void:
    if _here and game.screen=="play":
        photo.draw(d)
