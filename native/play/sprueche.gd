extends Node
## A live call to Radio Mainhattan. The stake is settled only on a decisive answer.
const STAKE:=500
const PAYOUT:=[1000,2000,4000]
const LIMIT:=9.
# Prompt and punchline are real recordings. Only the missing phrase is guessed.
const QUIZ:=[
    ["kaan_o53k6x","erwin_11lg66a","Nie Wasser pur. Da drin …","bumse die Fisch.","badet der Uwe.","ersäuft der Schoppe."],
    ["kaan_1dnarvv","svenja_1rl7kbp","Mach. Ich hab eine Lenkerkamera, einen Anwalt und …","sehr viel Freizeit.","zwei Punkte in Flensburg.","ein Lastenrad voll Scheiße."],
    ["kaan_c2ut4y","svenja_1101hg9","Ich kommuniziere gewaltfrei. DU …","HORNOCHSE!","SCHATZ!","DRECKIGER DIESEL!"],
    ["florian_xljrd4","kaan_5syaj9","Ich kenn Leute mit Pulver. Die heißen …","Bäcker.","Privatbanker.","die Gebrüder Persil."],
    ["kaan_g7op55","florian_xlwx2y","Das ist Sonnencreme! Für drinnen! Gegen das …","Neonlicht!","Finanzamt!","Scheißwetter!"],
    ["kaan_3kpcp9","annika_10p66zn","Schick mir dein … Wenn es länger ist als dein Ego, reden wir.","Portfolio.","Führungszeugnis.","Maßband."],
    ["kaan_eyxzr5","kevin_1xtbklo","Mein erster Kunde außer meiner Mutter. Und die …","klagt.","nimmt nur Knoblauch.","ist jetzt auf den Bahamas."],
    ["kaan_1uxo1dx","uwe_1q8b3yc","Eins. Es hat nur sehr oft …","nachgefüllt werde müsse.","die Farbe gewechselt.","fünf Liter gehabt."],
    ["kaan_8p9x1b","gaby_birdpf","Ich werf Ihnen meinen Trolley an den Kopf. …","Pünktlich.","Auf Gleis vier.","Mit Sitzplatzreservierung."],
    ["kaan_m9ejub","malte_jfuijm","Oh nein. Soll ich jemanden anrufen? Hast du …","Familie?","eine Patientenverfügung?","Bohnen im Arsch?"],
    ["malte_1ez3i09","kaan_1p7nc9w","Also Käse in einer …","Schüssel.","Firmeninsolvenz.","Midlife-Crisis."],
    ["kaan_13dus2o","lara_14r2ozw","Ich verkaufe Bauch-weg-Tee. Das ist Medizin mit …","Rabattcode.","Durchfallgarantie.","Produktplatzierung."],
    ["kaan_ra65e1","kevin_9bjebd","Ich bin Visionär. Dienstags auch …","Lieferfahrer.","zahlungsunfähig.","bei meiner Ex."],
    ["kaan_q95of7","malte_1483iny","Bartöl, handgerührt. Siebzehn Euro …","der Tropfen.","Pfand.","pro Sackhaar."],
    ["kaan_1p0vhr7","svenja_182ligc","Blinken ist was für Leute, die sich …","rechtfertigen müssen.","ein Auto leisten können.","mit der StVO auskennen."],
    ["kaan_11icjwo","uwe_q2i2tb","Nach em Aufstieg. Mir sin schon drin? Dann …","nach em nächste.","mit Bier.","üwwermorsche."]
]
const ROLES:={"banker":"banker","brille":"erwin","rentner":"erwin","fan":"fan","buero":"fonds",
    "studentin":"influ","tuch":"gaby","gruen":"svenja","leder":"ralle","hoodie":"krypto","student":"malte","bau":"fan2"}
