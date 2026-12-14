extends RefCounted
## Unterhaltungen laufen in Echtzeit. Der Gast, der Becher und der fliehende
## Taschendieb gehören zur Straße. Keine Auftragsmarken, kein eigenes Profil.
const Person=preload("res://street/leben_person.gd")
enum Kind {CAMP,SHIFT,LIGHT,KIOSK,FLIRT}
enum {OFF,CUP,DEBT,ARGUMENT,WORK,TERMS,PRIVATE,FIRE,CHASE,CAUGHT,END,SHOP,PLATE,WATCH,MEET,DANCE,DATE}
const PRICE:=6000
const WALLET:=2000
var game
var flirt:=preload("res://play/nachtleben_flirt.gd").new()
var kiosk:=preload("res://play/nachtleben_kiosk.gd").new()
var current
var state:=OFF
var active: bool:
    get: return state!=OFF
var runner: Person
var _rng: RandomNumberGenerator
var _time:=.0
var _lock:=.0
var _talk:=.0
var _gaze:=Vector3.INF
var _words:=""
var _choices:=[]
var _name:=""
var _cash:=0
var _warning:=false
var _bad_blood:=0
var _gossip_until:=.0
var has_bad_reputation: bool:
    get: return _bad_blood>0 or _gossip_until>game.elapsed

func setup(app,rng: RandomNumberGenerator) -> void:
    game=app
    kiosk.game=app
    _rng=rng

func _live(p) -> bool:
    return is_instance_valid(p) and not p.is_queued_for_deletion() and not p.down and not p.eliminated

func _owns_lead(distance:=4.) -> bool:
    return current and _live(current.lead) and current.lead._event==current.pose and current.lead._event_time>30. \
        and current.lead.global_position.distance_squared_to(game.player.global_position)<=distance*distance

func _pose(clip: String) -> void:
    var p: Person=current.lead
    if current.camp:
        clip="sit2" if clip in ["angry","shrug"] else "sit"
    current.pose=clip
    p.react(clip,3600.,Vector3.INF if current.camp else game.player.global_position)
    p.avatar.speak=.66
    p.avatar.smile=.4 if clip=="laugh" else .0
    p.avatar.anger=.62 if clip=="angry" else .0
    _gaze=game.player.global_position+Vector3.UP*1.56
    p.avatar.attention=_gaze

func _say(phase: int,words: String,answers: Array,clip: String="talk2") -> void:
    state=phase
    _words=words
    _choices=answers
    _time=5.1 if phase==END else 15.
    _lock=.24
    _talk=clampf(words.length()*.051,1.2,3.8)
    if current:
        _pose(clip)

func _end(line: String,pose: String="nod") -> void:
    _say(END,line,[],pose)

func stop() -> void:
    kiosk.refund()
    flirt.release(game.player)
    if current and is_instance_valid(current.lead) and not current.lead.is_queued_for_deletion():
        if current.lead.avatar.attention==_gaze:
            current.lead.avatar.attention=Vector3.INF
    if current and _live(current.lead) and current.lead._event==current.pose and current.lead._event_time>30.:
        current.lead.avatar.speak=.0
        current.lead.avatar.smile=.0
        current.lead.avatar.anger=.0
        current.idle=.4
        current.called=game.elapsed
    if state==CAUGHT and _live(runner) and runner._event=="hands_up":
        runner.flee(game.player.global_position,4.)
    current=null
    runner=null
    _cash=0
    state=OFF

