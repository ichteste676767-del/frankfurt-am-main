extends RefCounted
## Fünfer-Poker. Ein Bube, eine Dame, ein König. Die dritte Karte bleibt liegen.
## Nur der Grundeinsatz wird vorab bezahlt. Nachlegen und Aufdecken sind atomar.
const Crowd=preload("res://street/leben.gd")
const Quarter=preload("res://play/nachtleben_viertel.gd")
const DateGuest=preload("res://play/nachtleben_rouge.gd")
var folgen:=preload("res://play/nachtleben_folgen.gd").new()
var viertel: Quarter
var date: DateGuest
const ADULTS:=["banker","buero","leder","brille","rentner","oma","bau","studentin","gruen","pulli","tuch","jogger"]
const CARDS:=["Bube","Dame","König"]
const STAKE:=500
const LIMIT:=4
enum {OFF, OFFER, CHECK, BET, RESULT, FLIRT, ANSWER}

var game
var phase:=OFF
var active: bool:
    get: return phase!=OFF
var _rng:=RandomNumberGenerator.new()
var _who
var _card:=preload("res://play/nachtleben_karte.gd").new()
var _target_eye:=Vector3.INF
var _stamp:=.0
var _history:={}
var _read: Dictionary
var _mine:=0
var _other:=0
var _line:=""
var _clip:=""
var _left:=.0
var _talk:=.0
var _wait:=.0
var _swapped:=false
var _invited:=false

func setup(app) -> void:
    game=app
    if game.manual:
        _rng.seed=769
    else:
        _rng.randomize()
    game.departing.connect(reset)
    preload("res://play/nachtleben_rougephysik.gd").setup(app.club)
    folgen.setup(app)
    if "leben" in app and app.leben is Crowd:
        viertel=Quarter.new()
        viertel.setup(app)
        viertel.story.flirt.invite.connect(_arrange)

func interlocutor() -> Crowd.Person:
    if active and _owns_pose():
        return _who
    if viertel:
        var scene:=viertel.story
        if viertel.kiez.joined:
            return viertel.kiez.interlocutor()
        if scene.state not in [scene.WATCH,scene.DANCE,scene.PRIVATE] and scene._owns_lead():
            return scene.current.lead
        if scene.state==scene.CAUGHT and scene._live(scene.runner):
            return scene.runner
    return null

func _street() -> bool:
    return game.screen=="play" and game.player.state=="foot" and not game.fahren.active \
        and not game.club.in_club and not game.lens_scope.engaged and not game.sprueche.active \
        and game.ordnung.level()==0 and not is_instance_valid(game.encounter.speaking)

func _candidate() -> bool:
    var p=game.encounter.near
    if game.hide_hud or not is_instance_valid(p) or p.is_queued_for_deletion() or p.busy or p.flee_time>0.:
        return false
    var hour: float=game.city.weather.hours
    return (hour>=18. or hour<5.) and game.prompt=="Grüßen" and _street() \
        and p.person_id in ADULTS and Crowd.quarter(p.pos) and not p.eliminated \
        and _history.get(p.uid,{}).get("until",.0)<=game.elapsed

func _owns_pose() -> bool:
    return is_instance_valid(_who) and not _who.is_queued_for_deletion() and not _who.down \
        and not _who.eliminated and _who.busy and _who._event==_clip and _who.flee_time<=.0 and _who.avatar._fade_start==_stamp

func _present() -> bool:
    return _owns_pose() and _street() and _who.global_position.distance_squared_to(game.player.global_position)<10.24

func _react(clip: String,words: String,seconds: float) -> void:
    _clip=clip
    _line=words
    _talk=clampf(words.length()*.054,.75,2.4)
    _left=seconds
    _wait=.24
    _who.react(clip,seconds+.5,game.player.global_position)
    _stamp=_who.avatar._fade_start
    _who.avatar.speak=.62
    _who.avatar.smile=.46 if clip=="laugh" else .09

func reset() -> void:
    if not active:
        return
    if phase in [CHECK,BET]:
        _read.folds+=1
        game.hud.notice("Ausgestiegen  ·  Fünfer weg",2.)
    _card.discard()
    if is_instance_valid(_who) and _who.avatar.attention==_target_eye:
        _who.avatar.attention=Vector3.INF
    if _owns_pose():
        _who.avatar.smile=.0
        _who.release()
    _who=null
    phase=OFF

