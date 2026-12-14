extends RefCounted
## Selin, guest in the velvet alcove. One memory per protagonist for this
## play session. There is deliberately no link to Vera, inventory or money.
## Only an explicit answer moves a boundary. A cut can be interrupted.
const QUESTIONS:=[
    ["Was macht dich an? Ich mag’s, wenn jemand beim Ausziehen kurz innehält und mich anguckt.",
        ["Eine Stimme am Ohr.","Wenn du den Ton angibst.","Wenn ich laut sein darf."]],
    ["Ich bau gerade ein Hotelzimmer für ein Stück. In welches Zimmer würdest du mich entführen?",
        ["Pension, Bett quietscht.","Ganz oben, Glas bis zum Boden.","In die Küche."]],
    ["Meine peinlichste Bettgeschichte? Hab im Halbschlaf die Chefin angerufen. Die hat jetzt ’nen neuen Klingelton. Du?",
        ["Wadenkrampf beim Sex.","Feueralarm. Nackt im Hof.","Ich hab mal applaudiert."]]
]
const ANSWERS:=[
    ["Dann hör gut zu. Ich fand dich schon vorne an der Tür heiß.",
     "Also gut. Erste Anweisung. Bleib genau so, ich will mir dein Lächeln merken.",
     "Bei mir wohnt unten ein Schlagzeuger. Der kann ruhig mal hören, was ich abends so mache."],
    ["Mit so einem Bad, wo man zu zweit nur reinpasst, wenn man sich schon sehr mag.",
     "Und die ganze Skyline guckt zu? Ich zieh den Vorhang zu. Langsam.",
     "Ja! Füße auf die kalten Fliesen. Und hinterher im Stehen Käsebrot essen."],
    ["Den hatte ich auch mal. Mein Date hat mir ’ne Banane geholt. In der Pause.",
     "Gute Gelegenheit, die Nachbarn kennenzulernen. Ich hätte mich als Hausverwaltung vorgestellt.",
     "Na toll. Jetzt will ich unbedingt wissen, ob ich ’ne Zugabe kriege."]
]
const LIGHTS:=["Letzte 16","Morgens am Main","Hinterm Vorhang"]
const LOOKS:=[
    "Die Türen piepen. Du musst raus. Ich hab noch eine Haltestelle. Guck mich so an, dass ich mit aussteige.",
    "Fünf Uhr morgens. Du hast meine Jacke an, ich deine Schuhe in der Hand. Wie guckst du mich an?",
    "Der Saal klatscht noch. Hier hinten hört uns kein Mensch. Guck mich an. Nur einen Moment."
]
const SECOND:=[
    "Ich hab beim Aussteigen doch glatt in die falsche Richtung geguckt. Hätte ja sein können, dass du da bist.",
    "Am Main war ich seitdem zweimal. Das eine Mal sogar vor dem Frühstück.",
    "Die Premiere war ausverkauft. Und ich hab den ganzen Abend nur an die Pause gedacht."
]
const AFTER:=[
    "Deine Bahn ist weg. Die danach übrigens auch. Das mit dem Aussteigen üben wir noch.",
    "Die Schuhe neben meinem Bett stehen ordentlich in einer Reihe. Waren wir das? Wann hatten wir denn dafür Zeit?",
    "Eins sag ich dir. Wenn die morgen auf der Probe fragen, warum ich so grinse, sag ich gar nix."
]
const REST:=[
    "Weißt du, was ich nach einem Kuss am liebsten mache? Allein heimlaufen. Heute lass ich mir Zeit.",
    "Ich freu mich jetzt schon drauf, morgen am Main zu sitzen und mich an genau das zu erinnern.",
    "Mein ganzer Lippenstift ist weg. Steht dir aber auch verdammt gut."
]
const CARD_TITLES:=["Was macht dich an?","Kopfkino","Bettpannen"]
const SCENES:=[
    ["Die Tür steht offen, draußen fährt die Letzte. Und auf der ganzen Bühne bewegt sich bloß die Gardine. Gut!",
     "Die Tür geht auf und zwei Tassen stehen davor. Jetzt will jeder wissen, wer die da hingestellt hat.",
     "Die Tür war doch offen! Wieso klingelt der? Das wird eine Komödie."],
    ["Eine Brille auf dem Bett, die andere vergessen in der Bahn. Das bricht mir jetzt schon das Herz.",
     "Zwei Brillen und nur eine Tasse. Das find ich viel verräterischer als jedes zerwühlte Bett.",
     "Sie müssen erst ihre Brillen suchen, um durch den Spion zu gucken. Der Paketbote wartet immer noch."],
    ["Die Bank quietscht genau im Takt der Straßenbahn. Damit gewinnen wir den Theaterpreis.",
     "Bei jedem Quietschen schwappt ein bisschen mehr Kaffee über. Wir brauchen einen großen Fleckenteppich.",
     "Bei der Klingel ist die Bank sofort still. Der Rest vom Saal auch. Genau so machen wir’s."]
]
const NOTES:=["Erst mal nur schauen.","Sag’s mir ins Ohr.","Höchstens ein Kuss."]
const REPLIES:=[
    "Da sind wir schon zwei. Noch ein Satz, dann bin ich still. Ich hab hier einen Dimmer eingebaut.",
    "Dann verrat ich dir mal was. Ich hab dich vorhin an der Tür gesehen und ganz schnell den Lippenstift nachgezogen.",
    "Höchstens ein Kuss. Das gefällt mir. Und ob ich einen möchte, sag ich dir gleich."
]
const KISS_SECONDS:=2.46
const HOME_SECONDS:=2.85
const LOOK_SECONDS:=3.15

