extends Node
## A walk-in pub. No new game screen, time scale, camera ownership or save.
## The two player seats remain in Viertelleben. 7 is available while seated.
const Venue=preload("res://kneipe/kneipe.gd")
const Cast=preload("res://play/gleis_leute.gd")
const Evening=preload("res://play/gleis_abend.gd")
const Service=preload("res://play/gleis_tresen.gd")
const Music=preload("res://play/gleis_musik.gd")
const Dart=preload("res://play/gleis_dart.gd")
const Display=preload("res://play/gleis_anzeige.gd")
const Player=preload("res://play/player.gd")
const SUBJECTS:={"coaster":"Bierdeckel umdrehen","bar":"Bei Armin bestellen","dart":"Hausrunde Dart","jukebox":"Musikbox","Gitti":"Rote Bank · Kneipenquiz"}
const BACKGROUND:=[
    [Cast.LEFT,"Armin, du hast da ’ne Null zu viel auf meinem Deckel.",Cast.HOST,"Das ist der Abdruck von deinem Glas, Kalle."],
    [Cast.DANCER,"Wenn die Sechzehn bimmelt, ist mein Takt im Arsch.",Cast.PORTER,"Dann leg die Bimmel doch unters Schlagzeug."],
    [Cast.TABLE,"Mittwochs fahr ich keine Banker mehr.",Cast.TABLE2,"Ei, die haben donnerstags auch kein Bargeld."],
    [Cast.RIGHT,"32 hat er übrig. Schreib ich ihm auf die Geburtstagstorte.",Cast.LEFT,"Und wo steckste die ganzen Kerzen hin?"],
    [Cast.HOST,"Wer hat meinen Zollstock?",Cast.LEFT,"Der Makler. Misst grad, ob noch ein Loft reinpasst."],
    [Cast.PORTER,"Gestern hat einer bei mir ein Zimmer mit Meerblick gewollt.",Cast.DANCER,"Schick ihn zum Main. Mit Fantasie geht’s."],
    [Cast.TABLE2,"Haste mein Taxi gerufen?",Cast.TABLE,"Ich BIN dein Taxi, du Depp."],
    [Cast.RIGHT,"Kalle, bei dir hakt’s doch.",Cast.LEFT,"Früher hab ich dafür Schichtzulage gekriegt."]
]
var game
var player: Player
var venue: Venue
var cast: Cast
var bar: Service
var dart: Dart
var music:=Music.new()
var book:=Evening.new()
var _display:=Display.new()
var visible_actors: Array=[]
var mode:=""
var active: bool:
    get: return mode!=""
var target:=""
var alternative:=""
var _profiles: Dictionary={}
var _visitors: Dictionary={}
var _subject:=""
var _inside:=false
var _return:=.0
var _welcome:=.0
var _welcome_copy:=""
var _next_line:=.0
var _exchange:=0
var _reply:=false
var _alarm:=.0
var _wait:=.0
var _expiry:=.0
var _anchor:=Vector3.ZERO
var _seated:=false
var _paired:=false
var _manual_view:=false
var _pad_hint:=false
var _pick:=-1
var _eye:=Vector3.INF
var _playing:=""
var _record_at:=.0
var _silenced:=false
var _warmup_at:=.0
var _practice:=0
var _last_call:=-1
var _clock:=.0

func setup(app) -> void:
    game=app
    player=game.player
    venue=game.city.sectors.get("kneipe")
    if not venue: return
    cast=Cast.new()
    add_child(cast)
    cast.setup(venue)
    music.setup(venue,game.klang.mix)
    bar=Service.new()
    add_child(bar)
    bar.setup(game,venue,cast,music)
    dart=Dart.new()
    add_child(dart)
    dart.setup(venue,cast,music,game.manual)
    visible_actors=cast.present
    game.departing.connect(reset)
    _profile()

func _profile() -> void:
    _subject=player.subject
    if not _profiles.has(_subject):
        _profiles[_subject]=Evening.new()
    book=_profiles[_subject]

var _filming:=false