func _invite() -> void:
    if viertel:
        viertel.clear_call()
    _who=game.encounter.near
    game.encounter.near=null
    game.prompt=""
    if not _history.has(_who.uid) or _history[_who.uid].hands>=LIMIT:
        if _history.size()>=48:
            _history.erase(_history.keys()[0])
        var asked: bool=_history.get(_who.uid,{}).get("asked",false)
        _history[_who.uid]={"hands":0,"folds":0,"caught":0,"until":.0,"nerve":_rng.randf_range(-.19,.19),"asked":asked,"tricks":0}
    _read=_history[_who.uid]
    phase=OFFER
    var line: String="Fünfer pro Nase. Die höhere Karte sticht." if _read.nerve>0. else "Eine Karte für jeden. Höhere gewinnt."
    if _read.caught>0:
        line="Na, verkaufste mir wieder ’nen Buben?"
    elif _read.folds>0:
        line="Diesmal bleibste drin, ja?"
    _react("talk2",line,13.)

func _deal() -> void:
    if game.cash<STAKE:
        reset()
        game.hud.notice("Komm mit ’nem Fünfer wieder.",2.)
        return
    _swapped=false
    _read.hands+=1
    if _read.hands>=LIMIT:
        _read.until=game.elapsed+90.
    game.earn(-STAKE,"Fünfer-Poker  ·  Einsatz")
    game.funk.sound("checkpoint")
    _mine=_rng.randi_range(0,2)
    _other=(_mine+_rng.randi_range(1,2))%3
    # The opponent knows only their own card, their temperament and past plays.
    var bluff: float=.29+_read.nerve+.16*_read.folds
    var chance: float=[minf(.86,bluff),.18+_read.nerve*.6,.81][_other]
    phase=BET if game.cash>=STAKE and _rng.randf()<chance else CHECK
    if phase==BET:
        # A tell is evidence, never proof. A strong hand can feign nerves too.
        var twitch: bool=_rng.randf()<[.72,.44,.23][_other]
        _react("shrug" if twitch else "nod","Ach, scheiß drauf. Noch ’n Fünfer." if twitch else "Leg fünf drauf. Oder kneifste?",18.)
    else:
        _react("listen","Zeig her, wenn du willst." if _read.hands%2 else "Ich schieb. Was machst du?",18.)

    _card.deal(_who.avatar,_clip=="shrug")

func _play(first: bool) -> void:
    var bet:=phase==BET
    var extra: bool=first if bet else not first
    if extra and game.cash<STAKE:
        game.hud.notice("Zum Nachlegen fehlen dir 5 €.",1.6)
        return
    var folded:=bet and not first
    var passed:=false
    if extra and not bet:
        var call: float=[0.,clampf(.42+_read.nerve+.29*_read.caught,.1,.97),1.][_other]
        passed=_rng.randf()>=call
    var won:=passed or (not folded and _mine>_other)
    var amount:=STAKE*(2 if extra and not passed else 1)
    var line: String
    if folded:
        _read.folds+=1
        line="Mit ’nem Buben! Du hättest mich gehabt." if _other==0 else "Danke für den Fünfer."
    elif passed:
        line="Die zehn riskier ich heut nicht." if _other==1 else "Leck mich. Ich bin raus."
    elif won:
        line="Mist. Hast mich durchschaut." if bet and _other==0 else "Ei, verdammt. Der geht an dich."
    elif not bet and extra and _mine==0:
        _read.caught+=1
        line="Mit ’nem Buben dicke Backen machen? Süß."
    else:
        line="Danke. Reicht fast für die Miete. Pro Minute." if _read.hands%2 else "Der nächste Schoppe geht auf dich."
    phase=RESULT
    # The ante is already off the balance. Only charge the second five on a called loss.
    var net:=amount if won else -amount
    var change:=clampi(STAKE+net,-game.cash,99999999-game.cash)
    if change!=0:
        game.earn(change,"Fünfer-Poker")
    var delta:=change-STAKE
    var outcome: String=("Du passt" if folded else "Gegenüber passt" if passed else "Aufgedeckt")
    outcome+="  ·  "+("+" if delta>0 else "−" if delta<0 else "")+game.euro(absi(delta))
    game.hud.notice(outcome,2.1)
    _react("shrug" if won else "laugh",line,7.)
    _card.reveal(CARDS[_other].left(1))

