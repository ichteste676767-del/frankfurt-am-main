extends Node3D
## The four live counters of the Empfang. Hbf drives visibility, time, use and
## input. This module never pauses the station or changes the player's state.
const Clerk=preload("res://hbf/verkauf/dienst.gd")
const Visit=preload("res://hbf/verkauf/runde.gd")
const Sound=preload("res://hbf/verkauf/klang.gd")
const Sheet=preload("res://hbf/verkauf/bon.gd")
const Parcel=preload("res://hbf/verkauf/pausentuete.gd")
const Finish=preload("res://hbf/verkauf/auflage.gd")
var game
var active:=false
var staff: Array[Clerk]=[]
var visit:=Visit.new()
var sheet:=Sheet.new()
var parcel:=Parcel.new()
var finish:=Finish.new()
var sound:=Sound.new()
var offer:=-1
var _spoken:=-1
var _rain:=.0
var _time:=.0
var _framed:=false
var _sleeping:=true
var _edge:=0.
var _compose:=.0
var _return:=.0
var _free_view:=Transform3D.IDENTITY
var _release:=Transform3D.IDENTITY
var _release_at:=Vector3.ZERO

func setup(owner_) -> void:
    if not staff.is_empty(): return
    game=owner_
    visit.setup(game)
    add_child(parcel)
    parcel.stow()
    add_child(finish)
    finish.prepare()
    for i in 4:
        var actor:=Clerk.new()
        add_child(actor)
        actor.open(i,visit,finish)
        staff.append(actor)

func _counter(p: Vector3) -> int:
    if absf(p.y)>.48 or absf(p.z)<9.31 or absf(p.z)>11.71: return -1
    var i:=(2 if p.x< -27. else 0)+(1 if p.z>.0 else 0)
    var dx:=absf(p.x-Clerk.PLACE[i].x)
    var dz:=11.59-absf(p.z)
    if dx>1.78 or dx*dx+dz*dz>4.78: return -1
    return i

func _eligible() -> bool:
    return game and game.screen=="play" and game.player.state=="foot" and not game.club.in_club

func use() -> bool:
    if active:
        reset()
        return true
    if not _eligible(): return false
    var i:=_counter(to_local(game.player.global_position))
    if i<0: return false
    active=true
    offer=i
    _return=.0
    _compose=.0
    var across:=staff[i].to_local(game.player.global_position).x
    _edge=1. if across<-.39 else (-1. if across>.21 else .0)
    game.prompt=""
    visit.enter(i,_rain)
    _notify()
    return true

func release_camera() -> void:
    if _return>.0 and _return<1.:
        game.camera.global_transform=_free_view
    _return=.0

func reset() -> void:
    offer=-1
    parcel.stow()
    _return=.0
    if not active: return
    active=false
    staff[visit.id].close()
    if _framed:
        game.camera.conversation(Vector3.INF)
        if _compose>.1:
            _return=1.
            _release=game.camera.global_transform
            _release_at=game.player.global_position
        _framed=false
    visit.leave()
    sound.stop()
    game.hud.queue_redraw()

func _notify() -> void:
    var clerk:=staff[visit.id]
    if _spoken!=visit.speech_id:
        _spoken=visit.speech_id
        clerk.cue()
    if visit.sound!="":
        clerk.respond(visit.sound)
        sound.play(self,clerk.to_global(Vector3(.0,1.22,.66)),visit.sound,game.volume,_time)
        visit.sound=""
    game.hud.queue_redraw()

func key(k: Key) -> bool:
    if not active: return false
    if k==KEY_E:
        var bye:=visit.post_hint()
        if bye=="": bye=Visit.Book.CLOSING[visit.id]
        reset()
        game.hud.notice(bye,2.4)
        return true
    if k in [KEY_ESCAPE,KEY_BACKSPACE]:
        sound.stop()
        if not visit.back():
            reset()
            return true
        _notify()
        return true
    if k in [KEY_C,KEY_V]:
        if k==KEY_C: game.camera.cycle()
        else: game.camera.eyes()
        return true
    var num:=-1
    if k>=KEY_0 and k<=KEY_9: num=k-KEY_0
    elif k>=KEY_KP_0 and k<=KEY_KP_9: num=k-KEY_KP_0
    var confirm:=k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
    var step:=0
    if k in [KEY_LEFT,KEY_UP,KEY_A,KEY_W]: step=-1
    if k in [KEY_RIGHT,KEY_DOWN,KEY_D,KEY_S]: step=1
    if visit.mode=="play":
        var g:=visit.challenge
        if visit.id==3 and step!=0:
            g.adjust_bid(step)
            visit.played()
        elif visit.id==2 and step!=0:
            g.cursor=wrapi(g.cursor+step,0,6)
            visit.sound="click"
        elif num>=0:
            visit.choose(num)
        elif confirm:
            visit.choose(0 if visit.id==2 else 1)
    else:
        if step!=0:
            visit.selected=wrapi(visit.selected+step,0,visit.rows.size())
            visit.sound="click"
        elif confirm or num>0:
            visit.choose(visit.selected+1 if confirm else num)
    _notify()
    return true