func _end() -> void:
    if _filming:
        game.hide_hud=true
        _filming=false
    if mode=="dance" and player.state=="foot" and player.avatar.clip in ["dance","dance2"]:
        player.social_lock=.0
    if dart.phase!=Dart.IDLE: dart.reset()
    if book.open: book.back()
    if _eye.is_finite() and player.avatar.attention==_eye:
        player.avatar.attention=Vector3.INF
    _eye=Vector3.INF
    mode=""
    _paired=false
    _wait=.0
    _playing=""
    _next_line=_clock+8.7
    _warmup_at=maxf(_warmup_at,_clock+14.)
    _reply=false

func reset() -> void:
    if not venue: return
    _end()
    bar.cancel()
    cast.sleep()
    music.stop()
    target=""
    alternative=""
    _inside=false
    _visitors.clear()
    _silenced=false
    _return=.0
    _welcome=.0
    _alarm=.0

func _eligible() -> bool:
    if not _inside or game.screen!="play" or player.state not in ["foot","seat"]:
        return false
    if game.club.in_club or game.sprueche.active or game.nachtleben.active or game.lens_scope.engaged:
        return false
    if is_instance_valid(game.encounter.speaking):
        return false
    var street=game.nachtleben.viertel
    if street and (street.story.active or street.kiez.joined):
        return false
    return game.streit.selected==game.streit.HANDS and _alarm<=.0 and game.ordnung.level()==0

func _name(code: String) -> String:
    if code=="jukebox" and book.invitation: return "Musikbox · mit Neda"
    if code=="dart" and book.call!="": return "Dart mit "+book.call
    if code==Cast.DANCER and book.ties==Evening.DATE: return "Neda wiedersehen"
    return SUBJECTS.get(code,"Mit "+code+" reden")

func _near(p: Vector3) -> void:
    target=""
    alternative=""
    if bar.clock>=.0 or not _eligible(): return
    if player.state=="seat":
        if game.service._chair_clock>1.5 and not game.service._exiting:
            alternative="bar" if p.z< -6.5 else "coaster"
        return
    var point:=Vector2(p.x,p.z)
    var d:=1.52
    if p.z< -6.38 and p.z> -8.45 and absf(p.x)<1.07:
        target="bar"
    elif p.z< -6.37 and p.z> -8.43 and absf(p.x-4.17)<1.03:
        target="dart"
    elif point.distance_to(Vector2(4.44,-4.42))<1.53:
        target="jukebox"
    elif p.x< -2.02 and absf(p.z+5.43)<1.31:
        target=Cast.TABLE
    elif p.z> -8.38:
        var gaze: Vector3=venue.global_basis.inverse()*(-game.camera.global_basis.z)
        for id: String in [Cast.LEFT,Cast.RIGHT,Cast.DANCER,Cast.PORTER]:
            var regular:=cast.guest(id)
            var dp:=regular.spot()-point
            var prefer:=dp.length()-.26*Vector2(gaze.x,gaze.z).dot(dp.normalized())
            if prefer<d and dp.length()<1.74:
                target=id
                d=prefer
    if game.service.nearby.get("type","")=="seat" and target!="" and (d>.83 or point.x< -2.32):
        alternative=target
        target=""
    if target!="":
        game.prompt=_name(target)

func use() -> bool:
    if not venue or not _inside: return false
    if active:
        _end()
        return true
    if not _eligible() or player.state!="foot": return false
    _near(venue.to_local(player.global_position))
    if target=="": return false
    _start(target)
    if active and game.hide_hud:
        _filming=true
        game.hide_hud=false
    return true

func _start(id: String) -> void:
    if dart.exhibition: dart.reset()
    _anchor=player.global_position
    _seated=player.state=="seat"
    _manual_view=false
    _pad_hint=not Input.get_connected_joypads().is_empty()
    _reply=false
    _welcome=.0
    game.encounter.near=null
    game.prompt=""
    alternative=""
    _choose(id)

func _talk() -> void:
    if not book.open:
        _end()
        return
    mode="talk"
    _pick=-1
    _wait=.115
    _expiry=7.6 if book.options.is_empty() else 70.
    if book.speaker!="":
        cast.speak(book.speaker,book.line,book.pose,player.avatar.joint("Head"))
    game.hud.queue_redraw()