func _cheat() -> void:
    # Swap with the undealt card once. A nervous opponent is easier to fool.
    var risk:=.22 if _clip=="shrug" else .45
    risk+=.18*_read.tricks
    _read.tricks+=1
    _swapped=true
    if _rng.randf()>=risk:
        _mine=3-_mine-_other
        _wait=.32
        game.funk.sound("wechsel")
        game.hud.notice("Karte vertauscht  ·  Jetzt hast du "+CARDS[_mine],1.9)
        return
    var person=_who
    _read.until=game.elapsed+120.
    phase=RESULT
    reset()
    if _rng.randf()<.5 and person.global_position.distance_to(game.player.global_position)<2.35:
        person.react("punch",.84,game.player.global_position)
        person.avatar.anger=.91
        game.hud.notice("Beim Zinken erwischt  ·  Schelle kassiert  ·  −5 €",2.8)
        game.say_line("nb_wehr_aus_w" if person.avatar.model.info.female else "nb_wehr_m1",2)
        game.funk.sound("hit")
        game.ordnung.hurt(9)
    else:
        person.flee(game.player.global_position,6.)
        game.ordnung.raise_heat(14.)
        game.hud.notice("Karten gezinkt  ·  Polizei gerufen  ·  −5 €",3.)
        game.hud.caption("","Ey, der Trick zieht hier am Kaisersack seit ’98 nicht mehr!",3.)

func _flirt() -> void:
    # Interest is independent of winnings. One approach per person, including after a no.
    _card.discard()
    _read.asked=true
    _invited=false
    var angry: bool=game.encounter._teased.get(_who.uid,"")=="angry"
    if angry or _rng.randf()<.27:
        phase=ANSWER
        _react("shrug","Erst anpöbeln, jetzt ficken? Verpiss dich." if angry else "Ich zock hier. Lass die Anmache.",5.)
        return
    phase=FLIRT
    _react("laugh","Du guckst mir dauernd auf den Mund. Was isses?",10.)

func _answer(direct: bool) -> void:
    phase=ANSWER
    _invited=_rng.randf()<(.47 if direct else .82)
    if _invited:
        _react("laugh","Geiler wär’s schon. Erst ’n Drink im Rouge." if direct else "Ja. Aber drüben im Rouge. Hier kennt mich jeder.",8.)
    else:
        _react("shrug","Ficken? Du hast ja nicht mal meinen Namen gefragt." if direct else "Nee. Flirten reicht mir grad.",5.)

func _arrange(who,first_name: String) -> void:
    if game.club is Node and is_instance_valid(game.club.hall):
        if is_instance_valid(date):
            date.queue_free()
        date=DateGuest.new()
        date.invite(game,who,first_name=="" and _read.caught>0,first_name)
    game.nav.choose(9)
    game.hud.notice("Links an der Bar  ·  6 Minuten Zeit  ·  K zum Rouge",3.6)

func key(k: Key) -> bool:
    if not active:
        if viertel and viertel.key(k):
            return true
        if k!=KEY_7 or not _candidate() or not game.encounter._visible(game.encounter.near):
            return false
        _invite()
        return true
    if not _present():
        reset()
        return false
    if k==KEY_E:
        reset()
        return true
    if game.hide_hud and k in [KEY_7,KEY_1,KEY_2,KEY_3,KEY_4]:
        return true
    if k==KEY_B:
        return true
    if k not in [KEY_7,KEY_1,KEY_2,KEY_3,KEY_4]:
        return false
    if _wait<=.0:
        if k==KEY_7 and phase in [OFFER,RESULT] and _read.hands<LIMIT:
            _deal()
        elif k==KEY_3 and phase in [CHECK,BET] and not _swapped:
            _cheat()
        elif k==KEY_4 and phase==RESULT and not _swapped and not _read.asked:
            _flirt()
        elif k in [KEY_1,KEY_2] and phase==FLIRT:
            _answer(k==KEY_2)
        elif k==KEY_7 and phase==ANSWER and _invited:
            _arrange(_who,"")
            reset()
        elif k in [KEY_1,KEY_2] and phase in [CHECK,BET]:
            _play(k==KEY_1)
    return true

