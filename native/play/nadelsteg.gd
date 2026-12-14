extends "res://play/stand.gd"
## Nadelsteg · Kaiserpassage. One needle follows the player from the
## listening bar onto their own tape. No individual stand writes a save.
const Crate=preload("res://play/nadelsteg_kiste.gd")
const Audio=preload("res://play/nadelsteg_werk.gd")
const Booth=preload("res://play/nadelsteg_blick.gd")
const Ticket=preload("res://play/nadelsteg_etikett.gd")
const STATIONS:={
    "vinyl_door":["Nadelsteg · Was läuft gerade?",1.12],
    "vinyl_browse":["Platten durchstöbern",2.09],
    "vinyl_listen":["Schleusenfunk auflegen",1.58],
    "vinyl_listen2":["Tilda Venn auflegen",1.58],
    "vinyl_customer":["Bei Malik Platten hören & kaufen",1.7],
    "vinyl_seller":["Maliks Plattentipps",1.27]
}
enum { BROWSE, MIX, QUIZ }
enum { SILENCE, ROOM, MONITOR, TAPE, HOME }
var crate:=Crate.new()
var audio:=Audio.new()
var booth: Booth
var hands
var selection:=0
var entries: Array[int]=[]
var filter_id:=0
var panel:=BROWSE
var channel:=0
var pitch:=0
var mix:=Crate.FULL
var hold:=false
var confirm:=false
var worn:=false
var turn:=.0
var elapsed:=.0
var changed:=.0
var punch:=.0
var message:=""
var message_left:=.0
var warning:=false
var route:=SILENCE
var left_deck:=true
var round_no:=0
var answer:=0
var reference:=true
var help:=false
var target:=0
var attempts:=0
var _answers: Array[int]=[]
var _draft: Dictionary={}
var _previous:=BROWSE
var _actor
var _origin:=Vector3.ZERO
var _clock:=.0
var _held:=false
var _room_id:=0
var _last_visitor:=-100.
var ticket_left:=.0
var ticket:=""
var _wanted_stroke:=false
var _resume_id:=-1
var _resume_time:=.0
var _last:=-1
var _shop:=Transform3D.IDENTITY
var _door:=Vector3.INF
var _rng:=RandomNumberGenerator.new()

func setup(app) -> void:
    super.setup(app)
    crate.setup(game.jobs.vinyl)
    audio.setup(self)
    _station()
    _rng.randomize()
    _clock=game.elapsed
    if venue.spots.has("vinyl_door"):
        var mark: Dictionary=venue.spots.vinyl_door
        _door=mark.point
        _shop=Transform3D(Basis(Vector3.UP,mark.yaw-PI),_door)
    _room_id=_tip()
    # Have the small window stock ready before the first walk down the
    # arcade. The other sleeves are still loaded only while browsing.
    if _door.is_finite():
        crate.jacket(0)
        crate.jacket(1)
        crate.jacket(_room_id)

func stations() -> Dictionary:
    return STATIONS

func _station() -> void:
    if crate.tape.is_empty() or "nadelsteg" in game.funk.stations:
        return
    var off: bool=game.funk.station==game.funk.stations.size()
    game.funk.stations.append("nadelsteg")
    if off:
        game.funk.station=game.funk.stations.size()

func _tip() -> int:
    var weather=game.city.weather
    if weather.rain>.21: return 15
    if weather.hours<4.: return 26
    if weather.hours<8.: return 31
    if weather.hours<12.: return 14
    if weather.hours<16.: return 23
    if weather.hours<19.: return 25
    if weather.hours<22.: return 0
    return 17

func _valid() -> bool:
    return game.player.avatar==_actor and is_instance_valid(_actor) and game.player.state=="foot" and _origin.distance_squared_to(game.player.global_position)<1.

