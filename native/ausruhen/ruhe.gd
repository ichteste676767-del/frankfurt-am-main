extends Node3D
## Quiet moments in Wohnung 45. The owner supplies the physics clock and
## input, and keeps exclusive control of the rest of the apartment.
const Flat=preload("res://wohnung/wohnung.gd")
const Path=preload("res://ausruhen/weg.gd")
const Lens=preload("res://ausruhen/blick.gd")
const Dial=preload("res://ausruhen/wecker.gd")
const Shade=preload("res://ausruhen/auflage.gd")
const Drops=preload("res://ausruhen/tropfen.gd")
const TIMES:=[360,750,1245,1350]
const HORIZON:=4.8
const DREAM:=HORIZON+1.94
var game
var actor:=Path.new()
var lens:=Lens.new()
var panel:=Dial.new()
var active:=false
var spot:=""
var wake_minute:=360
var sleeping:=false
var dream:=.0
var minimal:=false
var note:=""
var note_time:=.0
var _start_hour:=.0
var _span:=.0
var rested:=false
var armed:=false
var gained:=0
var _washing:=false
var _fresh:=false
var _recover:=.0
var _sky:=-1.
var _fade:=.0
var _once:=false
var _turn_off:=false
var _hero:Node3D
var _shade:Shade
var _drops:Drops

func setup(owner_) -> void:
    name="Feierabend"
    game=owner_

func begin(where:String) -> bool:
    var p=game.player
    if active or p.state!="foot" or not where in ["bed","sofa","bath"]: return false
    spot=where
    active=true
    _hero=p.avatar
    _once=false
    rested=false
    armed=false
    gained=0
    _washing=false
    _fresh=false
    _turn_off=false
    sleeping=false
    minimal=false
    note_time=.0
    _recover=.0
    _sky=-1.
    _fade=.0
    dream=.0
    lens.start(game.camera)
    actor.begin(p,spot)
    if not _shade and DisplayServer.get_name()!="headless":
        _shade=Shade.new()
        add_child(_shade)
        _shade.setup()
        _shade.hide()
    if _shade and spot=="bath" and not _drops:
        _drops=Drops.new()
        add_child(_drops)
        _drops.setup()
    if spot=="bed":
        var now:=minutes()
        wake_minute=TIMES[0]
        if now>=250 and now<515: wake_minute=TIMES[1]
        elif now>=515 and now<953: wake_minute=TIMES[2]
    return true

func _sound(kind:String,value:int=0) -> void:
    var at:Vector3=actor.pose.water.LEVER if kind=="water" else Flat.SPOTS[spot]
    game.wohnung.sound(kind,Flat.ORIGIN+at,value)

func _water(on:bool) -> void:
    if game.wohnung.flat.water_running==on: return
    game.wohnung.flat.water_running=on
    _sound("water",1 if on else 0)

func reset() -> void:
    if not active: return
    if spot=="bath": _water(false)
    var p=game.player
    var walking:bool=p.state=="ruhe"
    if _hero==p.avatar:
        actor.restore(p)
    else:
        actor.pose.clear()
        if walking:
            p.state="foot"
            p.collider.disabled=false
    lens.restore(game.camera,walking)
    if _shade: _shade.hide()
    if _drops: _drops.reset()
    _hero=null
    active=false
    spot=""
    sleeping=false
    armed=false
    _sky=-1.
    _fade=.0

func minutes() -> int:
    return floori(game.city.weather.hours*60.+.0000001)%1440

func _notify(text:String) -> void:
    note=text
    note_time=2.76

func _recover_health(amount:int) -> int:
    var police=game.get("ordnung")
    if police==null or police.health<=0: return 0
    var before:int=police.health
    police.health=mini(100,before+amount)
    return police.health-before

func _start_sleep() -> void:
    _start_hour=game.city.weather.hours
    _span=fposmod(wake_minute/60.-_start_hour,24.)
    if _span<.000001: _span=24.
    dream=.0
    armed=false
    sleeping=true
    note_time=.0
    _sound("sleep",1)

func _clock(target:float) -> void:
    # Advancing the existing weather clock preserves rain, cloud cover
    # (already corrected for rain) and the user's running/frozen time.
    var weather=game.city.weather
    weather.tick(1.,target-weather.hours)

func _wake() -> void:
    # A sub-millisecond nudge avoids 00:04 in minute-flooring HUDs after
    # the floating-point subtraction across midnight for a 00:05 alarm.
    _clock(wake_minute/60.+.00000001)
    sleeping=false
    actor.sleeping=.0
    actor.awake=1.
    _sky=-1.
    _fade=.0
    game.player.stamina=1.
    gained=_recover_health(roundi(minf(_span,8.)*8.))
    rested=true
    var greeting:="Guten Morgen" if wake_minute<690 and wake_minute>=270 else ("Guten Abend" if wake_minute>=1080 else "Ausgeschlafen")
    note=greeting+", "+game.player.subject.capitalize()
    note_time=.0

func _sleep(dt:float) -> void:
    dream+=dt
    if dream>=DREAM:
        _wake()
        return
    var t:=clampf((dream-.9)/HORIZON,.0,1.)
    actor.sleeping=smoothstep(.04,.561,dream)*(1.-smoothstep(DREAM-.84,DREAM-.198,dream))
    var curtain:=smoothstep(.493,.859,dream)*(1.-smoothstep(.94,1.31,dream))
    var morning:=smoothstep(DREAM-1.407,DREAM-1.022,dream)*(1.-smoothstep(DREAM-.927,DREAM-.474,dream))
    _fade=maxf(curtain,morning)
    _sky=t if dream>=.87 and dream<DREAM-.97 else -1.
    _clock(_start_hour+_span*smoothstep(.0,.925,t))

