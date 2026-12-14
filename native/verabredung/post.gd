extends Node3D
## Session-only mail and small, interruptible encounters on two real pavements.
## Keep navigation, walking, weather, speech and the player's camera in charge.
const Letters=preload("res://verabredung/briefe.gd")
const Guest=preload("res://verabredung/gast.gd")
const Theatre=preload("res://verabredung/koffer.gd")
const Swarm=preload("res://verabredung/schwarm.gd")
const Music=preload("res://verabredung/spieluhr.gd")
enum {WAIT,OPEN,PLAY,ANSWER,SKY,DANCE,MAIL,LEAVE}
const EXCHANGE:="Nummern tauschen"
const AUTO:=[1,0,1]
const FREE:=["","Grüßen","Nach dem Weg fragen"]
var game
var book:=Letters.new()
var actor: Guest
var stage: Theatre
var lights: Swarm
var music: Music
var phase:=WAIT
var time:=.0
var tune:=[]
var _echo:=[]
var _deliveries: Dictionary={}
var _memo:=""
var _listening:=.0
var _owner:=""
var _site:=-1
var _block: StaticBody3D
var _label:=""
var _index:=0
var _yaw_pitch:=Vector2.ZERO
var _shot:=false
var _mode:=0
var _own_pin:=-1
var _away:=.0
var _fill: OmniLight3D
var _exchange:=""
var _stamp:=-1
var _ground:=Vector3.ZERO
var _dir:=Vector3.ZERO
var _side:=Vector3.ZERO

func setup(app) -> void:
    game=app

func chats() -> Array:
    return book.chats()

func history(id: String) -> Array:
    return book.history(id)

func answers(id: String) -> Array:
    return book.answers(id)

func opened(id: String) -> void:
    book.opened(id)

func reply(id: String,index: int) -> void:
    if not book.threads.has(id) or index<0 or index>=book.answers(id).size(): return
    var change:=book.revision
    var old: String=book.threads[id].state
    book.reply(id,index)
    if book.threads[id].state=="delivery":
        _deliveries[id]=8.6
    if old=="recording":
        var play: bool=book.threads[id].playing
        _stop_memo()
        if play:
            _memo=id
            book.threads[id].playing=true
            _listening=.0
            music.restart()
        return
    if change!=book.revision: _stop_memo()
    if change==book.revision: return
    _clear_pin()
    if book.site()>=0 and game.jobs.active<0 and not game.nav.mark.is_finite() and game.nav.point(book.site()).distance_to(game.player.global_position)>20.:
        _own_pin=book.site()
        game.nav.choose(_own_pin)

func _stop_memo() -> void:
    if _memo=="": return
    book.threads[_memo].playing=false
    _memo=""
    music.restart()

func _letters(dt: float) -> void:
    if not _deliveries.is_empty() and book.guest=="" and not game.linse.active:
        for id: String in _deliveries.keys():
            _deliveries[id]-=dt
            if _deliveries[id]<=.0:
                book.deliver(id)
                _deliveries.erase(id)
    if _memo!="":
        if game.player.state!="foot" or _listening>=8.:
            _stop_memo()
            return
        _listening+=dt
        music.global_position=game.player.avatar.joint("RightHand")
        music.score(_listening,book.threads[_memo].notes)

func _clear_pin() -> void:
    if _own_pin>=0 and not game.nav.custom_pin and game.nav.mark==game.nav.point(_own_pin) and game.nav.title==game.nav.PLACES[_own_pin][0]:
        game.nav.set_pin(Vector3.INF,"")
    _own_pin=-1

func _exchange_id() -> String:
    var meet=game.encounter
    if not is_instance_valid(meet.speaking) or meet.pending>.0 or meet.remaining<=.0:
        return ""
    var id: String=meet._speaker
    if id=="" or book.threads.has(id) or meet.SECOND_LOOK.get(id,"")!=meet.answer:
        return ""
    var who=meet.speaking
    if not who.busy or who.down or who.is_queued_for_deletion() or who.robbed or who.global_position.distance_squared_to(game.player.global_position)>8.41:
        return ""
    return id