func _frame(dt: float,actor: Clerk) -> void:
    var at: Vector3=actor.global_position
    var toward: Vector3=at-game.player.global_position
    var yaw:=atan2(toward.x,toward.z)
    game.player.turn_to(yaw,dt,6.1)
    var cam=game.camera
    if game.optik.style!=0 and cam.movement_amount>.0:
        var turn:=1.-exp(-dt*6.4)
        var serving:=smoothstep(.0,.8,actor._serve)*(1.-smoothstep(3.2,3.98,actor._serve)) if actor.serving else .0
        cam.yaw=lerp_angle(cam.yaw,yaw-(.162 if cam.mode<2 else .0),turn)
        cam.pitch=lerpf(cam.pitch,-.136-.29*serving if cam.mode==2 else -.231+.101*serving,turn)
        if cam.mode<2:
            var right:=Vector3(sin(yaw),0,cos(yaw)).cross(Vector3.UP)
            var focus:=at+Vector3.UP*(1.453+(actor.height-1.72)*.32-.125*serving)+right*(.176+.048*serving)
            if serving>.001 and cam.fov<34.:
                cam.fov=lerpf(cam.fov,34.,serving*(1.-exp(-dt*12.)))
            cam.conversation(focus)
            if _edge!=.0:
                # The cake case and the till are real obstructions. If the
                # customer is to one side, look through the clear part of the
                # counter from the opposite shoulder. The feet stay put.
                _compose=minf(1.,_compose+dt*1.41)
                var weight:=smoothstep(.0,1.,_compose)
                var customer:=actor.to_local(game.player.global_position)
                var pos:=Vector3(.428 if _edge>0. else -.222,1.77-.1*serving,clampf(customer.z+.78,2.77,3.54))
                var aim:=Vector3(.026+.038*serving,1.334+(actor.height-1.72)*.32-.125*serving,.21)
                var view:=Transform3D(Basis.IDENTITY,actor.to_global(pos)).looking_at(actor.to_global(aim),Vector3.UP)
                var pose: Transform3D=cam.global_transform.interpolate_with(view,weight)
                if _edge<.0: pose.origin.y+=.23*sin(weight*PI)
                cam.global_transform=pose
            _framed=true
            return
    if _framed:
        _compose=.0
        cam.conversation(Vector3.INF)
        _framed=false

func tick(dt: float,local_player: Vector3,_daylight: float,rain: float) -> void:
    _rain=rain
    _time+=dt
    var p:=local_player
    var far:=p.x< -76. or p.x>23. or absf(p.z)>53. or p.y>11.8 or p.y< -1.
    if active and (not game or game.player.state!="foot" or absf(p.y)>.64 or p.distance_squared_to(Clerk.PLACE[visit.id])>22.1 or absf(p.z)>11.91):
        reset()
    if far:
        offer=-1
        if parcel.visible: parcel.stow()
        if not _sleeping:
            for actor in staff: actor.quality(3)
            _sleeping=true
        return
    _sleeping=false
    var eyes:=to_global(p+Vector3.UP*1.6)
    if game:
        visit.clock(game.city.weather.hours)
        eyes=game.player.avatar.eyes_world()
        if visit.carrying() and not active and p.x> -56. and p.x<.2 and absf(p.z)<17. and p.y<2.1 \
                and not (game.handy.active or game.handy.griff.visible or game.linse.active):
            parcel.carry(game,dt,finish)
        elif parcel.visible: parcel.stow()
        if active:
            game.prompt=""
            visit.advance(dt)
            if game.hide_hud and visit.mode=="play": game.hud.queue_redraw()
            if visit.speech_id!=_spoken or visit.sound!="": _notify()
            _frame(dt,staff[visit.id])
        else:
            if _return>.0:
                _return=maxf(.0,_return-dt*3.)
                var cam=game.camera
                if _release_at.distance_squared_to(game.player.global_position)>.76 or cam.mode>=2:
                    _return=.0
                else:
                    _free_view=cam.global_transform
                    cam.global_transform=_free_view.interpolate_with(_release,smoothstep(.0,1.,_return))
            offer=_counter(p) if _eligible() else -1
            if offer>=0:
                game.prompt=Visit.Book.PEOPLE[offer]+"  ·  "+("Päckchen abgeben" if visit.receiver==offer and visit.sender>=0 else Visit.Book.SHORT[offer])
    for actor in staff:
        actor.update(dt,eyes,p.distance_squared_to(actor.position),visit.id==actor.shop)
        finish.counter(actor)
    finish.show_contacts()

func draw(d) -> void:
    if active: sheet.draw(d,visit)