func _bath(dt:float) -> void:
    if not _once:
        _once=true
        if not game.wohnung.flat.water_running: actor.tap=.001
    if actor.tap>.0:
        var old:=actor.tap
        actor.tap+=dt/Path.TAP
        if old<.539 and actor.tap>=.539:
            _water(false if _turn_off else not game.wohnung.flat.water_running)
        if actor.tap>=1.:
            actor.tap=.0
            if _turn_off: _leave()
    elif _washing:
        if not game.wohnung.flat.water_running:
            actor.tap=.001
            return
        _washing=false
        actor.wash=.001
    elif actor.wash>.0:
        actor.wash+=dt*(3.25 if _turn_off else 1.)/Path.WASH
        if actor.wash>=.681 and not _fresh and not _turn_off:
            _fresh=true
            game.player.stamina=1.
            var hp:=_recover_health(12)
            _notify("Erfrischt"+("   ·   +%d Gesundheit"%hp if hp>0 else ""))
        if actor.wash>=1.:
            actor.wash=.0
            actor.pose.wash_face=.0
            if _turn_off: _leave()

func _leave() -> void:
    armed=false
    lens.window=false
    if spot=="bath" and actor.settled:
        _washing=false
        if actor.tap>.0 or actor.wash>.0:
            _turn_off=true
            return
        if game.wohnung.flat.water_running:
            _turn_off=true
            actor.tap=.001
            return
    actor.exit()

func key(k:Key) -> bool:
    if not active or k in [KEY_F3,KEY_F11,KEY_H]: return false
    if actor.leaving:
        if k in [KEY_E,KEY_ESCAPE]: reset()
        return true
    if sleeping:
        if k in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_SPACE]:
            _wake()
            if k in [KEY_E,KEY_ESCAPE]: _leave()
        return true
    if k in [KEY_E,KEY_ESCAPE]:
        if _turn_off:
            reset()
        else: _leave()
        return true
    if _turn_off: return true
    match k:
        KEY_V:
            if spot!="bath" and actor.settled: lens.toggle_view(spot=="bed")
            return true
        KEY_C:
            lens.cycle()
            return true
        KEY_TAB:
            minimal=not minimal
            return true
        KEY_L:
            var flat=game.wohnung.flat
            flat.lights_on=not flat.lights_on
            _sound("light",1 if flat.lights_on else 0)
            return true
    if lens.window and not (k==KEY_SPACE and spot=="sofa"):
        lens.look(k,spot=="bed")
        return true
    match spot:
        "sofa":
            if k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
                actor.lean=not actor.lean
                if actor.settled: _sound("sofa")
        "bed":
            if not k in [KEY_ENTER,KEY_KP_ENTER,KEY_1,KEY_2,KEY_3,KEY_4,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_A,KEY_D,KEY_S,KEY_W,KEY_SPACE]: return true
            if rested:
                rested=false
                wake_minute=(minutes()+480)%1440
                if k in [KEY_ENTER,KEY_KP_ENTER]: return true
            match k:
                KEY_1,KEY_2,KEY_3,KEY_4: wake_minute=TIMES[k-KEY_1]
                KEY_LEFT,KEY_A: wake_minute=(wake_minute+1425)%1440
                KEY_RIGHT,KEY_D: wake_minute=(wake_minute+15)%1440
                KEY_UP,KEY_W: wake_minute=(wake_minute+60)%1440
                KEY_DOWN,KEY_S: wake_minute=(wake_minute+1380)%1440
                KEY_SPACE: wake_minute=(minutes()+480)%1440
                KEY_ENTER,KEY_KP_ENTER:
                    if actor.settled: _start_sleep()
                    elif actor.seated: armed=not armed
        "bath":
            if k in [KEY_ENTER,KEY_KP_ENTER] and actor.wash==.0: _washing=true
            if k==KEY_SPACE and actor.settled and actor.tap==.0 and actor.wash==.0: actor.tap=.001
    return true

func tick(dt:float) -> void:
    if not active: return
    var p=game.player
    if p.state!="ruhe" or p.avatar!=_hero:
        reset()
        return
    note_time=maxf(.0,note_time-dt)
    actor.awake=maxf(.0,actor.awake-.43*dt)
    if armed and actor.settled and not actor.leaving: _start_sleep()
    if sleeping: _sleep(dt)
    if actor.settled and not actor.leaving:
        if spot=="bath": _bath(dt)
        else:
            p.stamina=minf(1.,p.stamina+dt*.184)
            if spot=="sofa":
                _recover+=dt
                if _recover>=7.:
                    _recover-=7.
                    if _recover_health(1)>0: _notify("Durchatmen   ·   +1 Gesundheit")
    if actor.tick(p,dt):
        reset()
        return
    if not _once and actor.time>actor.walk+Path.LOWER*.763 and spot!="bath":
        _once=true
        _sound("sofa")
    if _shade: _shade.track(p.avatar)
    if _drops and spot=="bath": _drops.tick(p.avatar,actor,game.wohnung.flat.water_running,dt)
    lens.tick(game.camera,actor,dt,_sky,wake_minute/60.)

func draw(d) -> void:
    if active: panel.draw(d,self)