func _available() -> bool:
    return game.screen=="play" and game.player.state=="foot" and not game.fahren.active and not game.club.in_club and not game.lens_scope.engaged and not game.sprueche.active and game.ordnung.level()==0 and not game.nachtleben.active and not is_finite(game.player.view_yaw)

func _floor(at: Vector3) -> Vector3:
    var ray:=PhysicsRayQueryParameters3D.create(Vector3(at.x,.39,at.z),Vector3(at.x,-.24,at.z),1)
    var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
    return hit.position if not hit.is_empty() else Vector3(at.x,.0,at.z)

func _prepare() -> void:
    _owner=book.guest
    _site=book.site()
    _ground=game.nav.point(_site)
    var angle: float=game.nav.heading(_site)
    _dir=Vector3(sin(angle),0.,cos(angle))
    _side=_dir.cross(Vector3.UP)
    var t:=book.current()
    var to:=_floor(_ground+_dir*.64+_side*1.27)
    var step:=Vector3.ZERO
    if _site==Letters.CASE:
        stage=Theatre.new()
        add_child(stage)
        stage.global_position=_floor(_ground+_dir*7.45-_side*5.79)
        var face:=stage.global_position.direction_to(_ground)
        stage.rotation.y=atan2(face.x,face.z)
        stage.setup()
        stage.reset_physics_interpolation()
        to=_floor(stage.to_global(Vector3(-.84,.0,-.08)))
        _block=StaticBody3D.new()
        _block.collision_layer=4
        _block.collision_mask=0
        stage.add_child(_block)
        var stop:=CollisionShape3D.new()
        var box:=BoxShape3D.new()
        box.size=Vector3(.99,1.,.55)
        stop.shape=box
        stop.position.y=.5
        _block.add_child(stop)
    else:
        step=_side*1.39
        # The old bridge lamps leave faces almost black against the sunset.
        # Keep their warm bounce local to the two near actors.
        _fill=OmniLight3D.new()
        _fill.omni_range=3.76
        _fill.light_cull_mask=(1<<15)|(1<<10)|(1<<11)
        _fill.light_color=Color("ffcca2")
        _fill.light_energy=1.12
        add_child(_fill)
        _fill.global_position=_ground-_dir*1.04+_side*.43+Vector3.UP*2.15
    actor=Guest.new()
    add_child(actor)
    actor.setup(t,to,_ground,step)
    if not music:
        music=Music.new()
        add_child(music)
        music.setup(game.klang.mix.body)
    music.global_position=(stage.global_position if stage else to)+Vector3.UP*1.04
    _phase(WAIT if t.state not in ["between","friends","after","encore"] else MAIL)
    if not stage and phase==WAIT and game.player.global_position.distance_squared_to(to)<10.: _frame()
    _stamp=book.revision

func _phase(next: int) -> void:
    time=.0
    phase=next
    _index=0
    if music and next!=ANSWER: music.restart()

func _stop_dance() -> void:
    if game.player.social_lock>.0 and game.player._last_action=="dance" and game.player.avatar.clip=="dance":
        game.player.social_lock=.0

func _remove_world() -> void:
    if phase==DANCE: _stop_dance()
    if _label!="" and game.prompt==_label: game.prompt=""
    _label=""
    if _shot: game.camera.conversation(Vector3.INF)
    _shot=false
    if _fill:
        _fill.hide()
        _fill.queue_free()
        _fill=null
    if actor:
        actor.turn_off()
        actor.hide()
        actor.queue_free()
        actor=null
    if stage:
        _block.collision_layer=0
        _block=null
        stage.hide()
        stage.queue_free()
        stage=null
    if lights:
        lights.hide()
        lights.queue_free()
        lights=null
    _phase(WAIT)
    _owner=""
    _site=-1
    _away=.0
    tune.clear()

func reset() -> void:
    _stop_memo()
    _exchange=""
    _remove_world()

