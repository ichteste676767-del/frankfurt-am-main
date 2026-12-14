extends RefCounted
## Only the main camera is used. Visiting the stage never teleports the
## player into the scenery, nor does it interrupt a dancer's choreography.
const Battle=preload("res://club/parkett.gd")
const Petals=preload("res://club/rosen.gd")
const NAMES:=["Samira","Amara","Jade","Nadia"]
const REPLIES:=[
    ["samira_1wpg2zg","samira_1ukkgz9","samira_x6i8s0","samira_cjty6y"],
    ["rl_amara_1","rl_amara_2","rl_amara_3"],
    ["rl_jade_2","rl_jade_1","rl_jade_3"],
    ["rl_nadia_2","rl_nadia_3","rl_nadia_1"]]
const GREETING:=["samira_dfx260","rl_amara_3","rl_jade_3","rl_nadia_3"]
const THANKS:=["samira_1us6aqt","rl_amara_2","rl_jade_1","rl_nadia_2"]
const WARDROBE:=["Bordeaux","Champagner","Ultraviolett"]
const SHOWS:=["Samt & Seide","Copa am Main","Neon Noir","Mitternachtsrot"]
# First two exchanges in the loge, then one callback for each tone.
# These lines use subtitles. Don't assign an unrelated voice clip to them.
const PRIVATE:=[
    [
        [["Ich wollte nach einem Drink wieder raus.","Dafür sitzt du verdammt bequem."],
         ["Gibt’s das Lächeln auch nach Feierabend?","Kommt drauf an, wer dann noch wach ist."]],
        [["Ich bleib wegen dir.","Dann schau mich an. Ich sag dir, wann du blinzeln darfst."],
         ["Die Skyline ist schon ganz nett.","Ja? Wie viele Fenster hat der Turm hinter mir?"]],
        [["Jetzt bin ich doch rot geworden.","Gut. Diesmal lag’s wohl kaum am Licht."],
         ["Du hast mich eben fast aus dem Takt gebracht.","Fast? Scheiße. Dann muss ich wohl noch mal ran."]]
    ],[
        [["Ich mag, wie du mich ansiehst.","Und du hältst den Blick. Das trauen sich die wenigsten."],
         ["Hier drin ist es heißer als in Rio.","In Rio hättest du längst mitgetanzt."]],
        [["Darf ich näher ran?","Bleib sitzen, Schätzche. Die nächsten zwei Takte gehören dir."],
         ["Ich könnte dir den Hüftschwung zeigen.","Mit den Schuhen? Du hast Nerven. Gefällt mir."]],
        [["Jetzt hab ich die letzte Bahn verpasst.","Dann gibt’s Kaffee in der Kaiserstraße. Schwarz, zwei Zucker."],
         ["Wetten, du kriegst mich nicht zum Tanzen?","Du wippst doch schon mit dem Knie. Ich hab gewonnen."]]
    ],[
        [["Du machst mich nervös, Jade.","Gut. Dann sparen wir uns den Anmachspruch."],
         ["Ist die kalte Schulter im Preis drin?","Die gibt’s gratis. Für die andere musst du mich zum Lachen bringen."]],
        [["Ich will wissen, was du gerade denkst.","Dass du schöner aussiehst, wenn du mal kurz die Klappe hältst."],
         ["Ich kann auch schweigen.","Beweis es. Bis der Bass wieder einsetzt."]],
        [["So still war ich lange nicht mehr.","Hab ich gemerkt. Du hast sogar kurz aufgehört zu atmen."],
         ["Du hast gerade gelächelt.","Erzähl das bloß keinem. Ich hab hier einen Ruf zu verlieren."]]
    ],[
        [["Du wolltest was Gescheites hören. Ich hab dich vermisst.","Frech. Wir kennen uns seit zehn Sekunden."],
         ["Sind meine zehn Sekunden schon um?","Seit acht Sekunden. Aber der Blick rettet dich."]],
        [["Ich würd dich gern küssen.","Heute wird nur getanzt. Den Rest darfst du dir vorstellen."],
         ["Du willst doch, dass ich rot werde.","Bei dem Licht? Ich will sehen, wie du nach Worten suchst."]],
        [["Du gehst mir heute Nacht nicht mehr aus dem Kopf.","Dann hat sich das verdammte Korsett wenigstens gelohnt."],
         ["Und wenn ich jetzt aufstehe?","Dann versperrst du dir die beste Aussicht in Frankfurt."]]
    ]
]
const TIP:=500
const PRICES:=[6000,14000,10000,8000]
const Reel=preload("res://club/rouge.gd")
var reel: Reel
var _missing:=-1
var game
var club
var battle:=Battle.new()
var petals: Petals
var star:=-1
var booking:=false
var _filming:=false
var _headshots: Array[Texture2D]=[]
var _shortfall:=.0
var _intro_spoken:=false
var _before_mode:=0
var _before_view:=Vector3.ZERO
var _subject:=""
var _aim:=Vector3.ZERO
var _shot_time:=.0
var _flirt_wait:=.0
var _answer_at:=.0
var _answer_to:=-1
var _exchange:=Vector2i.ZERO
var _tease:=false
var _private_caption:=""
var _lines:=[0,0,0,0]
var _speech: Dictionary={}
var _tip_wait:=.0
var _tips:=0
var _banter:=.0
var _round:=0
var _latency:=.0
var _rhythm:=.0
var _last_style:=0