func open(c,dispute: bool) -> void:
    current=c
    _name="%s  ·  %d"%[c.title,c.age]
    if c.camp:
        if c.robbed:
            _say(DEBT,"Du schon wieder. Das war mein ganzer verdammter Tag.",["Alles zurückgeben (%s)"%game.euro(c.robbed),"Pech gehabt"],"angry")
        elif c.donation and (c.hot or not kiosk.takeout):
            _end("Hakan macht den besten. Hast du noch alle Taschen voll?" if c.hot else "Gude! Schön, dich mal wieder hier zu sehen.", "laugh")
        else:
            var ask: String=[
                "Morgen hab ich ’nen Termin wegen der Wohnung. Heute penn ich hier.",
                "Zwei Euro für ’nen Kaffee? Schlafen kannste hier eh vergessen.",
                "Ich hab zwanzig Jahre im Bahnhof geputzt. Jetzt schmeißen sie mich raus.",
                "Mein Hund ist bei meiner Tochter. Hier draußen wär’s zu kalt."
            ][c.bed]
            var choices:=["2 € dalassen","Zuhören","Becher plündern"]
            if kiosk.takeout:
                choices.append("Kaffee geben")
            _say(CUP,ask,choices)
    elif c.kind==Kind.FLIRT:
        flirt.open(self)
    elif c.kind==Kind.KIOSK:
        _say(SHOP,"Kaffee? Oder ’nen Fünfer aufs nächste Nummernschild?",["Kaffee 2,50 €","Zwei für 4,50 €","Wetten"])
    elif dispute:
        c.client.avatar.speak=.0
        c.client.react("arms_crossed",3600.,c.lead.global_position)
        _say(ARGUMENT,"Der lässt mich nicht in Ruhe. Ich hab dreimal Nein gesagt.",["Hau ab, Alter!","Türsteher rufen","Typ abziehen"],"angry")
    elif c.kind==Kind.SHIFT:
        if c.refused or has_bad_reputation:
            _end("Ich weiß, was du hier abziehst. Verpiss dich.","angry")
        elif c.regular:
            _end("Feierabend. Meine letzte Bahn krieg ich heute noch.","wave")
        else:
            var line: String="Ich arbeite hier auf der Straße. Sex gibt’s für sechzig. Interesse?"
            if c.talked:
                line="Du kennst meine Ansage. Sechzig, und ich sag, was geht."
            elif c.title=="Elli":
                line="Ich steh hier aufm Strich, Schatz. Das ist kein Tinder-Date."
            elif c.title=="Sina":
                line="Sex? Sechzig. Wegbeschreibung zum Bahnhof? Die is umsonst."
            _say(WORK,line,["Konditionen?","Nur quatschen","Preis drücken"])
    else:
        var question: String="Haste kurz Feuer? Halt mal meine Kippe, ich find das Ding nicht."
        if _warning:
            _name+="    ·    Du kennst die Masche"
            question="Haste mal Feuer? Komm, ich brauch nur ’ne Sekunde."
        _say(FIRE,question,["Feuer geben","Hand festhalten" if _warning else "Abwimmeln","Ihn beklauen"])

func _shop(k: Key) -> void:
    if state==SHOP:
        if k==KEY_3:
            _say(PLATE,"Nächste Karre hier vorm Kiosk. Letzte Ziffer. Was sagste?",["5 € gerade","5 € ungerade"])
        elif kiosk.coffee(k==KEY_2):
            _end("Den zweiten kannste Wolle vorm Rouge bringen. Der friert sich einen ab." if k==KEY_2 else "Vorsicht, der ballert. Damit hab ich den Nachtdienst überlebt.")
    elif kiosk.bet(current.lead.global_position,current.yaw,k-KEY_1):
        _say(WATCH,"",[],"listen")
        _time=kiosk.WAIT+1.
        _talk=.0
        current.lead._towards=current.at+Vector2(sin(current.yaw),cos(current.yaw))
        current.lead.avatar.attention=Vector3.INF
        current.lead.avatar.speak=.0