func _choose(code: String) -> void:
    if Service.PAGES.has(code):
        bar.offers(code,book)
    elif code.begins_with("one_") or code.begins_with("three_") or code=="free":
        if bar.order(code,book):
            _end()
            return
    elif code.begins_with("duel"):
        mode="dart"
        dart.begin(code.trim_prefix("duel"))
        book.back()
        _expiry=93.
        return
    elif code.begins_with("song"):
        var pick:=int(code.right(1))
        music.start(pick)
        _silenced=false
        book.select("on",music)
    elif code=="stop":
        _silenced=true
        music.stop()
        _end()
        return
    elif code in ["solo","duet"]:
        _paired=code=="duet"
        mode="dance"
        music.dance()
        book.back()
        _expiry=29.
        _playing=""
        return
    else:
        book.select(code,music)
    _talk()

func key(k: Key) -> bool:
    if not venue or not _inside: return false
    # The parent maps controller D-pad and A to arrows and space.
    # Actual arrow keys remain available for the player's camera.
    var pad_axis:=k in [KEY_UP,KEY_DOWN] and not Input.is_key_pressed(k)
    if not active:
        if (k==KEY_7 or pad_axis) and alternative!="" and not game.hide_hud and _eligible():
            _start(alternative)
            return true
        return false
    if k==KEY_E:
        _end()
        return true
    if k==KEY_B: return true
    var pad_accept: bool=k==KEY_SPACE and game._pad_brake
    if k not in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_7] and not pad_axis and not pad_accept: return false
    # Continue already agreed play while filming. Never choose a hidden
    # purchase, story branch or invitation with the HUD switched off.
    if (game.hide_hud and mode=="talk") or not _eligible() or _subject!=player.subject: return true
    if pad_axis or pad_accept:
        _pad_hint=true
        if mode=="talk":
            var n:=book.options.size()
            if pad_axis and n>0:
                _pick=posmod(_pick+1 if k==KEY_DOWN else (_pick-1 if _pick>=0 else n-1),n)
                game.hud.queue_redraw()
            elif pad_accept and _pick>=0 and _pick<n and _wait<=.0:
                _choose(book.options[_pick][1])
            return true
    if mode=="dart" and (k==KEY_1 or pad_accept):
        dart.lock_axis()
    elif mode=="dance" and (k in [KEY_1,KEY_2] or pad_axis):
        if music.step(1 if k in [KEY_1,KEY_UP] else 2) and music.hits in [3,6,8]:
            cast.guest(Cast.PORTER).react("clap",1.9)
    elif mode=="talk" and k-KEY_1<book.options.size() and _wait<=.0:
        _choose(book.options[k-KEY_1][1])
    return true

func _frame(eyes: Vector3,dt: float,duet:=false) -> void:
    if player.state!="foot" or player.pace>.31: return
    var to:=eyes-player.global_position
    to.y=.0
    if to.length_squared()<.09: return
    player.turn_to(atan2(to.x,to.z),dt,5.25)
    _eye=cast.focus(Cast.DANCER) if duet else eyes
    player.avatar.attention=_eye
    var camera=game.camera
    if camera._turn_input>1.05: _manual_view=true
    var facing:=Vector3(sin(camera.yaw),.0,cos(camera.yaw))
    if _manual_view or (not duet and facing.dot(to.normalized())<.68):
        return
    if duet:
        game.camera.conversation(Vector3.INF,eyes)
    else:
        game.camera.conversation(eyes)

func _spectate() -> void:
    if player.pace>.31: return
    var camera=game.camera
    if camera._turn_input>1.05: _manual_view=true
    # Keep both partners, their hands, and the cork in one shot. Camera
    # probes pick the clear side. Manual panning always has priority.
    var two:=dart.rival==Cast.DOUBLE
    var who:=dart.thrower if dart.thrower!="" else (Cast.RIGHT if two else dart.rival)
    _eye=cast.focus(who)
    player.avatar.attention=_eye
    if _manual_view or camera.mode>1: return
    var anchor:=Vector3(1.27 if two else 2.39,.51,-7.84)
    camera.conversation(Vector3.INF,venue.to_global(anchor))