func setup(room) -> void:
    club=room
    game=room.game
    for artist: String in NAMES:
        _headshots.append(room.assets.texture(artist.to_lower()+"_licht"))
    _speech=JSON.parse_string(FileAccess.get_file_as_string("res://content/club/stimmen.json"))
    petals=Petals.new()
    club.add_child(petals)
    reel=Reel.new()
    club.add_child(reel)
    _latency=.0 if game.manual else AudioServer.get_output_latency()

func enter() -> void:
    _rhythm=club._time
    _banter=13.
    _tip_wait=.0
    _flirt_wait=.0
    game.say_line("host_2" if _round%2==0 else "host_4",1)
    _round+=1

func leave() -> void:
    _close_booking()
    end_view()
    end_dance()
    petals.hide()
    _answer_to=-1
    _answer_at=.0
    game.funk.end_speech(_speech)

func solo(switched_on: bool) -> void:
    if _private_caption!="" and game.hud._words==_private_caption:
        game.hud.caption("","",.0)
    _private_caption=""
    _exchange=Vector2i.ZERO
    _answer_to=-1
    petals.hide()
    _banter=12.
    game.funk.end_speech(_speech)
    if switched_on:
        club.salon.style=mini(2,club.salon.artist) if club.salon.artist<3 else 0
        club.salon.performer.stage_costume(club.salon.artist)
        _tip_wait=.0
        _flirt_wait=.0
        game.say_line(GREETING[club.salon.artist],2)

func start_dance() -> void:
    if battle.running:
        return
    # Keep the player at the current mark when already on the dance floor.
    if club._context()!="dance":
        var at: Vector3=club.ORIGIN+Vector3(.0,.04,4.87)
        game.player.warp(at,PI)
        game.camera.reset()
    game.player.play_event("dance2",13.)
    club._dance=true
    battle.start(_rhythm)
    game.hud._timer=.0
    _answer_to=-1
    _banter=16.
    _subject=game.player.subject
    game.say_line("club_dj1",2)
    club._encore=2.1
    club.guests[3].play("dance2",.33,.88,true)
    club.guests[4].play("dance2",.25,.97,true)

func end_dance() -> void:
    if not club._dance:
        return
    club._dance=false
    battle.running=false
    if game.player.avatar.clip=="dance2":
        game.player.social_lock=.0
        game.player.avatar.play("stand",.22)

func _score() -> void:
    end_dance()
    var hits:=battle.hits
    if hits<Battle.PASS:
        game.hud.notice("%d von 12   ·   Du brauchst 8. Mit G nochmal."%hits,3.)
        game.say_line("dance_2",2)
        return
    var prize:=1500+500*(hits-Battle.PASS)
    club._encore=5.32
    club._effects.beifall.play()
    club.guests[3].play("cheer",.15,1.,true)
    club.guests[4].play("clap",.2,1.,true)
    petals.burst(game.player.global_position,1.5)
    game.earn(prize,"Nachtgold   ·   %d von 12"%hits)
    club.dance_won.emit(hits)