func _frame() -> void:
    _shot=not game.linse.active and game.camera.mode!=2 and game.camera.movement_amount>.0 and game.optik.style!=0
    var p: Vector3=game.player.global_position
    var direction:=Vector3(sin(game.camera.yaw),.0,cos(game.camera.yaw))
    var target:=stage.global_position if stage else actor.global_position
    if p.distance_squared_to(target)>14.44 or p.direction_to(target).dot(direction)<.06:
        _shot=false
    _mode=game.camera.mode
    _yaw_pitch=Vector2(game.camera.yaw,game.camera.pitch)

func _focus() -> void:
    if not _shot: return
    if game.linse.active:
        _shot=false
        return
    var c=game.camera
    if c.mode!=_mode or game.player.pace>.63 or _yaw_pitch.distance_squared_to(Vector2(c.yaw,c.pitch))>.0005:
        _shot=false
        return
    if phase==DANCE:
        c.conversation(Vector3.INF,actor.global_position)
    elif stage and phase in [OPEN,PLAY,ANSWER]:
        # Loosen the tight dialogue lens enough to keep the three keys,
        # the moving tram and the performer's expression in the same shot.
        var f:=Vector3(sin(c.yaw),.0,cos(c.yaw))
        var right:=f.cross(Vector3.UP)
        var p: Vector3=game.player.global_position
        var distance:=p.distance_to(stage.global_position)
        var eye:=p+Vector3.UP*1.526+right*.55-f*.73
        var aim:=stage.to_global(Vector3(-.257,1.232,.026))
        if (aim-p).dot(f)<.18 or distance<1.02:
            _shot=false
            return
        c.conversation(eye.lerp(aim,.764)+Vector3.UP*.135+right*.186)
    elif (phase==WAIT or phase==SKY or phase==MAIL) and time<2.1:
        c.conversation(actor.avatar.eyes_world())
    else: _shot=false

func _say(line: String,clip: String="talk2") -> void:
    actor.say(line,clip)
    if not game.funk.busy():
        game.hud.caption(book.current().name,line,clampf(.66+line.length()*.049,2.1,4.7))
    else: game.hud.notice(line,3.8)

func _start_show() -> void:
    var t:=book.current()
    _frame()
    _say(book.hello())
    match t.state:
        "case":
            tune.clear()
            _phase(OPEN)
        "sky":
            _phase(SKY)
            _echo.clear()
            if t.notes.is_empty(): t.notes=[0,2,1] if t.word==0 else [1,1,0]
            lights=Swarm.new()
            add_child(lights)
            var narrow: bool=game.camera._panorama
            lights.position=_ground+_dir*130.-_side*(23. if narrow else 36.)+Vector3.UP*(26. if narrow else 41.)
            lights.scale=Vector3.ONE*(1. if narrow else 1.31)
            lights.rotation.y=atan2(-_dir.x,-_dir.z)
            lights.setup(t.word,t.flirt)
            lights.reset_physics_interpolation()
        "dance":
            _phase(DANCE)
            game.player.play_event("dance",.29,.21)

func _press(n: int) -> void:
    music.strike(n)
    if stage: stage.press(n)
    if lights: lights.press(n)

func _record(n: int) -> void:
    if phase==OPEN: _phase(PLAY)
    tune.append(n)
    _press(n)
    if tune.size()==3:
        book.composed(tune)
        _phase(ANSWER)
        actor.gesture("nod",1.4,.74)

func _join() -> void:
    while tune.size()<3: tune.append(AUTO[tune.size()])
    book.composed(tune)
    _phase(ANSWER)
    actor.gesture("clap",2.5,.9)

func _finish_show() -> void:
    match phase:
        ANSWER: book.next_act()
        SKY:
            var secret: bool=lights.encore and time>=22.5
            lights.hide()
            lights.queue_free()
            lights=null
            book.outro(secret)
        DANCE:
            _stop_dance()
            book.danced()
    _phase(MAIL)
    _frame()
    actor.gesture("laugh" if book.current().flirt else "nod",2.1)