# Only Kaan recorded the personal exchanges. The other actions and Jessi
# use the dialogue recorded for both playable characters.
const FRECH:={
    "banker":["kaan_g7op55","florian_xlwx2y"],
    "fonds":["kaan_1dnt059","annika_t2edy2"],
    "krypto":["kaan_ra65e1","kevin_9bjebd"],
    "erwin":["kaan_xmfvse","erwin_17sp1c0"],
    "fan2":["kaan_11icjwo","uwe_q2i2tb"],
    "influ":["kaan_13dus2o","lara_14r2ozw"],
    "gaby":["kaan_8p9x1b","gaby_birdpf"],
    "malte":["kaan_q95of7","malte_1483iny"],
    "svenja":["kaan_1dnarvv","svenja_1rl7kbp"]
}
const FLIRT:={
    "fonds":["kaan_3kpcp9","annika_10p66zn"],
    "influ":["kaan_33giq6","lara_nkpy87"],
    "svenja":["kaan_c2ut4y","svenja_1101hg9"]
}
# One voice per adult resident. The three takes in each row are the first
# greeting, a return visit and a response to a flirt. Never give two live
# pedestrians the same stage name, even if they share a base mesh.
const NIGHT_CAST:={
    "studentin":["vivien",2,3,2],
    "buero":["katja",1,3,3],
    "gruen":["aylin",1,3,1],
    "pulli":["bianca",2,1,3],
    "tuch":["greta",3,1,1],
    "jogger":["naomi",1,3,3]
}
const Crowd=preload("res://street/leben.gd")
var _locals: Dictionary={}
enum {OFF,OFFER,PLAY,BANK}
var game
var phase:=OFF
var active: bool:
    get: return phase!=OFF
var round_index:=0
var correct:=0
var left:=.0
var _row: Array=[]
var _available: Array=[]
var _deck: Array=[]
var _line:=""
var _rng:=RandomNumberGenerator.new()
var _recent: Array[String]=[]
var _ambient:=7.
var _event_wait:=.0
var _passers:=[[],[]]

func setup(app) -> void:
    game=app
    if game.manual:
        _rng.seed=7069
    else:
        _rng.randomize()
    for row in QUIZ:
        if game.funk.recorded(row[0]) and game.funk.recorded(row[1]):
            _available.append(row)
    for id: String in game.funk.groups.get("passant",[]):
        _passers[int(id.begins_with("woman_"))].append(id)
    for i in range(1,16):
        _passers[0].append("pm_%d"%i)
        if i<=10:
            _passers[1].append("pf_%d"%i)

func reset() -> void:
    phase=OFF
    game.funk.stop_line(_line)
    _line=""
    _ambient=7.
    _event_wait=.0

func _eligible() -> bool:
    return not game.fahren.active and game.player.state=="foot" and not game.club.in_club and not game.lens_scope.engaged and game.jobs.active<0 and game.ordnung.level()==0

func key(k: Key) -> bool:
    if game.screen!="play" or game.fahren.active or game.club.in_club:
        return false
    if not active:
        if k!=KEY_B:
            return false
        if _available.size()<PAYOUT.size():
            game.hud.notice("Babbelduell  ·  Die Sendung fällt heute aus.",2.2)
            return true
        var occupied: bool=not game.funk.can_start(2) and game.funk.time_left(_line)<=.0
        if not _eligible() or is_instance_valid(game.encounter.speaking) or occupied:
            game.hud.notice("Babbelduell  ·  Ruf in einer ruhigen Minute zu Fuß an.",2.2)
            return true
        phase=OFFER
        return true
    if not _eligible() or k==KEY_E:
        reset()
        return k==KEY_E
    if k==KEY_B:
        if phase==OFFER:
            if game.cash<STAKE:
                game.hud.notice("Für 5 € biste dabei, du Schnorrer.",2.)
                reset()
            else:
                round_index=0
                _next()
        elif phase==BANK:
            _settle(true)
        return true
    if k>=KEY_1 and k<=KEY_4:
        if phase==PLAY and k<=KEY_3:
            _answer(k-KEY_1)
        elif phase==BANK and k==KEY_1:
            round_index+=1
            _next()
        return true
    return false

func _next() -> void:
    if _deck.is_empty():
        _deck=_available.duplicate()
    var slot:=_rng.randi_range(0,_deck.size()-1)
    if _deck.size()>1 and _deck[slot]==_row:
        slot=(slot+1)%_deck.size()
    _row=_deck.pop_at(slot)
    left=LIMIT
    phase=PLAY
    correct=_rng.randi_range(0,2)
    _play(_row[0])

func _play(id: String) -> void:
    game.funk.stop_line(_line)
    _line=id if game.say_line(id,2) else ""

