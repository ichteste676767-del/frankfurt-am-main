extends RefCounted
## Only the letters live for the session. A trip may tear down every prop
## and actor, including mid-song, without taking the appointment with it.
const CASE:=10
const BRIDGE:=14
const IDA:="ida"
const CEM:="cem"
const STREET:={
    # memory, opening question, spark, boundary, on the bridge, goodbye
    "vivien":[
        "Ich hab jetzt genau eine Haltestelle lang gegrinst.",
        "Was machen wir, wenn im Rouge der Strom ausfällt?",
        "Gut. Aber den ersten Takt tanz ich allein.",
        "Die ganze Nacht durchplanen? Du machst mir Angst. Ich bin raus.",
        "Keine Tanzfläche. Nicht mal Strom. Deine Ausrede ist hiermit weg.",
        "Zwei linke Füße. Beide im Takt. Das muss dir erst mal jemand nachmachen."],
    "katja":[
        "Mein letztes Date hat mir seine Wohnung als Kapitalanlage beschrieben.",
        "Du hast drei Wörter. Was bietest du?",
        "Exakt drei. Und kein einziges davon war Rendite. Ich komm.",
        "Nein. Ich hab heute schon acht Stunden Zahlen angeguckt.",
        "Ich hab die Schuhe angelassen. Falls das hier ein Verkaufsgespräch wird.",
        "Protokoll der Sitzung: Ich hab vergessen, auf die Uhr zu schauen."],
    "aylin":[
        "Dein Hüftschwung hat bei mir noch eine offene Rechnung.",
        "Womit willst du zahlen?",
        "Na ALSO. Und diesmal machen wir beide die Musik.",
        "Ich war keine Bestellung. Lass es.",
        "Hier oben hat man Platz. Und keine Spiegel. Also trau dich.",
        "Du weißt, dass ich jetzt bei jedem Klingeln der Tram an dich denken muss?"],
    "bianca":[
        "Ich bin aus dem Rouge raus und hab noch Wimpernkleber im Auge.",
        "Sag mir, dass du nicht auch ein Foto willst.",
        "Danke. Für heute einfach Bianca, ja?",
        "Ein Foto nach Feierabend? Das ist genau der Grund, warum ich hinten rausgeh.",
        "Schön, mal die zu sein, für die das Licht angeht.",
        "Bin im Taxi. Wimpern in der Jackentasche. Gute Nacht."],
    "greta":[
        "Was ist schlimmer als Frühstück ohne Kaffee?",
        "Wenn du mich zum Lachen bringst, sag ich dir, wo ich bin.",
        "Muss jetzt die Scheibe in der 11 putzen. Danke für den Kaffee aus der Nase.",
        "Wenn jemand für mich mitbestellt, bin ich weg. Schlaf gut.",
        "Bei der nächsten Pointe warnst du mich bitte vor.",
        "Morgen hol ich zwei Stück Frankfurter Kranz. Eins für dich. Vielleicht."],
    "naomi":[
        "Hier ist die mit dem guten Gehör aus der Taunusstraße.",
        "Was wolltest du mir jetzt eigentlich ins Ohr sagen?",
        "Das war leiser als erwartet. Hat gesessen.",
        "Für Geheimnisse von anderen Leuten bin ich die falsche Adresse.",
        "Hörst du die Fugen? Jedes Rad auf der Brücke spielt ein kleines Schlagzeug.",
        "Hab auf dem Heimweg einen Umweg gemacht. Einfach weil’s so schön klang."]
}
const RETORTS:={
    "vivien":["Ohne Bass weitertanzen.","Erst mal Luft holen.","Ich hab einen Ablaufplan."],
    "katja":["Du. Ich. Fahrtwind.","Nur frische Luft.","87 Quadratmeter. Westend."],
    "aylin":["Mit einem langsamen Solo.","Mit einem Lied.","Ich bestell dich einfach."],
    "bianca":["Ich will dein Lachen hören.","Kein Foto. Ehrenwort.","Eins für die Jungs?"],
    "greta":["Handkäs im Toaster der Ex.","Der Kaffee in der 11.","Ich bestell für dich."],
    "naomi":["Ich war kurz sprachlos.","Wie klingt dein Heimweg?","Was der Nachbar so treibt."]
}
const REPLIES:={
    "vivien":"Die ganze Zeit wollte ich dich fragen, ob du tanzt. Jetzt hab ich vergessen, womit man anfängt.",
    "katja":"Die drei Wörter von vorhin? Ich hab noch drei. Bleib. Ein. Bisschen.",
    "aylin":"Die Rechnung ist übrigens noch offen. Ich akzeptiere jetzt auch einen Tanz.",
    "bianca":"Als die da drüben applaudiert haben, hab ich mich fast verbeugt. Berufskrankheit.",
    "greta":"Mein Knie knackt beim Tanzen. Das ist dann die vierte Note.",
    "naomi":"Die Fugen. Hör mal. Die spielen unseren Takt."
}
const NOTES:=["tief","hell","hoch"]
const STAGE_HINT:="Biebergasse · M F Enter"
const SKY_HINT:="Skyline · M L Enter"

