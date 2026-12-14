extends Node3D
## Wagen 69 belongs to the traffic fleet. Doors, wheels, the player's
## skeleton, collisions, gearbox and parking all run through fahren.
const Wagen=preload("res://verkehr/wagen.gd")
const Book=preload("res://taxi/funkbuch.gd")
const Meter=preload("res://taxi/uhr.gd")
const Guest=preload("res://taxi/fahrgast.gd")
const STAND:=Vector3(-796.70,.0,137.60)
const YAW:=.485
const START:=Vector3(-794.95,.185,135.66)
const HEADING:=-.66
enum {PARKED,FREE,PICKUP,BOARD,RIDE,EXIT,PAID}
var game
var car: Wagen
var state:=PARKED
var shift:=preload("res://taxi/schicht.gd").new()
var guest:=Guest.new()
var rendezvous:=preload("res://taxi/ankunft.gd").new()
var view:=preload("res://taxi/blick.gd").new()
var board:=preload("res://taxi/anzeige.gd").new()
var radio:=preload("res://taxi/kanal.gd").new()
var meter: Meter
var offers: Array[int]=[]
var order:=-1
var target:=-1
var answer:=0
var saying:=""
var line_time:=.0
var asking:=false
var warning:=""
var warn_time:=.0
var clock:=.0
var cancel:=.0
var door_wait:=.0
var _driver:=false
var _queued:=.0
var _caller:=-1
var _last_pin:=Vector3.INF
var _pin_name:=""
var _prior_pin:=Vector3.INF
var _prior_name:=""
var _prior_custom:=false
var _leased:=false
var _arrived_pin:=false
var _guide:=true
var _standby:=.0
var _offered_at:=Vector3.INF
var _question:=false
var _echo:=false
var _last_horn:=-10.
var _fare_pos:=Vector3.INF
var _origin:=Vector3.INF

func setup(app) -> void:
    game=app
    var fleet=game.verkehr.fleet
    car=Wagen.new(game.verkehr.cars.size(),"taxi",fleet.models.taxi.meta)
    car.paint=Color("f1debb")
    car.plate=69%fleet.registrations.size()
    car.registration=fleet.registrations[car.plate]
    car.place(STAND,YAW)
    car.original_parking=car.pose
    game.verkehr.cars.append(car)
    add_child(guest)
    add_child(rendezvous)
    add_child(view)
    add_child(radio)
    radio.game=game

func arrive() -> void:
    if car.controlled: return
    # Reuse the same handle. A car parked by the player may now occupy
    # the usual bay. Keep a safe distance from its doors when recalling.
    var slot:=STAND
    for offset: float in [.0,5.9,-5.9,11.8,-11.8]:
        var at:=STAND+Basis(Vector3.UP,YAW).z*offset
        var clear:=true
        for other in game.verkehr.nearby(at,5.35):
            if other!=car:
                clear=false
                break
        if clear:
            slot=at
            break
    car.place(slot,YAW)
    game.verkehr.tick(.0)
    if slot!=STAND:
        game.hud.notice("Wagen 69 steht gleich nebenan.",2.2)
    _standby=.0

func _at_rank() -> bool:
    return car.position.distance_squared_to(STAND)<18.*18.

func local_fare() -> bool:
    # Immediate handovers belong at a rank or the place we just served.
    # A red light in the middle of town shouldn't spawn a new pedestrian.
    return _at_rank() or (shift.last>=0 and car.position.distance_squared_to(Book.point(shift.last))<22.*22.)

func _seated() -> bool:
    return game.fahren.car==car and game.fahren._stage==game.fahren.DRIVE

func _enabled() -> bool:
    return game.jobs.active<0 and game.ordnung.level()==0 and not game.club.in_club

func _foot() -> bool:
    return not game.fahren.active and game.player.state=="foot" and not game.club.in_club and not game.lens_scope.engaged

func _near() -> bool:
    return _foot() and game.player.global_position.distance_squared_to(car.position)<3.35*3.35

func use() -> bool:
    if _foot() and game.fahren._candidate==car and game.prompt=="":
        game.fahren.use()
        return true
    return false