func _play(dt: float) -> void:
    _wait=maxf(.0,_wait-dt)
    _expiry-=dt
    var walking:=player._intent.length_squared()>.08 and player.state=="foot"
    var shifted:=_anchor.distance_squared_to(player.global_position)>1.62
    if _expiry<=.0 or shifted or _seated!=(player.state=="seat") or (_seated and game.service._exiting) or not _eligible() or (mode=="dance" and walking):
        _end()
        return
    game.prompt=""
    if mode=="talk":
        if book.speaker==Cast.DANCER and cast.on_floor():
            _frame(cast.guest(Cast.DANCER).global_position,dt,true)
        elif book.speaker!="":
            _frame(cast.focus(book.speaker),dt)
    elif mode=="dart":
        if dart.phase in [Dart.WAIT,Dart.OTHER]:
            _spectate()
        else:
            _frame(dart.centre,dt)
        if dart.tick(dt,player.avatar):
            book.result(dart)
            _talk()
    elif mode=="dance":
        if _paired:
            _frame(cast.guest(Cast.DANCER).global_position,dt,true)
        var step:="dance" if music.move==1 else "dance2"
        if _playing!=step:
            player.play_event(step,.114,.34)
            # Begin on the accented part of the take, past the settling beat.
            player.avatar.elapsed=2.2 if step=="dance" else (14.69 if music.hits>=4 else 7.26)
            player.avatar.rate=clampf(Music.BPM[music.selected]/108.,.84,1.14)
            _playing=step
        if player.avatar.clip==step:
            player.social_lock=.081
        if music.dance_tick(dt):
            player.social_lock=.0
            book.danced(_paired,music.hits)
            _paired=false
            _talk()

func _greet() -> void:
    var welcome:=_welcome_copy
    cast.guest(Cast.HOST).react("wave",1.8,1.63)
    cast.guest(Cast.HOST).point(player.avatar.joint("Head"),2.5)
    if not game.funk.busy() and game.hud._caption_left<=.0:
        game.hud.caption(Cast.HOST,welcome,3.8)

## A visitor can just watch. Nobody steps into the central aisle if the
## player is already at the counter or in the lane. Any E interaction wins.
func _watch(dt: float,local: Vector3) -> void:
    if dart.exhibition:
        if local.z< -7.24 or bar.clock>=.0 or not _eligible() or _clock>_warmup_at+14.:
            dart.reset()
            _warmup_at=_clock+39.
        elif dart.tick(dt,player.avatar):
            var id:=dart.rival
            var partner:=Cast.LEFT if id==Cast.RIGHT else Cast.RIGHT
            cast.guest(id).react("cheer" if dart.them>=60 else "shrug",2.4)
            cast.guest(partner).react("clap" if dart.them>=60 else "laugh",2.38)
            cast.guest(partner).point(cast.focus(id),2.24)
            dart.reset()
            _next_line=_clock+4.4
            _warmup_at=_clock+44.
    elif _clock>=_warmup_at and local.z> -5.3 and book.call=="" and not _reply:
        _warmup_at=_clock
        _practice+=1
        dart.begin(Cast.RIGHT if _practice%2 else Cast.LEFT,true)

# The six implausible departures printed above the jukebox really do get
# called. The schedule follows city time, including a frozen clock.
func _departure() -> bool:
    var minute:=floori(game.city.weather.hours*60.)
    if minute==_last_call: return false
    _last_call=minute
    var line: String={
        1276:"Taunusstraße auf Gleis dreizehn. Ihr seid leider schon da.",
        1326:"Sachsenhausen, Gleis sieben. Den Schoppen bitte austrinken!",
        1419:"Mainufer auf der Zwei. Wer schwimmen will, lässt die Schuhe hier.",
        13:"Nachtgold auf Gleis neun. Einmal Lärm für die Nachtschicht!",
        165:"Letzte Runde! Wer gelacht hat, war gestern auch schon hier.",
        329:"Feierabend! Grüßt mir die Leute, die jetzt zur Arbeit müssen."
    }.get(minute,"")
    if line=="" or game.hud._caption_left>.0 or game.funk.busy(): return false
    cast.guest(Cast.HOST).react("wave",2.36,2.77)
    cast.guest(Cast.RIGHT).react("cheer",3.1)
    cast.guest(Cast.LEFT).react("clap",3.2)
    game.hud.caption(Cast.HOST,line,4.1)
    _next_line=_clock+9.
    return true