func _watch(index: int) -> void:
    if star<0:
        _before_mode=game.camera.mode
        _before_view=Vector3(game.camera.yaw,game.camera.pitch,game.camera.fov)
        _subject=game.player.subject
        game.camera.mode=2
        game.player.social_lock=.15
    star=index
    _shot_time=.0
    _answer_to=-1
    _banter=9.
    _aim=club.dancers[star].joint("Hips")
    _frame(.0)
    game.camera.reset_physics_interpolation()

func end_view() -> void:
    if star<0:
        return
    star=-1
    _answer_to=-1
    game.player.social_lock=.0
    var cam=game.camera
    cam.mode=_before_mode
    cam.reset()
    cam.yaw=_before_view.x
    cam.pitch=_before_view.y
    cam.follow(.016)
    cam.fov=_before_view.z
    cam.reset_physics_interpolation()

func _frame(dt: float) -> void:
    var cam=game.camera
    _shot_time+=dt
    var artist=club.dancers[star]
    var beat: float=artist.elapsed*112.5/60.
    var low:=smoothstep(20.3,24.5,beat)*(1.-smoothstep(29.4,33.,beat))
    var spin:=smoothstep(5.1,7.8,beat)*(1.-smoothstep(15.,17.3,beat))
    spin+=smoothstep(37.,40.2,beat)*(1.-smoothstep(50.2,53.35,beat))
    var head: Vector3=artist.joint("Head")
    var pelvis: Vector3=artist.joint("Hips")
    var center:=pelvis.lerp(head,.27)
    center.y=lerpf(artist.global_position.y+.94,head.y-.57,.42)-.05*low
    # The camera floats past the standing marks. The pelvis moves freely
    # inside the frame instead of dragging the lens with every accent.
    var side: float=1. if star!=2 else -1.
    center.x=lerpf(center.x,artist.global_position.x,.17)
    var pole: Vector3=artist.global_position+Vector3(-.5*side,0.,-.105)
    center.x=lerpf(center.x,pole.x,.51*spin)
    center.z=lerpf(center.z,pole.z,.46*spin)
    _aim=_aim.lerp(center,1.-exp(-dt*3.35)) if dt>.0 else center
    var sweep: float=side*(.21+.76*sin(beat*TAU/32.+.39*star))+.11*sin(_shot_time*.52)
    var arc:=Vector3(sweep,.32+.1*cos(beat*TAU/16.)-.17*low,2.79+.16*spin-.28*low)
    cam.global_position=_aim+arc
    cam.look_at(_aim)
    cam.fov=42.4+2.7*spin-1.6*low
    cam.set_cull_mask_value(11,false)
    cam.set_cull_mask_value(12,false)
    game.player.social_lock=.15

func _artist() -> int:
    if club.in_solo:
        return club.salon.artist
    if star>=0:
        return star
    if club._context()=="clap":
        return 0
    return -1

func _react(index: int) -> void:
    var dancer=club.salon.performer if club.in_solo else club.dancers[index]
    dancer.gratitude=1.
    _banter=11.

func _tip(index: int) -> void:
    if _tip_wait>.0:
        return
    if game.cash<TIP:
        game.hud.notice("Für Trinkgeld brauchst du 5 €.",1.8)
        return
    _tip_wait=2.8
    _react(index)
    _answer_to=-1
    game.earn(-TIP,"Trinkgeld   ·   "+NAMES[index])
    var performer=club.salon.performer if club.in_solo else club.dancers[index]
    petals.burst(performer.global_position,.94)
    if not club.in_solo:
        club.hall.parade=2.9
        club._encore=4.26
        club.guests[4].play("cheer",.21,1.,true)
    if club.in_solo:
        performer.teasing=false
        game.funk.end_speech(_speech)
    game.say_line(THANKS[index] if club.in_solo else ("dance_4" if _tips%2==0 else "dance_1"),2)
    _tips+=1