var threads: Dictionary={}
var order: Array[String]=[]
var guest:=""
var revision:=0

func _init() -> void:
    _add(CEM,"Cem",37,"brille","cem",Vector3(.34,.66,.68),Vector3(.47,.37,.31))
    _write(CEM,"Zugbindung aufgehoben. Klingt wie das Ende meiner Ehe.")
    _write(CEM,"Hab bis zur nächsten S-Bahn frei. Gibst du mir ein Wort für die Generalprobe?")
    threads[CEM].unread=false
    _add(IDA,"Ida",34,"pulli","ida",Vector3(.93,.18,.13),Vector3(.25,.33,.51))
    _write(IDA,"Gude. Ida vom Flohmarkt am Schaumainkai. Du hattest mir deine Nummer für den Koffer gegeben.")
    _write(IDA,"Hab das Schloss aufgekriegt. Da fährt eine Straßenbahn drin.")

func _add(id: String,first: String,age: int,body: String,state: String,top: Vector3,pants: Vector3) -> void:
    threads[id]={
        "id":id,"name":first,"age":age,"body":body,"state":state,
        "top":top,"pants":pants,"unread":false,"lines":[],
        "flirt":false,"word":0,"notes":[],"harmony":false,"turns":0,
        "end":"","uid":-1,"individuality":.43,"boundary":false,"echo":false,"playing":false
    }

func _write(id: String,line: String,mine:=false) -> void:
    var letter: Dictionary=threads[id]
    letter.lines.append({"text":line,"mine":mine})
    if letter.lines.size()>80: letter.lines.pop_front()
    letter.unread=not mine
    order.erase(id)
    order.push_front(id)

func street(id: String,who) -> bool:
    if id not in STREET or threads.has(id):
        return false
    var human=who.avatar
    _add(id,id.capitalize(),[29,36,32,31,38,33][STREET.keys().find(id)],who.person_id,"street",human._tint,human._jeans)
    threads[id].uid=who.uid
    threads[id].individuality=who.phase
    threads[id].size=human.scale
    if who.has_meta(&"vielfalt"):
        # Keep the actual cut and fabric, never a reference to a streamed body.
        var old: Dictionary=who.get_meta(&"vielfalt")
        if not old.is_empty() and not old.has("disabled"):
            threads[id].outfit={"slot":old.slot,"look":old.look,"fabric":old.fabric,"tint":old.tint,"level":-1}
    _write(id,STREET[id][0])
    _write(id,STREET[id][1])
    return true

func current() -> Dictionary:
    return threads.get(guest,{})

func site() -> int:
    if guest=="": return -1
    return CASE if current().state in ["case","between","friends"] else BRIDGE

func _status(t: Dictionary) -> String:
    match t.state:
        "case": return STAGE_HINT
        "sky","dance": return SKY_HINT
        "between","friends": return "Eine Frage an dich"
        "after": return "Noch da?"
        "done": return t.end
        "later": return "Später melden"
        "recording": return "Unser Lied · 0:08"
        "delivery": return "Nimmt auf …"
    if t.id==IDA: return "34 · Schaumainkai"
    if t.id==CEM: return "37 · Lichttechnik"
    return "%s · Taunusstraße"%t.age