func tick(dt: float) -> void:
    folgen.tick(dt)
    if viertel:
        viertel.tick(dt,active)
    if not active or game.screen!="play":
        return
    _left-=dt
    if _left<=.0 or not _present():
        reset()
        return
    _talk-=dt
    _wait=maxf(.0,_wait-dt)
    _who.avatar.speak=.62 if _talk>0. else .0
    var p: Vector3=game.player.global_position
    _who._towards=Vector2(p.x,p.z)
    _target_eye=p+Vector3.UP*1.56
    var thinking:=phase in [CHECK,BET] and _left<17.58 and _left>(16.5 if _clip=="shrug" else 17.12)
    if thinking and is_instance_valid(_card.paper):
        _target_eye=_card.paper.global_position
    _who.avatar.attention=_target_eye
    if _talk<=.0 and _clip in ["talk2","laugh"]:
        _clip="listen"
        _who.react(_clip,_left+.5,p)
        _who.avatar.smile*=.48
        _stamp=_who.avatar._fade_start
        _card.resume()
    # Don't let a second pedestrian steal the interaction while cards are out.
    if is_instance_valid(game.encounter.near):
        game.encounter.near=null
        if game.prompt in ["Grüßen","Nach dem Weg fragen"]:
            game.prompt=""

func draw_overlay(d) -> void:
    folgen.draw_overlay(d)
    if not active:
        if viertel and viertel.draw(d):
            return
        if _candidate() and d._caption_left<=.0:
            var at:=Vector2(d.size.x*.5+86.,d.size.y*.822)
            d._key("7",at,d.AMBER)
            d.words("Fünfer-Poker",at+Vector2(34.,0.),16,d.LIGHT,true,true)
        return
    var title:="FÜNFER-POKER    ·    Bube < Dame < König"
    var keys:="[7]  5 € setzen     ·     Max. 10 € Verlust     ·     [E]  Nein"
    if phase==RESULT:
        title="Du  %s      /      Gegenüber  %s"%[CARDS[_mine],CARDS[_other]]
        keys="[7]  Nochmal 5 €" if _read.hands<LIMIT else "Letzte Hand"
        if not _swapped and not _read.asked:
            keys+="      [4]  Anmachen"
        keys+="      [E]  Gehen"
    elif phase in [FLIRT,ANSWER]:
        title="BAHNHOFSVIERTEL    /    NACH DEM SPIEL"
        if phase==FLIRT:
            keys="[1]  Darf ich dich küssen?    [2]  Ich will dich im Bett.    [E]  Weg"
        else:
            keys="[7]  An der Bar treffen      [E]  Gehen" if _invited else "[E]  Gehen"
    elif phase in [CHECK,BET]:
        title="Du  %s    ·    Bube < Dame < König    ·    %d € im Pott"%[CARDS[_mine],15 if phase==BET else 10]
        keys="[1]  Mitgehen 5 €    [2]  Passen" if phase==BET else "[1]  Zeigen    [2]  +5 €"
        if game.cash<STAKE:
            keys="[1]  Aufdecken" if phase==CHECK else "[2]  Passen (−5 €)"
        if not _swapped:
            keys+="    [3]  Zinken!"
        keys+="    [E]  Raus −5 €"
    var speech:="„"+_line+"“"
    var width:=maxf(510.,32.+maxf(d.width(keys,15,true),d.width(speech,18,true)))
    var pos:=Vector2((d.size.x-width)*.5,d.size.y*.67).round()
    d.draw_rect(Rect2(pos,Vector2(width,101.)),Color("0b161df4"))
    d.words(title,pos+Vector2(16,23),15,d.AMBER,true)
    d.words(speech,pos+Vector2(16,53),18,d.LIGHT,true)
    d.words(keys,pos+Vector2(16,83),15,d.AQUA,true)
    if phase in [OFFER,CHECK,BET]:
        d.draw_rect(Rect2(pos+Vector2(0,98),Vector2(width*_left/(13. if phase==OFFER else 18.),3.)),d.AMBER)