var node:=""
var line:=""
var options: Array=[]
var carried:=-1
var _draft:=-1
var _kiss_only:=false
var _taking_home:=false
var light:=-1
var card:=-1
var answer:=-1
var private_visit:=false
var sex:=false
var kissed:=false
var speaker:=true
var age:=.0
var next_meeting:=.0
var visits:=0
var memory:=""
var last_light:=-1
var last_card:=-1
var last_answer:=-1
var _name:=""
var _introduced:=false
var prop:=-1
var foley:=-1
var gesture:=-1
var gesture_age:=.0

func _say(phase: String,what: String,choices: Array=[],voice:=true) -> void:
    node=phase
    line=what
    options=choices
    speaker=voice
    age=.0

func write() -> void:
    var choices:=NOTES.duplicate()
    if carried>=0:
        choices.append("Karte zurücklegen")
    _say("write","Eine Zeile für die Samtnische um die Ecke. Was möchtest du auf deine Karte schreiben?",choices,false)

func open(who: String,now: float) -> void:
    _name=who.capitalize()
    _kiss_only=carried==2
    _taking_home=false
    prop=-1
    foley=-1
    gesture=-1
    gesture_age=.0
    private_visit=false
    sex=false
    kissed=false
    card=-1
    answer=-1
    light=-1
    if next_meeting>now:
        match memory:
            "selin": _say("busy","Ich möchte jetzt für mich sein. Mach’s gut.",["Schönen Abend."])
            "friends": _say("busy","Kein Flirt, versprochen. Ich muss mir den Spruch für die Probe merken.",["Bis dann."])
            "pass": _say("busy","Alles gut. Ich lass dich in Ruhe.",["Danke."])
            "single": _say("busy","Eine Nacht für uns beide. So lassen wir’s, ja?",["Ja."])
            "number": _say("busy","Die Nummer stimmt. Ruf mich bloß nicht vor elf an.",["Schlaf gut."])
            _: _say("busy","Ich will dieses Grinsen noch ein bisschen für mich behalten. Bis bald.",["Bis bald."])
        return
    var greeting:="Ich bin Selin. Die Nische hab ich Vera gebaut. Jetzt will ich wissen, ob man hier auch gut flirten kann. Lust auf ’nen Versuch?"
    if memory=="number":
        greeting=_name+"! "+SECOND[last_light]
    elif memory=="single":
        greeting="Guck an. Die Stadt ist doch ein Dorf. Können wir’s bei einem kleinen Flirt belassen?"
    elif memory=="kiss":
        greeting="Hi, "+_name+". Bevor du was sagst, ich weiß noch genau, wie du küsst. Noch mal von vorn?"
    elif memory=="friends":
        greeting=(_name+"! " if _introduced else "Du wieder! ")+"Ich brauch ’ne gute Geschichte. Oder ist dir heute nach Flirten?"
    elif memory in ["selin","pass"]:
        greeting=("Hallo, "+_name+". " if _introduced else "")+"Schön, dich wiederzusehen. Heute hätte ich Lust auf einen Flirt. Und du?"
    var invite:="Ich bin "+_name+". Sehr gern." if not _introduced else "Noch ein Date? Gern."
    if memory=="number": invite="Zweite Vorstellung?"
    var choices:=[invite,"Nur ein bisschen reden.","Direkt zu dir ins Bett?","Nein, danke."]
    if carried>=0: choices=["Wunschkarte zeigen",invite,"Nur reden.","Nein, danke."]
    if memory=="single": choices=["Ja, nur flirten.","Nur ein bisschen reden.","Lieber ein andermal."]
    _say("hello",greeting,choices)