func chats() -> Array:
    var rows:=[]
    for id in order:
        var t: Dictionary=threads[id]
        rows.append({"id":id,"name":t.name,"status":_status(t),"unread":t.unread})
    return rows

func history(id: String) -> Array:
    return threads[id].lines.duplicate(true) if threads.has(id) else []

func opened(id: String) -> void:
    if threads.has(id): threads[id].unread=false

func answers(id: String) -> Array:
    if not threads.has(id): return []
    var t: Dictionary=threads[id]
    if t.state in ["done","delivery"]: return []
    if t.state=="recording":
        return ["Wiedergabe stoppen" if t.playing else "Unser Lied abspielen","Danke, schlaf gut."] if guest=="" else []
    if guest!="" and guest!=id:
        return [] if t.state=="later" else ["Bin noch verabredet.","Heute lieber nicht."]
    match t.state:
        "later": return ["Bin wieder da.","Heute lieber nicht."]
        "ida": return ["Zeig mir den Koffer.","Fährt die bis zu dir?","Heute lieber nicht."]
        "ida_stop": return ["Okay. Nur die Bahn.","Ich komm trotzdem mit.","Dann lassen wir’s."]
        "cem": return ["Kranich.","Apfelwein.","Heute lieber nicht."]
        "cem_word": return ["Ich will das sehen.","Ist das ein Date?","Heute lieber nicht."]
        "street": return RETORTS[id].duplicate()
        "meet": return ["Am Main. Kommst du?","Ein andermal.","Lieber doch nicht."]
        "friends": return ["Ja, als Freunde.","Dann lieber nicht."]
        "case","sky","dance": return ["Wo genau?","Ich sag lieber ab."]
        "between": return ["Und wenn ich dich mag?","Als Freunde? Sehr gern.","Der Koffer reicht mir."]
        "after":
            if t.flirt: return ["Darf ich um den Tanz bitten?","Lieber nur die Musik.","Gute Nacht."]
            return ["Einen Tanz unter Freunden?","Noch mal das Licht!","Gute Nacht."]
        "encore": return ["Noch eine Runde?","Gute Nacht.","Schickst du mir unser Lied?"]
    return []

func _end(t: Dictionary,line: String,status: String) -> void:
    t.state="done"
    t.end=status
    if guest==t.id:
        guest=""
        revision+=1
    _write(t.id,line)

func _book(t: Dictionary,stage: String) -> void:
    guest=t.id
    revision+=1
    t.state=stage
    if stage=="case":
        _write(guest,"Biebergasse. Schräg links beim dicken Baum. Ich winke.")
        _write(guest,"Schon da? E bei mir. Sonst M → F → Enter.")
    elif stage=="sky":
        _write(guest,"Alte Brücke, Blick zur Skyline. Am Geländer. Die Lichterprobe geht los, wenn du da bist.")
        _write(guest,"M → L → Enter. Dann E bei mir.")
    else:
        _write(guest,"Ja. Hier am Geländer. Du kannst jederzeit aufhören. E zum Tanzen und zum Aufhören.")