func key(k: Key) -> bool:
    if not game or game.screen!="play": return false
    # A fast F between warp and floor contact should still open the door.
    if k==KEY_F and _near() and _at_rank() and (not game.player.is_on_floor() or game.player.global_position.y>car.position.y+.045):
        _queued=.55
        return true
    if game.fahren.car!=car: return false
    if k==KEY_G and not _seated():
        if game.fahren._stage!=game.fahren.EXIT: _caller=0
        return true
    if not _seated() or not _enabled(): return false
    if state in [FREE,PAID] and absf(car.speed)<.28 and shift.page(k): return true
    match k:
        KEY_G:
            if state in [FREE,PAID,PARKED]:
                _caller=0
            elif state in [PICKUP,BOARD,RIDE]:
                if cancel>.0:
                    _abort("Fahrt storniert · keine Zahlung")
                else:
                    cancel=2.8
            return true
        KEY_1,KEY_2,KEY_3:
            var which:=int(k-KEY_1)
            if which==2 and (state not in [FREE,PAID] or offers.size()<3): return false
            if state in [FREE,PAID,PARKED]:
                _caller=which
                return true
            if state==RIDE and meter.bet.state==meter.bet.OFFER:
                meter.bet.answer(which==0)
                if which==0: radio.cue("fahrt")
                else: _say("Alles klar. Dann genieß ich einfach die Aussicht.",3.)
                return true
            if state==RIDE and asking:
                answer=which+1
                asking=false
                _say(branch()[1],5.9)
                radio.cue("fahrt")
                return true
        KEY_I:
            if state in [RIDE,PICKUP,BOARD]:
                _guide=not _owns()
                if _guide:
                    _guide_to(target)
                else:
                    game.nav.set_pin(Vector3.INF,"")
                _warn("Navi an" if _guide else "Navi aus · I zurück zur Fahrt",1.85)
                return true
        KEY_V:
            view.cabin=not view.cabin
            view.glance=.0
            return true
        KEY_C:
            if state in [RIDE,BOARD,EXIT]:
                view.glance=2.25 if view.glance<=.0 else .0
                return true
    return false

func _owns() -> bool:
    return _leased and game.nav.mark==_last_pin and game.nav.title==_pin_name

func _guide_to(id: int) -> void:
    if not _leased:
        _leased=true
        _prior_pin=game.nav.mark
        _prior_name=game.nav.title
        _prior_custom=game.nav.custom_pin
    _arrived_pin=false
    _last_pin=Book.point(id)
    _pin_name=Book.FARES[id].to
    game.nav.set_pin(_last_pin,_pin_name,false)
    game.nav.drive.update(.0,car,_last_pin)

func _release() -> void:
    if _owns() or (_leased and (_arrived_pin or not _guide) and not game.nav.mark.is_finite()):
        game.nav.set_pin(_prior_pin,_prior_name,_prior_custom)
    _leased=false
    _arrived_pin=false
    _last_pin=Vector3.INF
    _guide=true

func _step_to(next: int) -> void:
    state=next
    clock=.0
    cancel=.0
    door_wait=.0
    warn_time=.0

func _warn(copy: String,duration:=2.5) -> void:
    warning=copy
    warn_time=duration

func _say(copy: String,duration:=4.8) -> void:
    saying=copy
    line_time=maxf(duration,copy.length()*.053)

func branch() -> Array:
    var card: Dictionary=Book.FARES[order]
    return card.a if answer==1 else card.b

func _free() -> void:
    if state in [BOARD,RIDE,EXIT]: car.set_door(true,.0)
    guest.clear()
    rendezvous.clear()
    _release()
    meter=null
    order=-1
    target=-1
    answer=0
    _question=false
    _echo=false
    asking=false
    saying=""
    line_time=.0
    _caller=-1
    _fare_pos=Vector3.INF
    offers.clear()
    _offered_at=Vector3.INF
    _standby=.0
    _step_to(FREE if _driver else PARKED)