func _flirt(index: int) -> void:
    if _flirt_wait>.0:
        return
    _flirt_wait=5.25
    _banter=11.
    _answer_to=index
    _answer_at=2.25
    game.say_line("nb_j_flirt" if game.player.subject=="jessi" else "nb_k_flirt",3)

func _private_line(index: int,answer: bool) -> void:
    var pair: Array=PRIVATE[index][_exchange[int(_tease)]][int(_tease)]
    _private_caption=pair[int(answer)]
    var speaker: String=NAMES[index] if answer else game.player.subject.capitalize()
    game.hud.caption(speaker,_private_caption,3.55 if answer else _answer_at)

func _can_flirt(tease: bool) -> bool:
    return _flirt_wait<=.0 and club.salon.performer.duration-club.salon.time>=4.65 and _exchange[int(tease)]<PRIVATE[club.salon.artist].size()

func _private_flirt(index: int,tease: bool) -> void:
    if not _can_flirt(tease):
        return
    game.funk.end_speech(_speech)
    _tease=tease
    _answer_to=index
    _answer_at=2.16
    _flirt_wait=_answer_at+3.55
    _banter=12.
    _private_line(index,false)

func _open_booking() -> void:
    if booking:
        return
    _filming=game.hide_hud
    game.hide_hud=false
    booking=true
    game.prompt=""
    _shortfall=.0
    game.player.social_lock=.15
    game.hud._timer=.0
    if not _intro_spoken:
        _intro_spoken=game.say_line("roxy_bsx668",2)

func _close_booking() -> void:
    if not booking:
        return
    booking=false
    game.hide_hud=_filming
    _filming=false
    if reel.active:
        reel.close()
    if star<0:
        game.player.social_lock=.0

func balance_changed() -> void:
    if booking and _missing>=0 and game.cash>=PRICES[_missing]:
        _shortfall=.0
        _missing=-1

func price_label(index: int) -> String:
    return "%d €"%(PRICES[index]/100)

func book(index: int) -> void:
    if club.in_solo or not club.in_club or index<0 or index>=PRICES.size() or reel.active:
        return
    var price: int=PRICES[index]
    if game.cash<price:
        if booking:
            _shortfall=3.
            _missing=index
        else:
            game.hud.notice(NAMES[index]+"   ·   "+price_label(index)+"     O   Logenkarte",2.4)
        return
    _close_booking()
    end_view()
    game.earn(-price,"Privatloge   ·   "+NAMES[index])
    club._start_solo(index)

func _menu(d) -> void:
    var box:=Rect2(Vector2(d.size.x*.032,maxf(99.,d.size.y*.46-175.)),Vector2(418.,348.))
    var origin:=box.position
    d.draw_rect(box,Color("150a14f4"))
    d.draw_rect(Rect2(origin,Vector2(box.size.x,2.)),Battle.PINK)
    d.words("Privatloge",origin+Vector2(16.,30.),21,Battle.IVORY,true)
    var close:="O / E    Zurück"
    d.words(close,origin+Vector2(400.-d.width(close,13,true),29.),13,Battle.GOLD,true)
    for i in NAMES.size():
        var row:=origin+Vector2(12.,44.+i*50.)
        var selected: bool=i==star
        var accent:=Battle.GOLD if selected else Battle.IVORY
        d.draw_rect(Rect2(row,Vector2(394.,46.)),Color("602134") if selected else Color("2a1420"))
        d.words(str(i+1),row+Vector2(12.,29.),17,accent,true)
        d.draw_texture_rect(_headshots[i],Rect2(row+Vector2(36.,2.),Vector2(42.,42.)),false)
        d.words(NAMES[i],row+Vector2(90.,19.),16,accent,true)
        d.words(SHOWS[i],row+Vector2(90.,36.),13,Color("dfbcc4"))
        var short:=_shortfall>0. and _missing==i
        var price: String=game.euro(PRICES[i]-game.cash)+" fehlen" if short else price_label(i)
        d.words(price,row+Vector2(378.-d.width(price,16,true),28.),16,Battle.PINK if short else Battle.GOLD,true)
    d.words("F    Cabaret Rouge    /    3 Filmclips gratis",origin+Vector2(17.,266.),15,Battle.GOLD,true)
    if game.cash<PRICES.min() or _shortfall>0.:
        var hint: String="G   Kalles Tanzduell   ·   160 € ab 8 Treffern" if game.jobs.active in [-1,3] else "N   Aufträge ansehen"
        d.words(hint,origin+Vector2(17.,298.),14,Battle.PINK,true)
    else:
        d.words("1–4    Ein Solo buchen     ·     34 Sekunden",origin+Vector2(17.,298.),14,Color("ebccda"),true)
    d.draw_line(origin+Vector2(17.,310.),origin+Vector2(401.,310.),Color("65384b"))
    d.words("U    Geld-Cheat   +1.000 €",origin+Vector2(17.,334.),14,Battle.GOLD,true)
    var balance: String=game.euro(game.cash)
    d.words(balance,origin+Vector2(400.-d.width(balance,15,true),334.),15,Battle.IVORY,true)