func _near() -> bool:
    var p: Vector3=game.player.global_position
    var target:=stage.global_position if stage else actor.global_position
    var d:=minf(target.distance_squared_to(p),actor.global_position.distance_squared_to(p))
    if d>9.6 or absf(target.y-p.y)>.62: return false
    if d<3.1 or phase!=WAIT: return true
    var toward:=Vector3(sin(game.camera.yaw),.0,cos(game.camera.yaw))
    return p.direction_to(target).dot(toward)>.32

func _offer() -> String:
    var who: String=book.current().name
    match phase:
        WAIT:
            if stage: return who+" · Koffer öffnen"
            return "Mit "+who+" tanzen" if book.current().state=="dance" else who+" · Lichtprobe"
        OPEN: return "Zusammen spielen"
        PLAY:
            var progress:=""
            for i in 3: progress+=str(tune[i]+1)+" " if i<tune.size() else "– "
            return "1–3   "+progress+"  ·   Duett"
        ANSWER: return "Lied beenden"
        SKY:
            if lights.encore: return "Zugabe   ·   Show beenden"
            if time>Swarm.LAST_CALL+2.2: return "Show beenden"
            return "Echo "+book.code(book.current())+"   ·   Show beenden"
        DANCE: return "Tanz beenden"
        MAIL: return who+" ansprechen"
    return ""

func use() -> bool:
    if game.handy.active or game.linse.active or not _available(): return false
    if not game.hide_hud and _exchange!="" and game.prompt==EXCHANGE and _exchange_id()==_exchange:
        if book.street(_exchange,game.encounter.speaking):
            _exchange=""
            game.prompt=""
            return true
    if not actor or _owner!=book.guest or book.revision!=_stamp or not _near() or _label=="" or game.prompt!=_label:
        return false
    match phase:
        WAIT: _start_show()
        OPEN,PLAY: _join()
        ANSWER,SKY,DANCE: _finish_show()
        MAIL:
            _say("Hast du meine Nachricht gesehen?","nod")
        _: return false
    _label=""
    return true

func key(k: Key) -> bool:
    if k<KEY_1 or k>KEY_3 or phase not in [OPEN,PLAY,SKY,DANCE] or game.handy.active or game.linse.active:
        return false
    if not actor or _owner!=book.guest or _stamp!=book.revision or not _available() or not _near() or game.hide_hud or _label=="" or game.prompt!=_label:
        return false
    var tone:=int(k-KEY_1)
    if phase==OPEN or phase==PLAY: _record(tone)
    else:
        _press(tone)
        if phase==SKY and not lights.encore and time<Swarm.LAST_CALL+2.2:
            _echo.append(tone)
            if _echo.size()>3: _echo.pop_front()
            if _echo==book.current().notes:
                lights.encore=true
                actor.gesture("clap",1.58,.81)
    return true