func reset() -> void:
    shift.spread=-1
    _driver=false
    _queued=.0
    _free()
    radio.stop()
    view.leave(game)

func _abort(message: String) -> void:
    _free()
    radio.cue("aus")
    game.hud.notice(message,2.4)

func _offer() -> void:
    offers=shift.offers(car,_at_rank())
    _offered_at=car.position
    if _driver and not offers.is_empty() and absf(car.speed)<.5: radio.cue("ruf")

func _stage_street(dt: float) -> void:
    if offers.is_empty() or car.position.distance_to(_offered_at)>103.:
        _offer()
    if offers.is_empty(): return
    if guest.actor and guest.feet.distance_squared_to(car.position)>8.*8.:
        guest.clear()
    if local_fare() and absf(car.speed)<.23 and not guest.actor and _standby<=.0:
        _standby=1.
        var wait:=guest.wait_at(car)
        if wait.is_finite(): guest.cast_for(offers[0],wait,car.position+Vector3.UP*1.25)
    if guest.actor: guest.waiting(dt,car.position+Vector3.UP*1.25,game.city.weather.rain)

func _call(choice: int) -> void:
    _caller=-1
    if offers.size()<2 or choice>=offers.size():
        _warn("Hier kein Ruf · zurück ins Zentrum")
        return
    order=offers[choice]
    var callback:=order>=Book.PUBLIC
    if callback or not local_fare() or absf(car.speed)>.38 or (choice==1 and not _at_rank()):
        var stop: int=Book.FARES[order]["from"] if callback else shift.pickup(car.position,car.forward,order)
        if stop<0:
            _warn("Zum Einsteigen bitte anhalten")
            return
        target=stop
        guest.clear()
        _step_to(PICKUP)
        _guide_to(target)
        radio.cue("ruf")
    else:
        _board()

func _board() -> void:
    var land:=guest.landing(car)
    if not land.is_finite():
        _warn("Rechte Tür blockiert · etwas vorziehen")
        return
    if guest.id!=order:
        guest.clear()
        var wait:=guest.wait_at(car)
        guest.cast_for(order,wait if wait.is_finite() else land,car.position+Vector3.UP*1.25)
    if not guest.approach(car,land):
        _warn("Näher ran · Beifahrertür zum Gast",1.3)
        return
    guest.enter(car,land)
    _origin=car.position
    var routed: bool=not _leased or _owns() or (_arrived_pin and _guide and not game.nav.mark.is_finite())
    _step_to(BOARD)
    target=order
    if routed: _guide_to(target)
    radio.cue("fahrt")

func _pickup(dt: float) -> void:
    var at:=Book.point(target)
    var gap:=car.position.distance_to(at)
    if gap<62. and not guest.actor and _standby<=.0:
        _standby=1.
        var side: Transform3D=game.nav.drive.curb(at)
        if side.origin.is_finite():
            for width: float in [5.65,4.2,3.58,2.8]:
                var step:=guest.ground(at-side.basis.x*width)
                if step.is_finite() and guest.open_space(step,side.basis,Vector3(.74,1.56,.74)):
                    guest.cast_for(order,step,at+Vector3.UP*1.3)
                    break
    elif gap>96. and guest.actor: guest.clear()
    if guest.actor: guest.waiting(dt,car.position+Vector3.UP*1.2,game.city.weather.rain)
    if gap<Meter.MAX_STOP and absf(car.speed)<.28:
        door_wait+=dt
        if door_wait>.52 and warn_time<=.0: _board()
    else: door_wait=.0

func _start_meter() -> void:
    meter=Meter.new()
    var gap:=car.position.distance_to(Book.point(order))
    var estimate:=gap*1.34
    if _owns() and game.nav.drive.metres_left>gap*.85:
        estimate=game.nav.drive.metres_left
    meter.begin(order,car.position,estimate)
    var card: Dictionary=Book.FARES[order]
    var hello: String=card.again if shift.book.has(order) else card.hello
    if card.has("memory"):
        var prior: int=shift.book.get(card["from"],0)
        if prior>0: hello=card.memory[prior-1]
    _say(hello,5.35)
    _last_horn=game.fahren._horn_at
    game.klang.mix.play("steg1",.18,.68)
    game.klang.mix.play("sitz",.15,1.14)
    _step_to(RIDE)