func key(k: Key) -> bool:
    if not club.in_club or game.screen!="play":
        return false
    if booking:
        if reel.active:
            if k in [KEY_E,KEY_O]:
                reel.close()
            elif k==KEY_F:
                reel.next()
            return true
        if k==KEY_G and game.jobs.active in [-1,3]:
            _close_booking()
            end_view()
            game.jobs.order(3)
            start_dance()
            return true
        if k==KEY_F:
            reel.next()
            if not reel.active:
                game.hud.notice("Film derzeit nicht verfügbar.",1.8)
        elif k in [KEY_E,KEY_O]:
            _close_booking()
        elif k in [KEY_1,KEY_2,KEY_3,KEY_4]:
            book(k-KEY_1)
        return true
    if k==KEY_O:
        if not battle.running and not club.in_solo and game.player.state=="foot":
            _open_booking()
        return true
    if battle.running:
        if k in [KEY_Q,KEY_R]:
            if battle.press(k):
                club._encore=1.6
                club._effects.kristall.pitch_scale=1.55 if k==KEY_Q else 1.86
                club._effects.kristall.play()
                if battle.hits%4==0:
                    game.player.avatar.play("dance2",.23,1.09 if k==KEY_Q else .93,true)
            return true
        return k in [KEY_B,KEY_G,KEY_T]
    if club.in_solo and k==KEY_B:
        club.salon.toggle_camera(game.camera)
        return true
    if club.in_solo and club.salon.cinema and k in [KEY_V,KEY_C]:
        club.salon.toggle_camera(game.camera)
        return false
    if star>=0 and k==KEY_Q:
        book(star)
        return true
    if star>=0 and k in [KEY_B,KEY_C,KEY_V]:
        end_view()
        return true
    if k in [KEY_1,KEY_2,KEY_3]:
        var i:=int(k-KEY_1)
        if club.in_solo:
            club.salon.style=i
            club.salon.performer.costume(i)
            game.hud.notice(NAMES[club.salon.artist]+"   ·   "+WARDROBE[i],1.3)
            return true
        if star>=0:
            _watch(i)
            return true
        if club._context()=="bar":
            club.order(i+1)
            return true
    var index:=_artist()
    if club.in_solo and k in [KEY_R,KEY_G]:
        _private_flirt(index,k==KEY_G)
        return true
    if index>=0 and k in [KEY_R,KEY_T]:
        if k==KEY_R:
            _flirt(index)
        else:
            _tip(index)
        return true
    if club.in_solo or star>=0 or game.player.state!="foot":
        return false
    if k in [KEY_B,KEY_G,KEY_Q]:
        if club._lock>.0 or club._cooldown>.0 or game.player.social_lock>.0:
            return true
        match k:
            KEY_B: _watch(0)
            KEY_G: start_dance()
            KEY_Q: book(3)
        return true
    return false