func _cup(k: Key) -> void:
    if k==KEY_4 and kiosk.takeout:
        _warning=true
        kiosk.takeout=false
        current.donation=true
        current.camp.coffee.show()
        current.hot=true
        _end("Hakan hat wieder Zucker reingemacht, oder? Danke. Pass auf die Typen mit der Kippe auf.","laugh")
        return
    if state==DEBT:
        if k==KEY_1:
            if game.cash<current.robbed:
                game.hud.notice("Dafür fehlt dir gerade das Geld.",1.8)
                return
            game.earn(-current.robbed,"Bechergeld zurückgegeben")
            current.robbed=0
            current.camp.money.show()
            _bad_blood=maxi(0,_bad_blood-1)
            _end("Na also. Jetzt brauchste auch keine Absolution von mir.","shrug")
        else:
            _end("Verpiss dich, du armselige Sau.","angry")
        return
    if k==KEY_1:
        if game.cash<200:
            game.hud.notice("Für zwei Euro reicht’s gerade nicht.",2.)
            return
        game.earn(-200,"Zwei Euro für "+current.title)
        current.donation=true
        _warning=true
        _end("Danke. Fragt einer nach Feuer, halt seine Hand fest. Der klaut.","laugh")
    elif k==KEY_2:
        if current.talked:
            _end("Die Leute gucken immer durch mich durch. Du wenigstens nicht.")
        else:
            _end("Der mit der Kippe fragt nach Feuer und zieht dir die Börse. Pass auf.")
        current.talked=true
        _warning=true
    else:
        var coins:=mini(99999999-game.cash,_rng.randi_range(9,24)*25)
        if coins<=0:
            return
        current.robbed=coins
        _bad_blood+=1
        current.camp.money.hide()
        game.earn(coins,"Becher leergeräumt")
        _end("Vom Boden klauen. Ganz großes Kino, du Arschloch.","angry")
        for witness in game.leben.nearby(game.player.global_position,5.):
            if witness!=current.lead and not witness.busy and witness.flee_time<=.0:
                witness.react("angry",2.5,game.player.global_position)
                game.hud.caption("Passant","Ey! Ich hab dich gesehen. Ich ruf die Bullen!",2.7)
                game.ordnung.raise_heat(8.)
                break

func _argue(k: Key) -> void:
    if not _live(current.client) or current.client._event_time<=30. or current.client._event not in ["talk2","arms_crossed","angry"]:
        _end("Der ist schon weg. Ich brauch kurz Luft.","shrug")
        return
    var guest: Person=current.client
    current.client=null
    current.scene=.0
    current.quiet_until=game.elapsed+240.
    if k==KEY_3:
        _gossip_until=game.elapsed+180.
        current.refused=true
        game.earn(3000,"Dreißig für dein Schweigen")
        guest.flee(game.player.global_position,5.)
        game.hud.caption(current.title,"Du kassierst für den Scheiß auch noch? Hau bloß ab!",3.)
        game.ordnung.raise_heat(16.)
        stop()
    elif k==KEY_1 and guest.global_position.distance_to(game.player.global_position)<1.9 and _rng.randf()<.58:
        guest.react("push",1.14,game.player.global_position)
        game.funk.sound("hit")
        _end("Der spinnt doch! Alles gut bei dir?","talk2")
        game.ordnung.hurt(6)
    else:
        guest.flee(game.player.global_position,4.7)
        current.talked=true
        _end("Danke. Der trägt ’ne Uhr für fünf Mille und feilscht um zehn Euro.","laugh")

func _work(k: Key) -> void:
    if state==TERMS:
        if k==KEY_2:
            _end("Alles klar. Komm gut heim.")
        elif game.cash<PRICE:
            game.hud.notice("Du hast keine 60 € dabei.",1.9)
        else:
            current.regular=true
            game.earn(-PRICE,"Zimmer  ·  "+current.title)
            _say(PRIVATE,"Eine Weile später",[],"nod")
            _time=2.1
            _talk=.0
            game.player.play_event("nod",2.1)
        return
    if k==KEY_1:
        _say(TERMS,"Sechzig im Voraus. Mit Schutz. Kein Foto. Stopp heißt Stopp.",["60 € · aufs Zimmer (Szenensprung)","Doch nicht"],"arms_crossed")
    elif k==KEY_2:
        var line: String="Ich fahr nach der Schicht heim nach Offenbach. Da ruft mich keiner Süße."
        if current.talked:
            line="Das sind meine Arbeitsklamotten. Zu Hause trag ich Eintracht und Jogginghose."
        elif current.title=="Elli":
            line="Ich spar für meinen Meisterbrief. Friseurin. Und nein, ich schneid dir nix."
        elif current.title=="Sina":
            line="Taunus runter bis zum Ende. Wenn du bei den Bürotürmen bist, war’s falsch."
        current.talked=true
        _end(line,"laugh")
    else:
        current.refused=true
        _end("Du willst ficken und fragst nach Rabatt? Bin ich der verdammte Aldi?","angry")