func _ride(dt: float) -> void:
    var motion=game.fahren.motion
    var prev:=meter.wish_done
    var previous_bet:=meter.bet.state
    if game.fahren._horn_at!=_last_horn:
        meter.horn(car.position.distance_to(Book.point(order)))
        _last_horn=game.fahren._horn_at
    meter.track(dt,car.position,car.speed,car.acceleration,motion.impact,motion.slip,motion.boosting,game.funk.station_name())
    if not prev and meter.wish_done: radio.cue("halt")
    if previous_bet==meter.bet.RUNNING and meter.bet.state==meter.bet.WON:
        radio.cue("extra")
        _say("Hätt ich dir nicht zugetraut! Zwei Euro extra, abgemacht.",4.1)
    if clock>37. and answer>0 and meter.drop>235. and line_time<=.0 and meter.alarm<=.0 and meter.bet.state==meter.bet.WAITING:
        meter.bet.invite(order)
    if _fare_pos.is_finite() and car.position.distance_to(_fare_pos)>maxf(5.,dt*49.):
        _abort("Fahrt unterbrochen")
        return
    _fare_pos=car.position
    if line_time<=.0 and not _question:
        _question=true
        asking=true
        _say(Book.FARES[order].ask,12.)
    if asking and (line_time<=.0 or meter.drop<68.):
        asking=false
        line_time=.0
    if not asking and line_time<=.0 and not _echo and meter.drop>110. and clock>24.:
        _echo=true
        _say(_city_line())
    guest.seated(dt,car,game.player.avatar.eyes_world(),line_time>.0 or meter.relief>.0 or meter.alarm>.0 or meter.bet.state==meter.bet.OFFER,
        clampf(meter.alarm*.39,.0,1.),.43 if answer>0 or meter.wish_done else .11,view.glance>.0)
    if meter.ready():
        var land:=guest.landing(car)
        if not land.is_finite():
            _warn("Tür rechts blockiert · etwas umparken",.48)
            return
        _pay(land)

func _city_line() -> String:
    if game.city.weather.rain>.35:
        return "Im Regen sieht Frankfurt aus wie eine zweite Stadt auf dem Kopf."
    if car.position.z>200. and car.position.x> -330.:
        return "Von der Südseite sieht das alles so klein aus. Sogar die Banken."
    if game.city.weather.daylight<.24:
        return "Schau mal, wie viele Fenster noch hell sind. Die haben alle noch was vor."
    return ["Wo machst du eigentlich Pause? Ich würd mich mit einem Kaffee an den Main setzen.",
        "Die nächste Kreuzung kenn ich sonst nur vom Fahrrad.",
        "Wie viele Geschichten hörst du eigentlich an einem Tag?",
        "Wenn du mal frei hast, lass dich selber durch die Stadt fahren. Ganz anderer Blick."][order%4]

func _pay(land: Vector3) -> void:
    meter.finish(answer,shift.streak)
    shift.close(order,answer,meter)
    _fare_pos=Vector3.INF
    _release()
    _step_to(EXIT)
    _origin=car.position
    guest.exit_to(car,land)
    asking=false
    var ending: String=branch()[2] if answer>0 else Book.FARES[order].last
    if order==0 and answer==1 and not rendezvous.heard:
        ending="Ich geh ihn diesmal selber holen. Die Treppe wird jedes Jahr ein Stück länger."
    _say(ending,5.2)
    game.earn(meter.total(),"Wagen 69 · "+Book.FARES[order].name)
    radio.cue("extra" if meter.bonus>0 else "halt")
    offers.clear()