# Follow the recording, including the silent gaps. The same envelope can
# be sampled during a deterministic test without advancing an audio device.
func _voices(dt: float) -> void:
    var which:=NAMES.find(game.funk.speaker())
    var level: float=game.funk.mouth_sample(_speech,_latency)
    if club.in_solo:
        var artist=club.salon.performer
        artist.speech=lerpf(artist.speech,level if which==club.salon.artist else .0,1.-exp(-dt*29.))
    else:
        for i in club.dancers.size():
            var artist=club.dancers[i]
            artist.speech=lerpf(artist.speech,level if which==i else .0,1.-exp(-dt*29.))

func tick(dt: float) -> void:
    _voices(dt)
    petals.tick(dt)
    if booking:
        _shortfall=maxf(.0,_shortfall-dt)
        game.player.social_lock=.15
        _banter=6.
    _tip_wait=maxf(.0,_tip_wait-dt)
    _flirt_wait=maxf(.0,_flirt_wait-dt)
    _banter-=dt
    if _answer_to>=0:
        _answer_at-=dt
        if _answer_at<=.0:
            var i:=_answer_to
            _answer_to=-1
            _react(i)
            if club.in_solo:
                _private_line(i,true)
                club.salon.performer.teasing=_tease
                _exchange[int(_tease)]+=1
            else:
                game.say_line(REPLIES[i][_lines[i]%REPLIES[i].size()],3)
                _lines[i]+=1
    elif _banter<=.0 and not battle.running:
        _banter=17.6
        var i:=_artist()
        if club.in_solo:
            game.say_line(REPLIES[i][_lines[i]%REPLIES[i].size()],1)
            _lines[i]+=1
        elif i>=0:
            game.say_line(["dance_1","host_7","dance_2"][_last_style%3],1)
        else:
            game.say_line(["club_m2","club_dj3","club_w1","club_dj2"][_last_style%4],1)
        _last_style+=1
    if club.in_solo:
        return
    _rhythm=club._time
    # Keep the chart on the audible downbeat, including after a long frame.
    # Wrap the music loop to the nearest repeat of the simulation clock.
    if not game.manual and club.music.playing and not club.music.stream_paused:
        var heard: float=club.music.get_playback_position()+AudioServer.get_time_since_last_mix()-_latency
        var total: float=club.music.stream.get_length()
        _rhythm=heard+total*roundf((_rhythm-heard)/total)
    if star>=0:
        if game.player.subject!=_subject or game.camera.mode!=2:
            end_view()
        else:
            _frame(dt)
    if battle.running:
        if game.player.subject!=_subject or game.player.social_lock<=.0 or game.player.avatar.clip!="dance2":
            end_dance()
        elif battle.tick(_rhythm,dt):
            _score()

func draw(d) -> void:
    if battle.running:
        battle.draw(d)
        return
    if booking:
        _menu(d)
        return
    var text_:="B   Bühne      O   Privatloge      G   Dance Battle      Q   Nadia "+price_label(3)
    if club.in_solo:
        var view: String="Sitzblick" if club.salon.cinema else "Filmkamera"
        text_=NAMES[club.salon.artist]+"    /    B   "+view+"      1–3   Look"
        if _can_flirt(false):
            text_+="      R   Flirt"
        if _can_flirt(true):
            text_+="      G   Necken"
        text_+="      T   5 €"
    elif star>=0:
        text_=NAMES[star]+"    /    1–3   Wechsel      R   Flirt      T   5 €      Q   Loge "+price_label(star)
    elif club._context()=="bar":
        text_="1   Sauergespritzter 6 €      2   Rote Lola 9 €      3   Champagner 25 €"
    elif _artist()>=0:
        text_="B   Bühne      R   Flirt      T   5 €      O   Privatloge"
    var w: float=d.width(text_,14,true)
    var y: float=d.size.y*.951
    if d._caption_left>.0:
        y=d.size.y-12.
    var pos:=Vector2(d.size.x*.974-w-16.,y)
    d.draw_rect(Rect2(pos-Vector2(15.,23.),Vector2(w+30.,34.)),Color("180816d9"))
    d.draw_rect(Rect2(pos-Vector2(15.,23.),Vector2(3.,34.)),Battle.PINK)
    d.words(text_,pos,14,Battle.IVORY,true)