func begin(at: String) -> void:
    if active or not STATIONS.has(at) or not venue.spots.has(at) or not _door.is_finite() or game.player.state!="foot":
        return
    if route==TAPE:
        _remember()
    super.begin(at)
    _actor=game.player.avatar
    _origin=game.player.global_position
    elapsed=.0
    changed=.0
    punch=.0
    turn=.0
    _wanted_stroke=false
    confirm=false
    message_left=.0
    filter_id=0
    channel=0
    left_deck=at!="vinyl_listen2"
    panel=MIX if at.begins_with("vinyl_listen") else BROWSE
    entries=crate.bin_entries(0)
    var id:=_last if _last>=0 else 0
    if panel==MIX:
        id=0 if left_deck else 1
    elif at=="vinyl_door":
        id=audio.selected if route in [ROOM,TAPE] and audio.playing else _room_id
    elif at in ["vinyl_customer","vinyl_seller"] and _last<0:
        id=_tip()
    _furnish()
    if hands: hands.begin(game.player,at,venue.spots[at])
    _select(id,0,route in [ROOM,TAPE] and audio.selected==id)

func _furnish() -> void:
    if booth:
        booth.show()
        return
    booth=Booth.new()
    add_child(booth)
    booth.mount(_shop)
    booth.stock(crate.jacket(0),crate.jacket(1),crate.jacket(_tip()))

func display_window(dt: float) -> void:
    if active or not _door.is_finite(): return
    # The same two decks, the front sleeve and the stack at the register
    # are already in the room when one enters. Leave them in the room on
    # Esc. Bound the number of loaded high-resolution jackets outside it.
    var d:=_door.distance_squared_to(game.player.global_position)
    if d<14.*14.:
        _furnish()
        booth.rest(dt)
    elif booth and d>21.*21.:
        booth.queue_free()
        booth=null
        crate.close(_tip())

func owns() -> bool:
    return crate.cuts.has(selection)

func _say(words: String,bad:=false,duration:=2.66) -> void:
    message=words
    message_left=duration
    warning=bad

func _noise(id: String,ratio:=1.) -> void:
    audio.noise(id,game.volume,ratio)

func _select(id: int,direction: int,continue_audio:=false) -> void:
    if direction!=0:
        _draft[selection]=[mix,pitch]
    ticket_left=.0
    selection=id
    var scratch: Array=_draft.get(id,[crate.cuts.get(id,Crate.FULL),crate.speed.get(id,0)])
    mix=scratch[0]
    pitch=scratch[1]
    hold=false
    changed=.0
    message_left=.0
    confirm=false
    booth.turn_page(crate.jacket(id),direction)
    if direction!=0:
        _noise("hulle",1.+.037*(id%5-2))
    elif not continue_audio:
        _noise("nadel")
    route=MONITOR
    if not continue_audio:
        _cue(0)

func _bin(delta: int) -> void:
    var next:=wrapi(filter_id+delta,0,Crate.BINS.size())
    if next==5 and crate.tape.is_empty():
        next=wrapi(next+delta,0,Crate.BINS.size())
    ticket_left=.0
    filter_id=next
    entries=crate.bin_entries(filter_id)
    var id:=selection if selection in entries else entries[0]
    if filter_id==5:
        id=crate.current
    if id!=selection:
        _select(id,delta)
    else:
        _noise("taste")

func _address() -> void:
    if game.kaiser.people:
        game.kaiser.people.address("vinyl_seller",2.9)

func _take(free:=false) -> void:
    var owned:=owns()
    var cost:=0 if owned or free else crate.price(selection)
    if cost>game.cash:
        confirm=false
        _say("Dir fehlen "+game.euro(cost-game.cash)+".",true)
        return
    if not owned and not free and not confirm:
        confirm=true
        hold=false
        message_left=.0
        _noise("taste")
        return
    confirm=false
    crate.keep(selection,mix,pitch)
    _resume_id=-1
    ticket_left=4.2
    crate.write(game.jobs.vinyl)
    _station()
    if cost>0:
        game.earn(-cost,"Nadelsteg · "+crate.releases[selection].title)
    game.jobs.changed()
    if site in ["vinyl_customer","vinyl_seller"]:
        _address()
    worn=true
    hold=false
    _noise("taste" if owned else "fach")
    var label: String="Auf deinem Tape" if owned else ("Geht auf Malik" if free else "Gekauft")
    ticket=label
    message_left=.0