func reply(id: String,index: int) -> void:
    var choices:=answers(id)
    if index<0 or index>=choices.size(): return
    var t: Dictionary=threads[id]
    if t.state=="recording" and index==0:
        t.playing=not t.playing
        t.unread=false
        return
    _write(id,choices[index],true)
    if guest!="" and guest!=id:
        if index==1:
            _end(t,"Alles klar. Gute Nacht.","Abgesagt")
        else:
            t.from=t.state
            t.state="later"
            _write(id,"Verstanden. Meld dich, wenn du wieder Zeit hast.")
        return
    match t.state:
        "recording":
            t.playing=false
            _end(t,"Du auch.","Gute Nacht")
        "later":
            if index==1: _end(t,"Mach’s gut.","Abgesagt")
            else:
                t.state=t.from
                _write(id,"Da bist du ja. Wo waren wir?")
        "ida":
            if index==0:
                _write(id,"Kannst du löten? Wenn nicht, stell dich einfach hübsch daneben.")
                _book(t,"case")
            elif index==1:
                t.state="ida_stop"
                _write(id,"Endstation ist der Bürgersteig. Wenn ich dich mag, sag ich’s dir schon.")
            else: _end(t,"Gut. Dann kriegt der Schaffner frei.","Abgesagt")
        "ida_stop":
            if index==0:
                t.boundary=true
                _write(id,"Einmal kurz umsteigen. Ich bring die ganze Stadt mit.")
                _book(t,"case")
            elif index==1: _end(t,"Nein. Meine Adresse bleibt bei mir. Tschüss.","Nicht interessiert")
            else: _end(t,"Schönen Abend dir.","Abgesagt")
        "cem":
            if index==2: _end(t,"Kommt auf die Warteliste. Schlaf gut.","Abgesagt")
            else:
                t.word=index
                t.state="cem_word"
                _write(id,"Gut. Ein Vogel, der sich nicht an den Flugplan hält." if index==0 else "Der erste fliegende Bembel mit Startfreigabe. Ich riskier’s.")
                _write(id,"Hab die Lichtdrohnen kurz für mich. Willst du mit an die Regler?")
        "cem_word":
            if index==2: _end(t,"Dann bleibt der Himmel heut leer. Gute Nacht.","Abgesagt")
            else:
                t.flirt=index==1 and t.word==0
                if index==1: _write(id,"Wenn du magst. Erstes Date seit elf Jahren. Ich hab schwitzige Hände." if t.flirt else "Apfelwein und Flirten war unser Ding. Seit Dienstag bin ich allein. Heute lieber ohne Flirt.")
                else: _write(id,"Die beste Reihe ist die mit dem Fahrtwind.")
                if index==1 and not t.flirt: t.state="meet"
                else: _book(t,"sky")
        "street":
            if index==2:
                _end(t,STREET[id][3],"Kein Treffen")
            else:
                t.flirt=index==0 and id!="bianca"
                t.state="meet"
                t.word=1 if id in ["greta","katja","vivien"] else 0
                _write(id,STREET[id][2] if index==0 else "Zu zweit, ohne Hintergedanken. Klingt gut.")
                _write(id,"Da probt doch einer mit Lichtern auf der Alten Brücke. Siehst du den von dir aus?")
        "meet","friends":
            if index==0: _book(t,"sky")
            else: _end(t,"Dann vielleicht ein andermal. Schlaf gut.","Abgesagt")
        "case","sky","dance":
            if index==0:
                _write(id,"Biebergasse. M → F → Enter. Links auf dem Gehweg, E bei mir." if t.state=="case" else "M → L → Enter, Skyline auf der Alten Brücke. E am Geländer.")
            else: _end(t,"Danke fürs Bescheidsagen. Komm gut heim.","Abgesagt")
        "between":
            if index==2:
                _end(t,"Der bleibt bei mir. Das Lied darfst du behalten.","Gute Nacht")
            else:
                if index==0 and t.boundary:
                    t.state="friends"
                    _write(id,"Ich bleib bei der Bahn. Kein Date. Den Main können wir uns trotzdem teilen, wenn du magst.")
                    return
                t.flirt=index==0
                if t.flirt:
                    _write(id,"Gut. Ich kann nämlich selber löten. Ich wollte dich bloß wiedersehen.")
                else:
                    _write(id,"Freunde. Deal. Du kannst mir beim Tragen helfen.")
                _book(t,"sky")
        "after":
            if index==0: _book(t,"dance")
            elif index==1:
                if t.flirt: t.flirt=false
                _write(id,"Na los. Einmal noch.")
                _book(t,"sky")
            else: _goodnight(t)
        "encore":
            if index==0: _book(t,"sky")
            elif index==1: _goodnight(t)
            else:
                _end(t,"Ich such die Stelle raus. Geh ruhig schon, ich schick’s dir gleich.","Aufnahme")
                t.state="delivery"

func deliver(id: String) -> void:
    var t: Dictionary=threads[id]
    if t.state!="delivery": return
    t.state="recording"
    match id:
        IDA: _write(id,"Achtung, die Zwölf fährt ein. Ich hab mein Lachen am Ende rausgeschnitten." if t.echo else "Das ist der Teil, bei dem du mich angeschaut hast.")
        CEM: _write(id,"Spur drei solo. Hab den Wind und die Klingel vom Radfahrer rausgefiltert.")
        _: _write(id,STREET[id][5])
    _write(id,"♫  Alte Brücke  ·  "+code(t)+"  ·  0:08")