func _fire(k: Key) -> void:
    var p: Person=current.lead
    if k==KEY_2:
        if _warning:
            _end("Aua, lass los! Scheiße. Wer hat dir das gesteckt?","hands_up")
        else:
            _end("Dann halt nicht. Frankfurt, Stadt der Nächstenliebe.","shrug")
        return
    if game.cash<=0 and k==KEY_1:
        _end("Nicht mal Kleingeld. Du bist ja noch ärmer dran als ich.","laugh")
        return
    current.cooldown=game.elapsed+150.
    current.lead=null
    current=null
    p.avatar.attention=Vector3.INF
    p.avatar.speak=.0
    if k==KEY_3:
        p.react("angry",2.,game.player.global_position)
        game.earn(1800,"Seine Börse gezogen")
        game.hud.caption(_name,"Du bescheißt mich mit meiner eigenen Nummer?!",2.9)
        game.ordnung.raise_heat(13.)
        stop()
        return
    _cash=mini(WALLET,game.cash)
    game.earn(-_cash,"Deine Börse ist weg!")
    runner=p
    runner.flee(game.player.global_position,11.)
    # Pick a long, clear pavement stretch for the first sprint. The general
    # escape AI would otherwise often turn straight into a shopfront here.
    var away: Vector2=(runner.pos-Vector2(game.player.global_position.x,game.player.global_position.z)).normalized()
    var best:=-INF
    for j in 64:
        var dir:=Vector2.from_angle(j*TAU/64.)
        for length: float in [21.,15.,10.,6.]:
            var target:=runner.pos+dir*length
            var score:=length+dir.dot(away)*4.
            if score<=best:
                break
            if game.leben.ways.clear(runner.pos,target,6,false):
                runner.route=PackedVector2Array([target])
                runner.cursor=0
                runner.progress=runner.pos
                best=score
                break
    state=CHASE
    _lock=.95
    _time=10.5
    game.hud.caption(_name,"Danke, Schätzche! Und tschüss!",2.)

func _reachable() -> bool:
    if not _live(runner) or runner.global_position.distance_to(game.player.global_position)>2.14:
        return false
    var ray:=PhysicsRayQueryParameters3D.create(game.player.global_position+Vector3.UP*1.35,runner.global_position+Vector3.UP*1.35,1)
    return game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _grab() -> void:
    if not _reachable() or runner.busy:
        return
    runner.react("hands_up",10.,game.player.global_position)
    runner.avatar.speak=.71
    game.earn(_cash,"Börse zurück")
    _cash=0
    _say(CAUGHT,"Hier, nimm dein Geld. Jetzt lass mich gehen, Mann!",["Laufen lassen","Noch 25 € nehmen","Eine scheuern"])
    _time=8.

func _caught(k: Key) -> void:
    if k==KEY_2:
        game.earn(2500,"Sein Geld eingesteckt")
        game.ordnung.raise_heat(12.)
    elif k==KEY_3:
        runner.react("stumble",.92,game.player.global_position,.26)
        game.player.play_event("punch",.74)
        game.funk.sound("hit")
        game.ordnung.raise_heat(9.)
    stop()