func _remember(result: String,now: float) -> void:
    memory=result
    visits+=1
    last_light=light
    last_card=card if result in ["number","kiss"] else -1
    last_answer=answer if last_card>=0 else -1
    # Anchor the boundary at the decision itself. Closing the activity
    # before the reply has played cannot be used to retry an invitation.
    next_meeting=now+180.

func _end(result: String,now: float,what: String) -> void:
    _remember(result,now)
    _say("end",what,["Zurück in den Laden." if private_visit else "Bis dann."])

func _talk() -> void:
    _say("chat","Abgemacht. Ich bau gerade ein Schlafzimmer fürs Theater. Die Regie will was Erotisches. Was würdest du auf die Bühne stellen?",
        ["Eine offene Tür.","Zwei Lesebrillen.","Die quietschende Bank."])

func _cards() -> void:
    var greeting:="Drei Wunschkarten. Du ziehst eine, ich muss zuerst antworten."
    if last_card>=0 and last_answer>=0:
        greeting="Weißt du noch? „"+QUESTIONS[last_card][1][last_answer]+"“ Den Zettel hab ich aufgehoben. Was ziehen wir heute?"
    _say("deck",greeting,CARD_TITLES)

func _dimmer() -> void:
    _say("light","Hier unterm Samt sind drei Lichtschalter. Drück mal einen. Wo sind wir?",LIGHTS)

func _yes() -> void:
    if memory=="number":
        _say("second","Ich hab ein Stück geschrieben. Für uns zwei. Vorhang auf, leeres Hotel. Du an der Rezeption. Was krieg ich?",
            ["Den Schlüssel zu mir.","Ein Zimmer für zwei.","Die Spätschicht."])
    else:
        _cards()

func _hello(index: int,now: float) -> void:
    if carried>=0 and memory!="single":
        if index==0:
            _introduced=true
            _say("note",REPLIES[carried],["Bleiben","Karte zurücknehmen"])
            return
        if index==3:
            _end("pass",now,"Ein andermal. Komm gut heim.")
            return
        index-=1
    if index==0:
        _introduced=true
        _yes()
    elif index==1:
        _talk()
    elif memory=="single" or index==3:
        _end("pass",now,"Ein andermal. Komm gut heim.")
    else:
        _end("selin",now,"Nein. Mir ging’s ums Kennenlernen. Ich bleib jetzt lieber für mich.")

func react(index: int) -> void:
    if node!="silence" or gesture>=0 or index not in [0,1]: return
    gesture=index
    gesture_age=.0
    age=minf(age,LOOK_SECONDS-1.23)

func _invite() -> void:
    if memory=="single":
        _say("flirt_only","Genau so. Wenn wir jetzt draußen aneinander vorbeilaufen, guck mich bitte wieder so an.",["Mach ich."])
    elif _kiss_only:
        _say("ask","Ich möchte dich küssen. Und dabei bleibt’s. Möchtest du auch?",["Ja, küss mich.","Nein, die Nähe reicht."])
    elif card==2:
        _say("ask","Ich möchte dich küssen. Mehr will ich heute nicht. Magst du?",["Ja, küss mich.","Nein, die Nähe reicht."])
    elif gesture>=0:
        _say("ask",["Das Lächeln ist gemein. Jetzt will ich dich unbedingt küssen. Darf ich?",
            "So ein kleines Nicken und ich krieg weiche Knie. Ich möchte dich küssen. Willst du?"][gesture],
            ["Ja, küss mich.","Nein, die Nähe reicht."])
    else:
        _say("ask",["Da steig ich mit aus. Ich würde dich gern küssen. Darf ich?",
            "Kannst du das bitte noch mal machen? Diesmal mit Kuss?","Ich hab gerade meinen Text vergessen. Darf ich dich küssen?"][light],
            ["Ja, küss mich.","Nein, die Nähe reicht."])