func _background() -> void:
    if _welcome>0. and _clock>=_welcome:
        _welcome=.0
        _greet()
    if not _silenced and _clock>=_record_at and music.selected<0:
        music.start((_exchange+book.visits)%3,false)
        _record_at=_clock+64.
    if dart.exhibition or _departure() or _clock<_next_line or game.funk.busy() or game.hud._caption_left>.0: return
    var row: Array=BACKGROUND[_exchange%BACKGROUND.size()]
    var i:=2 if _reply else 0
    var duration:=clampf(1.+row[i+1].length()*.051,2.77,4.42)
    var lead:=cast.guest(row[i])
    var other:=cast.guest(row[2-i])
    lead.point(other.joint("Head"),duration)
    lead.react("laugh" if _reply else "talk2",duration,duration-.49)
    other.point(lead.joint("Head"),duration)
    game.hud.caption(row[i],row[i+1],duration)
    _next_line=_clock+(19. if _reply else duration+.19)
    if _reply: _exchange+=1
    _reply=not _reply

func _alert(dt: float) -> void:
    var trouble: bool=game.streit._action!=game.streit.FREE or game.streit.aiming or game.ordnung.level()>0
    if trouble:
        if game.streit._action!=game.streit.FREE or game.streit.aiming:
            book.withdraw()
        if _alarm<=.0:
            _end()
            cast.panic()
            music.stop()
            bar.cancel()
            game.hud.caption(Cast.HOST,"Raus mit dem Ärger! Hier drin ist jetzt Pause.",2.75)
        _alarm=8.
    else:
        _alarm=maxf(.0,_alarm-dt)

func tick(dt: float) -> void:
    if not venue: return
    var p:=player.global_position
    if Venue.DOOR.distance_squared_to(p)>26.*26.:
        if cast.on: reset()
        return
    _clock+=dt
    if player.subject!=_subject:
        _end()
        bar.cancel()
        _profile()
    var local:=venue.to_local(p)
    var under_roof:=venue.inside(p)
    if not under_roof:
        if _inside:
            _end()
            bar.cancel()
            _return=_clock+6.
            _inside=false
            target=""
            alternative=""
        _alarm=.0
    elif not _inside and local.z< -.61:
        _inside=true
        if _clock>=_return:
            _visitors.clear()
            _silenced=false
            _record_at=_clock+.17
        _next_line=_clock+11.7
        _warmup_at=_clock+21.4
        _reply=false
    if _inside:
        # Swapping playable characters at the bar gives each their own tab.
        # Neither swapping nor stepping briefly outside simulates a return.
        if not _visitors.has(_subject):
            _visitors[_subject]=true
            _welcome_copy=book.enter()
            _welcome=_clock+.58
        _alert(dt)
    var talk:=book.speaker if mode=="talk" else (Cast.HOST if bar.clock>=.0 else "")
    var rival:=dart.rival if dart.exhibition or mode=="dart" or mode=="talk" and dart.phase==Dart.DONE else ""
    cast.tick(dt,game,talk,rival,mode=="dance" and _paired,music.beat() if music.selected>=0 else -1.,_alarm>.0)
    music.tick(dt,game.camera.global_position,venue.depth(p),mode=="talk" or bar.clock>=.0)
    if not _inside: return
    bar.tick(dt,under_roof)
    if active:
        _play(dt)
        return
    _near(local)
    if _eligible() and bar.clock<.0:
        _watch(dt,local)
        _background()
    elif dart.exhibition:
        dart.reset()

func draw_overlay(display) -> void:
    if not _inside or game.hide_hud: return
    match mode:
        "talk": _display.panel(display,book,game.cash,_pad_hint,_pick)
        "dart": dart.draw(display,_pad_hint)
        "dance": _display.dance(display,music,_paired,_pad_hint)
        _:
            if alternative!="" and display._caption_left<=.0:
                var label:=_name(alternative)
                if not Input.get_connected_joypads().is_empty(): label+="   /   D-Pad"
                _display.alt(display,label)