func key(k: Key,free: bool) -> bool:
    if k==KEY_E:
        if state==CHASE:
            game.hud.notice("Mit deiner Börse abgehauen",2.)
        stop()
        return true
    if not free or not active:
        return false
    if k==KEY_B:
        return true
    if k not in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_7]:
        return false
    if _lock>.0:
        return true
    if state==CHASE:
        if k==KEY_7:
            _grab()
        return true
    if k==KEY_7 and state==END:
        stop()
        return true
    if k<KEY_1 or k-KEY_1>=_choices.size():
        return true
    if state==CAUGHT:
        if _reachable() and runner._event=="hands_up":
            _caught(k)
        else:
            stop()
        return true
    if not _owns_lead():
        stop()
        return true
    match state:
        CUP,DEBT: _cup(k)
        SHOP,PLATE: _shop(k)
        MEET,DANCE,DATE: flirt.choose(self,k)
        ARGUMENT: _argue(k)
        WORK,TERMS: _work(k)
        FIRE: _fire(k)
    return true

func tick(dt: float,free: bool) -> void:
    if not active:
        return
    _time-=dt
    _lock=maxf(.0,_lock-dt)
    _talk-=dt
    if state==WATCH and free:
        if not _owns_lead(10.):
            stop()
            return
        var result:=kiosk.tick(dt)
        if result!="":
            _end(result,"laugh")
        return
    if state==DANCE and free:
        if not _owns_lead():
            stop()
        else:
            flirt.tick(self,dt)
        return
    if state==PRIVATE and free and _time<=.0 and _owns_lead():
        _end("Pass auf dich auf. Und mach leise die Tür zu.")
        return
    if not free or _time<=.0:
        if state==CHASE:
            game.hud.notice("Mit deiner Börse abgehauen",2.)
        stop()
        return
    if state in [CHASE,CAUGHT]:
        if not _live(runner) or (state==CAUGHT and (runner._event!="hands_up" or not _reachable())):
            stop()
        elif state==CAUGHT and _talk<=.0:
            runner.avatar.speak=.0
        return
    if not _owns_lead():
        stop()
        return
    var lead: Person=current.lead
    _gaze=game.player.global_position+Vector3.UP*1.56
    lead.avatar.attention=_gaze
    if not current.camp:
        lead._towards=Vector2(game.player.global_position.x,game.player.global_position.z)
    if _talk<=.0:
        lead.avatar.speak=.0
        if current.pose in ["talk","talk2","laugh"]:
            current.pose="listen"
            lead.react("listen",3600.,game.player.global_position)
            lead.avatar.smile*=.48

func draw(d) -> void:
    if state==DANCE and _choices.is_empty():
        return
    if state==WATCH:
        var choice:="Gerade" if kiosk._pick==0 else "Ungerade"
        d.center("%s  ·  Nächstes Kennzeichen  ·  %d s   [E] Abbrechen"%[choice,ceili(kiosk.remaining)],d.size.y*.765,17,d.AMBER,true,true)
        return
    if state==PRIVATE:
        var alpha:=smoothstep(.0,.44,minf(_time,2.1-_time))
        d.draw_rect(Rect2(Vector2.ZERO,d.size),Color(.015,.005,.01,alpha))
        if alpha>.9:
            d.center("Eine Weile später",d.size.y*.51,19,d.LIGHT,true)
        return
    if state==CHASE:
        if not _live(runner):
            return
        var distance:=roundi(runner.global_position.distance_to(game.player.global_position))
        var tip:="Dieb stellen  ·  [7]" if _lock<=.0 and _reachable() else "Dieb  ·  %d m     Sprint mit Umschalt"%distance
        d.center(tip,d.size.y*.68,18,d.AMBER,true,true)
        return
    var line:="„"+_words+"“"
    var keys:=""
    for i in _choices.size():
        keys+="[%d]  %s      "%[i+1,_choices[i]]
    keys+="[E]  Gehen"
    var w:=maxf(415.,maxf(d.width(line,16,true),d.width(keys,15,true))+34.)
    var pos:=Vector2((d.size.x-w)*.5,d.size.y*.864-96. if d._caption_left<=.0 else d.size.y*.68).round()
    d.draw_rect(Rect2(pos,Vector2(w,96.)),Color("0b161df4"))
    d.words(_name,pos+Vector2(17,23),14,d.AMBER,true)
    d.words(line,pos+Vector2(17,50),16,d.LIGHT,true)
    d.words(keys,pos+Vector2(17,80),15,d.AQUA,true)