func _answer(index: int) -> void:
    _play(_row[1])
    if index!=correct:
        _settle(false)
    elif round_index==PAYOUT.size()-1:
        _settle(true)
    else:
        game.funk.sound("checkpoint")
        phase=BANK

func _settle(win: bool) -> void:
    # Let the caller finish the joke, even after the panel has closed.
    phase=OFF
    game.earn(PAYOUT[round_index]-STAKE if win else -STAKE,"Babbelduell  ·  Abkassiert!" if win else "Babbelduell  ·  Ei, daneben!")
    _ambient=10.

func draw_overlay(d) -> void:
    if not active:
        return
    var w:=minf(d.size.x-32.,562.)
    var pos:=Vector2((d.size.x-w)*.5,maxf(130.,d.size.y*.19)).round()
    var h:=230. if phase==PLAY else 158.
    d.draw_rect(Rect2(pos,Vector2(w,h)),Color("0b161df4"))
    d.draw_rect(Rect2(pos,Vector2(w,3)),d.AMBER)
    d.words("RADIO MAINHATTAN    /    BABBELDUELL",pos+Vector2(20,29),14,d.AMBER,true)
    d.words("[E]  Auflegen",pos+Vector2(w-113,29),14,d.GREY)
    if phase==OFFER:
        d.words("Wer hat in Frankfurt das letzte Wort?",pos+Vector2(20,67),21,d.LIGHT,true)
        d.words("Ergänz die Pointe mit 1, 2 oder 3. Daneben? 5 € weg.",pos+Vector2(20,94),16,d.LIGHT)
        d.words("[B]  Für 5 € mitspielen     ·     10 €   →   20 €   →   40 €",pos+Vector2(20,132),17,d.AQUA,true)
        return
    if phase==BANK:
        d.words("Maulheld!  %d € im Pott."%(PAYOUT[round_index]/100),pos+Vector2(20,68),22,d.LIGHT,true)
        d.words("Noch eine Runde? Wenn du verlierst, ist alles futsch.",pos+Vector2(20,95),16,d.GREY)
        d.words("[B]  Kassieren          [1]  Weiter um %d €"%(PAYOUT[round_index+1]/100),pos+Vector2(20,132),17,d.AQUA,true)
        return
    var title: String="Runde %d/3    ·    %d €    ·    %s"%[round_index+1,PAYOUT[round_index]/100,game.funk.dialogue[_row[1]][0]]
    d.words(title,pos+Vector2(20,58),15,d.AQUA,true)
    d.words(_row[2],pos+Vector2(20,90),16,d.LIGHT,true)
    for i in 3:
        var at:=pos+Vector2(20,126+36*i)
        d._key(str(i+1),at,d.AQUA)
        d.words(_row[3+posmod(i-correct,3)],at+Vector2(36,0),17,d.LIGHT)
    d.draw_rect(Rect2(pos+Vector2(0,h-4.),Vector2(w*left/LIMIT,4.)),d.AQUA if left>3. else d.AMBER)

func _pick(ids: Array) -> String:
    if ids.is_empty():
        return ""
    var start:=_rng.randi_range(0,ids.size()-1)
    for i in ids.size():
        var id: String=ids[(start+i)%ids.size()]
        if id not in _recent or i==ids.size()-1:
            _recent.append(id)
            if _recent.size()>18:
                _recent.pop_front()
            return id
    return ""

func night_role(who) -> String:
    var id: String=who.person_id
    if not NIGHT_CAST.has(id) or not Crowd.quarter(who.pos):
        return ""
    var hour: float=game.city.weather.hours
    if hour>=5. and hour<18.:
        return ""
    var role: String=NIGHT_CAST[id][0]
    var prior=_locals.get(role)
    if is_instance_valid(prior) and not prior.is_queued_for_deletion() and prior!=who:
        return ""
    _locals[role]=who
    return role

func _night_line(who,action: int) -> String:
    var role:=night_role(who)
    if role=="":
        return ""
    var number: int=NIGHT_CAST[who.person_id][action]
    var id:="rl_%s_%d"%[role,number]
    return id if game.funk.recorded(id) else ""