func code(t: Dictionary) -> String:
    if t.notes.is_empty(): return ""
    return "%d %d %d"%[t.notes[0]+1,t.notes[1]+1,t.notes[2]+1]

func _goodnight(t: Dictionary) -> void:
    var farewell: String
    match t.id:
        IDA: farewell="Ich schreib dir morgen. Diesmal ohne Vorwand." if t.flirt else "Wenn du mal wieder am Flohmarkt bist, klopf zweimal auf den Koffer."
        CEM: farewell="Der letzte Zug hat zehn Minuten Verspätung. Zum ersten Mal find ich das schön."
        _: farewell=STREET[t.id][5]
    _end(t,farewell,"Gute Nacht")

func hello() -> String:
    var t:=current()
    if t.state=="case": return "Vorsicht an der Bahnsteigkante! Die ist aus dem Deckel einer Apfelweinkiste."
    if t.state=="dance": return "Nur wir zwei. Den Rest macht die Brücke."
    if t.id==IDA: return "Hast du die drei Töne noch im Ohr? Jetzt guck mal, was Cem daraus macht."
    if t.id==CEM: return "Die Stadt spart am Feuerwerk. Ich hab da was Leiseres."
    return STREET[t.id][4]

func composed(notes: Array) -> void:
    var t:=current()
    t.notes=notes.duplicate()
    t.harmony=notes[0]==notes[2] and notes[0]!=notes[1]
    t.word=1 if notes[0]==notes[1] else 0

func next_act() -> void:
    var t:=current()
    t.state="between"
    var phrase: String=" – ".join([NOTES[t.notes[0]],NOTES[t.notes[1]],NOTES[t.notes[2]]])
    _write(guest,"Auf dem Fahrschein steht jetzt "+code(t)+". "+phrase.capitalize()+".")
    if t.harmony:
        _write(guest,"Hin und wieder zurück. Genau so hat mein Opa geklingelt, wenn er die 12 ins Depot gefahren hat.")
    elif t.word==1:
        _write(guest,"Das klang wie der Schluckauf von meinem Opa, wenn beim Schoppe das Wasser gefehlt hat.")
    else:
        _write(guest,"Das war fast das Pfeifen von meinem Opa. Der konnte mit drei Tönen einen ganzen Bahnsteig zum Lachen bringen.")
    _write(guest,"Cem probt was auf dem Main. Ich will dir den Rest zeigen. Kommst du?")

func outro(echo:=false) -> void:
    var t:=current()
    t.echo=echo
    if echo:
        _write(guest,"Seine Zwölf. Da oben. Ich krieg grad kein Wort raus." if guest==IDA else "Du hast die letzte Bahn erwischt. Das klappt sonst nie.")
    t.turns+=1
    t.state="after"
    if t.turns>1:
        _write(guest,"Und da dachte ich, beim zweiten Mal wär ich drauf vorbereitet.")
    elif guest==IDA:
        _write(guest,"Ich steh einen Meter neben dir und schreib dir, weil ich mich grad nicht trau.")
        _write(guest,"Ich mag dich auch. Und ich kann unfassbar schlecht tanzen." if t.flirt else "Heute wäre sein Geburtstag. Danke, dass du mitgespielt hast.")
    elif guest==CEM:
        _write(guest,"Hätte ich gewusst, dass du mich so ansiehst, hätte ich mir das mit dem Himmel gespart." if t.flirt else "Ich hab eben zum ersten Mal nicht an Dienstag gedacht. Danke.")
    else: _write(guest,REPLIES[guest] if t.flirt or guest!="katja" else "Ich hab noch drei Wörter. Bleib ein bisschen.")

func danced() -> void:
    var t:=current()
    t.state="encore"
    if t.flirt:
        _write(guest,"Ich hab irgendwann aufgehört, auf die Musik zu achten. Gut, dass du gefragt hast.")
    else:
        _write(guest,"Das reicht für die Aufnahmeprüfung beim Fassenachtsverein.")
    _write(guest,"Ich hab noch die Tonspur von der Lichtprobe.")