func choose(index: int,now: float) -> void:
    if index<0 or index>=options.size(): return
    match node:
        "write":
            _draft=index if index<NOTES.size() else -1
            if _draft<0:
                carried=-1
                _say("leave","",[],false)
            else:
                _say("written","„"+NOTES[_draft]+"“   Du kannst Selin die Karte in der Nische links hinter der Wand zeigen.",["Mitnehmen","Neu schreiben"],false)
        "written":
            if index==0:
                carried=_draft
                _say("leave","",[],false)
            else:
                write()
        "hello":
            _hello(index,now)
        "note":
            if index==0:
                carried=-1
                _dimmer()
            else:
                _end("pass",now,"Du kriegst sie zurück. Bis dann, "+_name+".")
        "second":
            _say("reply",["Meinen hab ich eh schon wieder verlegt. Hältst du mich heut Nacht warm?",
                "Aber mit einem Doppelbett. Ich will dich morgen nicht aus der Ritze ziehen.",
                "Na prima. Dann muss ich dich wohl bis zum Frühstück hier vorn behalten."][index],
                ["Wo spielt das Ganze?","Lass uns Schluss machen."])
        "chat":
            prop=index
            var idea: String=["Und dahinter hört man jemanden scharf Luft holen.",
                "Oh. Und morgens wissen sie nicht mehr, wem welche gehört.",
                "Die Bank nehm ich mit, sobald Vera Feierabend hat."][prop]
            _say("sound",idea+" Ein Geräusch fehlt mir noch. Was hört man?",
                ["Die letzte 16.","Kaffee ans Bett.","Es klingelt."])
        "sound":
            foley=index
            _end("friends",now,SCENES[prop][foley])
        "deck":
            card=index
            _say("card",QUESTIONS[card][0],QUESTIONS[card][1])
        "card":
            answer=index
            _say("reply",ANSWERS[card][answer],["Und jetzt?","Mir reicht’s für heute."])
        "reply":
            if index==0:
                _dimmer()
            else:
                _end("pass",now,"War schön mit dir. Den Zettel behalt ich.")
        "light":
            light=index
            _say("look",LOOKS[light],["Den Blick halten.","Lieber wegsehen."])
        "look":
            if index==0:
                _say("silence","",["Blick lösen"],false)
            else:
                _end("pass",now,"Dann gucken wir eben beide verlegen auf den Teppich. Ich find, das steht uns.")
        "silence":
            _end("pass",now,"Okay. Wir lassen’s für heute dabei. Bis bald, "+_name+".")
        "flirt_only":
            _end("friends",now,"Ich freu mich schon drauf.")
        "ask":
            if index==0:
                _say("kiss","",[],false)
            else:
                _end("pass",now,"Okay. War ein schöner Augenblick.")
        "offer":
            if index==2:
                _end("kiss",now,REST[light])
            else:
                _taking_home=index==0
                var offer:="Ja. Bei mir, zwei Stockwerke über der Passage. Kondome hab ich da. Kommst du mit?"
                if not _taking_home:
                    offer="Kuscheln klingt gut. Zwei Stockwerke hoch, dann gehört dir die warme Seite vom Sofa. Kommst du mit?"
                _say("door",offer,["Ja, mit dir schlafen." if _taking_home else "Ja, nur kuscheln.","Doch lieber nicht."])
        "door":
            if index==0:
                _say("cut","",[],false)
            else:
                _taking_home=false
                _end("kiss",now,"Alles gut. Wir sehen uns, "+_name+".")
        "later":
            _say("number",["Komm wieder her. Deine Seite vom Bett ist noch warm." if sex else "Bleib noch ein bisschen. Ich spür meinen Arm eh nicht mehr.",
                "Warte, ich mach Kaffee. Du hast Glück, ich hab noch genau zwei saubere Tassen."][index]+" Soll ich dir meine Nummer geben?",
                ["Ja, auf die Wunschkarte.","Lass es bei heute bleiben."])
        "number":
            if index==0:
                _end("number",now,"Da. Die letzte Zahl ist eine Sieben. Ich schreib sonst nur in Großbuchstaben.")
            else:
                _end("single",now,"Eine Nacht. Schön war’s.")
        "end","busy":
            if node=="end": next_meeting=maxf(next_meeting,now+180.)
            _say("leave","",[],false)

func step(dt: float,now: float) -> void:
    age+=dt
    if gesture>=0: gesture_age+=dt
    match node:
        "silence":
            if age>=LOOK_SECONDS:
                _invite()
        "kiss":
            if age>=KISS_SECONDS:
                kissed=true
                if _kiss_only or card==2:
                    _end("kiss",now,REST[light])
                else:
                    _say("offer","Eigentlich wollte ich nur flirten. Jetzt hab ich Lust, mit dir zu schlafen. Und du?",
                        ["Ich auch.","Nur kuscheln.","Beim Kuss bleiben."])
        "cut":
            if age>=HOME_SECONDS:
                private_visit=true
                sex=_taking_home
                _say("later",AFTER[light] if sex else "So. Jetzt sitzen wir seit einer Stunde hier, und keiner von uns weiß, worum’s in dem Film geht.",
                    ["Noch näher rücken.","Kaffee?"])

func close(now: float) -> void:
    # Preserve an encounter already lived through, even on an abrupt exit.
    if node=="end": next_meeting=maxf(next_meeting,now+180.)
    if node not in ["leave","end","busy","write","written"]:
        if node in ["chat","sound"]:
            _remember("friends",now)
        elif private_visit:
            _remember("single",now)
        elif kissed:
            _remember("kiss",now)
        elif node in ["kiss","ask","silence","flirt_only"]:
            _remember("pass",now)
    _say("","",[],false)
    private_visit=false
    sex=false
    kissed=false