func _run_shift(dt: float) -> void:
    clock+=dt
    if absf(car.speed)>=.28 or state not in [FREE,PAID]: shift.spread=-1
    # Navigation clears a pin automatically inside 4.25 m. Preserve the
    # lease across that transition and across a missed, high-speed stop.
    if _leased and _guide and not game.nav.mark.is_finite():
        var gap:=car.position.distance_to(_last_pin)
        if gap<6.: _arrived_pin=true
        elif _arrived_pin and gap>15.: _guide_to(target)
    line_time=maxf(.0,line_time-dt)
    warn_time=maxf(.0,warn_time-dt)
    cancel=maxf(.0,cancel-dt)
    match state:
        FREE:
            _stage_street(dt)
            if _caller>=0: _call(_caller)
        PICKUP:
            _pickup(dt)
        BOARD:
            if (car.position.distance_to(_origin)>.73 or absf(car.speed)>2.35) and guest._door<.58:
                _abort("Zu früh losgefahren · G für den nächsten Ruf")
            elif guest.board(dt*(2.25 if guest._door>.58 and absf(car.speed)>.5 else 1.),car):
                _start_meter()
        RIDE:
            _ride(dt)
        EXIT:
            if car.position.distance_to(_origin)>.53 or guest.alight(dt,car):
                car.set_door(true,.0)
                if car.position.distance_to(_origin)>.53: guest.clear()
                game.klang.mix.play("steg1",.18,.68)
                _step_to(PAID)
                _offer()
        PAID:
            if guest.actor: guest.farewell(dt,car,rendezvous.point)
            if _caller>=0 or clock>6.:
                var pending:=_caller
                var next:=offers
                offers=[]
                _free()
                offers=next
                _offered_at=car.position
                _caller=pending

func tick(dt: float) -> void:
    _standby=maxf(.0,_standby-dt)
    if _queued>.0:
        _queued=maxf(.0,_queued-dt)
        if _near() and game.player.is_on_floor():
            _queued=.0
            game.fahren.use()
    var in_car: bool=game.fahren.car==car
    if not in_car:
        if _driver:
            if state in [RIDE,BOARD,PICKUP]:
                game.hud.notice("Fahrt beendet · keine Zahlung",2.4)
            reset()
        if _enabled() and _foot() and _at_rank() and game.player.global_position.distance_squared_to(car.position)<29.*29.:
            _stage_street(dt)
        elif guest.actor:
            guest.clear()
    elif _seated():
        if not _driver:
            _driver=true
            _step_to(FREE)
            if not offers.is_empty(): radio.cue("ruf")
        if _enabled():
            _run_shift(dt)
            rendezvous.tick(dt,self)
        else:
            if state in [RIDE,BOARD,PICKUP]: _abort("Funkpause · Fahrt storniert")
            elif guest.actor or meter: _free()
            _caller=-1
            shift.spread=-1
            view.leave(game)
    elif _driver and game.fahren._stage==game.fahren.EXIT:
        view.leave(game)
    if in_car or car.distance<60.: view.tick(dt,self)
    elif view.visible: view.visible=false

func draw(d) -> void:
    if _foot() and game.fahren._candidate==car and game.prompt=="" and d!=game.hud:
        # Supply the F offer to the native street collector. An E prompt
        # would hide the real F prompt and take over other interactions.
        d._key("F",Vector2.ZERO,d.AMBER)
        d.words("Taxi · Einsteigen",Vector2.ZERO,16,d.LIGHT,true)
    elif _seated() and _enabled():
        board.draw(d,self)
    elif _foot() and d==game.hud and _at_rank() and _enabled() and game.prompt=="" and not game.nav.mark.is_finite():
        var dist: float=game.player.global_position.distance_to(car.position)
        var roof:=car.position+Vector3.UP*2.15
        if dist>4. and dist<36. and not game.camera.is_position_behind(roof):
            var p: Vector2=game.camera.unproject_position(roof)
            if Rect2(Vector2(50.,110.),d.size-Vector2(100.,300.)).has_point(p):
                var opacity:=smoothstep(4.,8.,dist)*(1.-smoothstep(28.,36.,dist))
                d.words("TAXI 69",p-Vector2(27.,8.),14,Color(d.AMBER,opacity),true,true)
                d.draw_circle(p,3.,Color(d.AMBER,opacity))