func _shift(delta: int) -> void:
    if filter_id!=5 or entries.size()<2:
        return
    var index:=entries.find(selection)
    var next:=wrapi(index+delta,0,entries.size())
    entries.remove_at(index)
    entries.insert(next,selection)
    crate.tape=entries.duplicate()
    crate.write(game.jobs.vinyl)
    game.jobs.changed()
    changed=.0
    _noise("taste",.86+next*.024)

func _switch_panel() -> void:
    audio.release()
    ticket_left=.0
    panel=MIX if panel==BROWSE else BROWSE
    hold=false
    message_left=.0
    _noise("taste")

func band() -> int:
    return clampi(floori(6.*progress()+.00001),0,5)

func progress() -> float:
    return clampf(audio.position()/crate.releases[selection].length,.0,1.)

func _cue(part: int) -> void:
    hold=false
    var time: float=crate.releases[selection].length*(part/6.)
    audio.start(selection,(mix>>(part*4))&15,1.+pitch*.04,time)

func _toggle(n: int) -> void:
    channel=n
    var cut:=band()
    var now: int=(mix>>(cut*4))&15
    if now==(1<<n):
        _say("Lass eine Spur offen.",true)
        return
    mix^=1<<(n+cut*4)
    _noise("klick",.91+.079*n)
    punch=.27
    message_left=.0

func _quiz() -> void:
    ticket_left=.0
    _previous=panel
    panel=QUIZ
    _answers.clear()
    # Do not let a previous answer reveal the new combination.
    for pattern in [[1,2,4,8],[3,5,6,9,10,12],[7,11,13,14]]:
        _answers.append(pattern[_rng.randi_range(0,pattern.size()-1)])
    attempts=0
    help=false
    message_left=.0
    _address()
    _round(0)

func _round(n: int) -> void:
    round_no=n
    target=_answers[n]
    answer=0
    reference=true
    channel=0
    _cue(n)
    _noise("taste",1.+.09*n)

func _compare() -> void:
    if not answer:
        _say("Wähle erst eine Spur mit 1–4.",true)
        return
    attempts+=1
    if answer!=target:
        reference=true
        _noise("klick",.74)
        _say("Fast. Hör noch mal auf Maliks Spuren.",true,2.4)
    elif round_no<2:
        _round(round_no+1)
        _say("Genau! Jetzt sind es %d Spuren."%(round_no+1))
    else:
        _leave_quiz()
        if crate.best==0 or attempts<crate.best:
            crate.best=attempts
        if not crate.awarded and not owns():
            crate.awarded=true
            _take(true)
        else:
            crate.write(game.jobs.vinyl)
            game.jobs.changed()
            _noise("fach")
            _say("Geschafft!   %d Versuche   ·   Bestwert %d"%[attempts,crate.best],false,4.)

func _leave_quiz() -> void:
    panel=_previous
    message_left=.0
    _noise("taste")

func _quiz_key(k: Key) -> void:
    match k:
        KEY_Q:
            _leave_quiz()
        KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT:
            channel=wrapi(channel+(-1 if k in [KEY_LEFT,KEY_UP] else 1),0,4)
        KEY_C:
            help=not help
        KEY_F:
            reference=not reference
            _noise("taste")
        KEY_ENTER,KEY_KP_ENTER,KEY_E:
            _compare()
        KEY_SPACE,KEY_1,KEY_2,KEY_3,KEY_4:
            if k!=KEY_SPACE:
                channel=k-KEY_1
            answer^=1<<channel
            reference=false
            message_left=.0
            _noise("klick",1.+channel*.073)