func _animate(dt: float,free: bool) -> void:
    time+=dt
    music.bake()
    var look:=Vector3.INF
    match phase:
        OPEN:
            if time<1.6: look=stage.to_global(Vector3(-.32,1.12,.31))
            if time>1.8:
                _phase(PLAY)
                _say("Gib mir drei Töne. Eins, zwei, drei auf den Tasten. Oder wir spielen zusammen.","nod")
        PLAY:
            if tune.is_empty() and _index<3 and time>.47*_index+1.9:
                _press(AUTO[_index])
                _index+=1
            look=stage.to_global(Vector3(0,1.,.23)) if time<3.8 or not tune.is_empty() else Vector3.INF
        ANSWER:
            var note:=music.score(time-.52,tune)
            if note>=0: stage.press(note)
            if time<3.1: look=stage.to_global(Vector3(.0,1.08,.12))
            if time>3.1 and _index==0:
                _index=1
                _say("Die Fahrkarte bitte aufheben. Das hier war erst die Hinfahrt.","laugh")
            if time>=6.8: _finish_show()
        SKY:
            if time>2.2:
                var t:=time-2.2
                var note:=music.score(t,book.current().notes) if t<18.7 or lights.encore else -1
                if note>=0: lights.press(note)
                lights.advance(dt,t)
                look=lights.global_position
                if t>2.91 and _index==0:
                    _index=1
                    if not lights.encore and _near():
                        _say("Spiel die drei Töne noch mal. "+book.code(book.current())+". Vielleicht erwischen wir die letzte Bahn.","nod")
                if lights.encore and t>18.91 and _index==1:
                    _index=2
                    actor.gesture("photo",3.42,.84)
                if t>=lights.duration(): _finish_show()
        DANCE:
            if not free or game.player._intent.length()>.12 or game.player.avatar.clip!="dance" or time>=12.9:
                _finish_show()
            else:
                var axis: Vector3=actor.global_position-game.player.global_position
                game.player.turn_to(atan2(axis.x,axis.z),dt,3.2)
                game.player.social_lock=.28
                if game.player.avatar.done: game.player.play_event("dance",.28,.19)
                music.score(time,book.current().notes)
        MAIL:
            if time>1.54 and _index==0:
                actor.gesture("text",2.64,.72)
                _index=1
        LEAVE:
            if time>1.81 and _index==0:
                _index=1
                if stage: actor.gesture("text",3.9,.26)
                else: actor.go_home()
            if stage: look=stage.to_global(Vector3(-.24,.92,.19))
            var seen: bool=game.camera.is_position_in_frustum(actor.global_position+Vector3.UP*.94)
            var moving_on: bool=book.guest!="" and book.guest!=_owner
            if moving_on or (time>2.65 and not seen) or (not stage and time>13.7):
                _remove_world()
                return
    if _fill and phase==SKY:
        _fill.light_color=Color("ffcca2").lerp(Color("94dcff"),.33+.31*sin(time*1.88))
        _fill.light_energy=.94+lights._throb*.52
    if stage:
        stage.advance(dt,phase in [OPEN,PLAY,ANSWER,MAIL])
        actor.avatar.lid(stage.handle(),stage.reach() if phase!=WAIT else .0)
    actor.advance(dt,game,look,phase==DANCE,phase==WAIT)
    if free: _focus()

func tick(dt: float) -> void:
    if not _deliveries.is_empty() or _memo!="": _letters(dt)
    var meet=game.encounter
    _exchange=""
    if is_instance_valid(meet.speaking) and game.prompt=="" and not game.hide_hud and not game.linse.active and not game.handy.active and _available():
        _exchange=_exchange_id()
        if _exchange!="": game.prompt=EXCHANGE
    if book.guest=="" and not actor: return
    if actor and phase!=LEAVE:
        if _owner!=book.guest or _site!=book.site():
            if phase==DANCE: _stop_dance()
            if lights:
                lights.hide()
                lights.queue_free()
                lights=null
            _phase(LEAVE)
            actor.gesture("wave",2.2,.69)
            _shot=false
            _label=""
        elif _stamp!=book.revision:
            _stamp=book.revision
            _phase(WAIT)
    if not actor:
        var anchor: Vector3=game.nav.point(book.site())
        if anchor.distance_squared_to(game.player.global_position)>26.*26. or not _available(): return
        _prepare()
    var free:=_available() and not is_instance_valid(meet.speaking)
    var d:=actor.global_position.distance_to(game.player.global_position)
    if d>34.:
        _remove_world()
        return
    if phase!=LEAVE and (not free or d>5.):
        _away+=dt
        if _away>1.1 and phase in [OPEN,PLAY,ANSWER,SKY]:
            if lights:
                lights.hide()
                lights.queue_free()
                lights=null
            _shot=false
            tune.clear()
            _phase(WAIT)
    else: _away=.0
    _animate(dt,free)
    _label=""
    if actor and phase!=LEAVE and free and not game.linse.active and _near() and game.prompt in FREE:
        _label=_offer()
        game.prompt=_label