func greeting(who,again: bool) -> String:
    var local:=_night_line(who,2 if again else 1)
    if local!="":
        return local
    var female: bool=who.avatar.model.info.female
    if again:
        return "nb_wieder_w" if female else "nb_wieder_m"
    var role: String=ROLES.get(who.person_id,"")
    if role!="" and _rng.randf()<.77:
        var id:=_pick(game.funk.groups.get("figur "+role+".ambient",[]))
        if id!="":
            return id
    return _pick(_passers[int(female)])

func exchange(who,which: int) -> Array:
    if which==0 or which==1:
        var local:=_night_line(who,3)
        if local!="":
            var voice: String="j" if game.player.subject=="jessi" else "k"
            var opener:="nb_"+voice+("_flirt" if which==1 else "_frech")
            return [opener,local if which==1 else "rl_"+night_role(who)+"_weg"]
    if game.player.subject!="kaan" or which not in [0,1]:
        return []
    var role: String=ROLES.get(who.person_id,"")
    var lines: Array=(FRECH if which==0 else FLIRT).get(role,[])
    for id in lines:
        if not game.funk.recorded(id):
            return []
    return lines

func event(kind: String,female: bool) -> void:
    if active:
        reset()
    if _event_wait>0.:
        return
    var hero: String=game.player.subject
    var suffix:="w" if female else "m"
    var pool: Array=[]
    match kind:
        "car": pool=["jack_1","jack_2","jack_3","jack_4","jack_5","jack_6","jack_7","jack_8",hero+"_car1",hero+"_car2",hero+"_car3",hero+"_car4"]
        "impact","impact_down": pool=["crash_w1","crash_w2","nb_auto_w2"] if female else ["crash_m1","crash_m2","crash_m3","nb_auto_m2"]
        "impact_out": pool=["wit_w1","nb_ruf_w","nb_ruf_m","nb_film_m"]
        "cop_impact","cop_impact_down","cop_impact_out": pool=["cop_2","cop_4","cop_11"]
        "cop_hit": pool=["copf_bump"] if female else ["cop_bump","cop_8","cop_9"]
        "cop_down","cop_out": pool=["cop_4","wit_w1","nb_film_m","nb_film_w"]
        "hit": pool=["ouch_2","nb_wehr_w1","nb_str_w4"] if female else ["ouch_1","ouch_3","ouch_4","nb_str_m4","nb_wehr_m1","nb_wehr_m2"]
        "rob": pool=["nb_str_"+suffix+"3","nb_ruf_"+suffix,"nb_wehr_aus_"+suffix]
        "down": pool=[hero+"_hit",hero+"_hit2",hero+"_punch1",hero+"_punch2","wit_m1","wit_w1","nb_film_m","nb_film_w"]
        "out": pool=["wit_m2","wit_w2","nb_ruf_m","wit_w1"]
        "hurt": pool=["nb_ruf_w","wit_m1","nb_film_w","nb_film_m"]
    if not pool.is_empty() and game.say_line(_pick(pool),2):
        _event_wait=3.5
        _ambient=11.

func tick(dt: float) -> void:
    if game.screen!="play":
        return
    _event_wait=maxf(.0,_event_wait-dt)
    if active:
        if not _eligible():
            reset()
        elif phase==PLAY and game.funk.time_left(_line)<=.0:
            left=maxf(.0,left-dt)
            if left<=.0:
                _answer(-1)
        return
    if game.manual or not _eligible() or game.funk.busy() or is_instance_valid(game.encounter.speaking):
        return
    if game.has_method("in_conversation") and game.in_conversation():
        _ambient=maxf(_ambient,4.2)
        return
    _ambient-=dt
    if _ambient>.0:
        return
    _ambient=2.
    var p: Vector3=game.player.global_position
    var near_club: bool=p.distance_to(game.nav.point(9))<14.
    for passer in game.leben.nearby(p,4.7):
        if passer.busy or passer.down or passer.flee_time>0.:
            continue
        var id:=greeting(passer,game.encounter.repeat.has(passer.uid))
        if near_club and not id.begins_with("rl_"):
            var promoters: Array=[]
            for name_: String in game.funk.groups.get("werber",[]):
                if name_.begins_with("greta_")==bool(passer.avatar.model.info.female):
                    promoters.append(name_)
            if not promoters.is_empty():
                id=_pick(promoters)
        if game.funk.say(id,1,passer):
            _ambient=_rng.randf_range(8.,14.) if Crowd.quarter(passer.pos) else _rng.randf_range(14.,23.)
        return