func key(k: Key) -> void:
    if not active:
        return
    if not _valid() or k in [KEY_ESCAPE,KEY_P]:
        finish()
        return
    if confirm:
        if k in [KEY_ENTER,KEY_KP_ENTER,KEY_E]:
            _take()
        elif k in [KEY_SPACE,KEY_F,KEY_Q,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
            confirm=false
            _noise("klick")
        return
    if panel==QUIZ:
        _quiz_key(k)
        return
    match k:
        KEY_ENTER,KEY_KP_ENTER,KEY_E:
            _take()
        KEY_F:
            _switch_panel()
        KEY_Q:
            _quiz()
        KEY_A,KEY_D:
            var delta:=1 if k==KEY_D else -1
            _wanted_stroke=false
            if panel==MIX:
                audio.scratch(delta,game.volume)
            else:
                _shift(delta)
        KEY_LEFT,KEY_RIGHT:
            var delta:=1 if k==KEY_RIGHT else -1
            if panel==BROWSE:
                var pos:=entries.find(selection)
                _select(entries[wrapi(pos+delta,0,entries.size())],delta)
            else:
                _cue(wrapi(band()+delta,0,6))
                _noise("nadel")
        KEY_UP,KEY_DOWN:
            var delta:=1 if k==KEY_DOWN else -1
            if panel==BROWSE:
                _bin(delta)
            else:
                channel=wrapi(channel+delta,0,4)
        KEY_1,KEY_2,KEY_3,KEY_4:
            if panel==BROWSE:
                _switch_panel()
            _toggle(k-KEY_1)
        KEY_SPACE:
            if panel==MIX:
                _toggle(channel)
            else:
                hold=not hold
                _noise("taste")
        KEY_C:
            if panel==MIX:
                pitch=wrapi(pitch+1,-2,3)
                _noise("klick",1.+pitch*.07)
        KEY_R:
            if panel==MIX:
                mix=Crate.FULL
                pitch=0
                _say("Alle sechs Rillen im Original.")
                _noise("taste")

func drive(dt: float,move: Vector2) -> bool:
    if not active:
        return false
    if not _valid():
        finish()
        return false
    if absf(move.x)<.24:
        _wanted_stroke=true
    elif _wanted_stroke and absf(move.x)>.68 and not confirm:
        _wanted_stroke=false
        if panel==MIX:
            audio.scratch(signi(roundi(move.x)),game.volume)
        elif panel==BROWSE:
            _shift(signi(roundi(move.x)))
    if hands:
        hands.walk(game.player,dt)
        _origin=game.player.global_position
    else:
        game.player.advance(dt,Vector3.ZERO,false,false,false,false)
    booth.frame(self)
    return true

func step(dt: float,_move: Vector2) -> void:
    if not active:
        return
    elapsed+=dt
    changed+=dt
    message_left=maxf(.0,message_left-dt)
    ticket_left=maxf(.0,ticket_left-dt)
    punch=maxf(.0,punch-dt)
    if not hold:
        var rpm:=45. if selection%3==2 and selection not in [11,17,23] else 100./3.
        turn=fmod(turn+dt*TAU*(rpm/60.)*(1.+pitch*.04),TAU)
    booth.animate(self)

func draw(display) -> void:
    if active:
        Ticket.draw(display,self)

func finish() -> void:
    if not active:
        return
    _last=selection
    audio.release()
    _draft.clear()
    confirm=false
    hold=false
    booth.release()
    _actor=null
    super.finish()
    sync()

func _remember() -> void:
    _resume_id=audio.selected
    _resume_time=audio.position()

func headphones() -> void:
    if active or crate.tape.is_empty():
        return
    worn=not worn
    sync()
    if worn:
        var row: Dictionary=crate.releases[crate.current]
        game.hud.notice("Kopfhörer · %s — %s    Y  Aus"%[row.artist,row.title],3.1)
    else:
        game.hud.notice("Kopfhörer aus",1.6)

func _inside() -> float:
    if _door.distance_squared_to(game.player.global_position)>93.:
        return .0
    var p: Vector3=_shop.affine_inverse()*game.player.global_position
    if absf(p.y)>2. or p.z< -6. or p.z>2.7 or absf(p.x)>6.89:
        return .0
    var square:=1.-smoothstep(.95,2.45,absf(p.x))
    var aisle:=1.-smoothstep(-2.8,2.7,p.z)
    return aisle*lerpf(1.,square,smoothstep(-1.7,.0,p.z))

func _radio() -> bool:
    var radio=game.funk
    return radio.station<radio.stations.size() and radio.stations[radio.station]=="nadelsteg"

func _routing() -> int:
    if active:
        return MONITOR
    if game.club.in_club or game.kaiser.active:
        return SILENCE
    if game.fahren.active:
        return TAPE if not crate.tape.is_empty() and _radio() else SILENCE
    if "wohnung" in game and game.wohnung.home and game.wohnung.stereo.playing:
        return HOME
    if worn and not crate.tape.is_empty():
        if game.gleis.music.selected>=0 or game.gleis.active:
            return SILENCE
        return TAPE
    return ROOM if _inside()>.0 else SILENCE

# Called by the city's existing audio sync, including menu transitions.
# Away from the store without headphones, return before looking at streams.
func sync() -> void:
    var dt:=clampf(game.elapsed-_clock,.0,.10)
    _clock=game.elapsed
    var paused: bool=game.screen!="play"
    if _held!=paused:
        _held=paused
        audio.pause(_held)
    if paused:
        return
    var path:=_routing()
    if path==SILENCE and not audio.playing:
        route=SILENCE
        return
    audio.sample()
    if route==TAPE and path!=TAPE:
        _remember()
    if path==SILENCE and game.fahren.active:
        # The next broadcast starts immediately on Y. A fading copy of
        # the previous song would play over its first drum hit.
        route=SILENCE
        audio.stop()
        return
    var desired:=-1
    var volume:=.0
    var bits:=Crate.FULL
    var speed:=1.
    match path:
        MONITOR:
            desired=selection
            bits=mix
            speed+=.04*pitch
            volume=.78
            if panel==QUIZ and band()!=round_no:
                _cue(round_no)
        TAPE:
            if route==TAPE and audio.ended:
                _resume_id=-1
                var index:=crate.tape.find(crate.current)
                crate.current=crate.tape[(index+1)%crate.tape.size()]
            desired=crate.current
            bits=crate.cuts[desired]
            speed+=.04*crate.speed[desired]
            # Match the four broadcast masters at the car speakers.
            # Their mean RMS is 0.116 at -12 dB, our mix is 0.122–0.144.
            volume=.53 if not game.fahren.active else .222
        HOME:
            var deck=game.wohnung.stereo
            if route==HOME and audio.ended: deck.finished()
            desired=deck.track
            bits=crate.cuts.get(desired,Crate.FULL)
            speed+=.04*crate.speed.get(desired,0)
            volume=deck.amplitude()
        ROOM:
            if game.elapsed-_last_visitor>20.:
                _room_id=_tip()
            elif route==ROOM and audio.ended:
                _room_id=(_room_id+11)%crate.releases.size()
            _last_visitor=game.elapsed
            desired=_room_id
            volume=.33*_inside()
    if game.funk.busy():
        var focus: float=game.funk.ducking() if game.funk.has_method("ducking") else 1.
        volume*=lerpf(1.,.25 if game.fahren.active else .32,focus)
    if desired>=0 and (audio.selected!=desired or audio.ended):
        var offset:=.0
        if path==TAPE and _resume_id==desired:
            offset=clampf(_resume_time,.0,crate.releases[desired].length-.04)
        var bar:=clampi(floori(offset*6./crate.releases[desired].length),0,5)
        audio.start(desired,(bits>>(4*bar))&15,speed,offset)
    route=path
    var part:=0
    if desired>=0:
        part=clampi(floori(audio.position()*6./crate.releases[desired].length+.00001),0,5)
    var mask: int=(bits>>(part*4))&15
    if path==MONITOR and panel==QUIZ:
        mask=target if reference else answer
    audio.tick(dt,mask,speed,volume,hold and path==MONITOR,game.volume)
