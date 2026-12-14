extends RefCounted
## Memory of a regular, kept for the life of one playable character in this
## game session. No save files, clock changes, spending or unlocks elsewhere.
const Cast=preload("res://play/gleis_leute.gd")
const Music=preload("res://play/gleis_musik.gd")
const HOST:=Cast.HOST
const LEFT:=Cast.LEFT
const RIGHT:=Cast.RIGHT
const DANCER:=Cast.DANCER
const PORTER:=Cast.PORTER
const TABLE:=Cast.TABLE
const TABLE2:=Cast.TABLE2
enum {STRANGERS,FRIENDS,FLIRT,DATE,STOP}
enum {QUIET,QUESTION,PROMISE,COVER,TOGETHER,BETRAYED}
const QUESTIONS:=[
    ["An der Wand fährt um 23:39 ein Zug. Wohin?","Mainufer","Offenbach","Bockenheim","Zur Not läufste. Runter bis zum Wasser."],
    ["Was hat Kalle an der Tafel noch stehen?","32","54","92","Der wischt seit drei Wochen um die Zahl rum."],
    ["Um wie viel Uhr geht hier die letzte Runde?","02:45","00:13","05:29","Und danach die allerletzte. Und danach Gittis Taxi."],
    ["Welche Nummer hat »Tanz mit mir« in der Box?","13","07","20","Dreizehn. Und ich hab zwei linke Füße. Passt."],
    ["Wie viel kost’ der Handkäs hier mit Musik?","6 €","4,50 €","3 €","Bülent schneidet die Zwiebeln. Ich wein fürs Trinkgeld."],
    ["Wo hält der Zug um 22:06 laut Fahrplan?","Sachsenhausen","Taunusstraße","Mainufer","Dribbdebach! Da is bei uns die Spätschicht daheim."],
    ["Auf welchem Gleis fährt das Nachtgold ab?","09","02","13","Und wer den verpasst, nimmt noch einen Schoppen."],
    ["Welche Platte steckt auf der Zwanzig?","Feierabend","Mit Musik","Vier Uhr","Die spielt Armin nur für Leut, die wiederkommen."]
]
var visits:=0
var ties:=STRANGERS
var worried:=false
var agreement:=QUIET
var invitation:=false
var played_together:=false
var dedication:=false
var _date_visit:=-1
var _coaster:=0
var secret:=0
var rounds:=0
var served:=0
var won: Dictionary={}
var pair_won:=false
var duels:=0
var record:=0
var best_dance:=0
var quiz:=0
var right:=0
var stars: Dictionary={}
var next_visit:=-1
var plate:=false
var nickname:=""
var call:=""
var story:=0
var speaker:=""
var line:=""
var options: Array=[]
var pose:=""
var heading:=""
var open:=false
var _answer:=0

func enter() -> String:
    visits+=1
    if next_visit==visits:
        return "Dein Deckel liegt noch da. Ein Handkäs geht aufs Haus!"
    if ties==DATE and visits>_date_visit:
        return "Neda hat extra ’ne Platte mitgebracht. Ich sag ja nix."
    if nickname!="":
        return "Gude, "+nickname+"! Deinen Platz hat sich keiner getraut zu nehmen."
    if agreement==TOGETHER:
        return "Der Friedensrichter vom Gleis! Die zwei spielen jetzt Doppel."
    if served>0:
        return "Wie letztes Mal? Ich frag nur. Ich weiß es eh nimmer."
    if visits>1:
        return "Wieder da? Dann war das letzte Taxi wohl zu teuer."
    return "Gude! Vorne spielt die Box, hinten fliegen die Pfeile."

func unlocked() -> bool:
    return next_visit>0 and visits>=next_visit

func stamp(key: String) -> bool:
    if stars.has(key):
        return false
    stars[key]=true
    if stars.size()>=2 and next_visit<0:
        next_visit=visits+1
        return true
    return false

func back() -> void:
    open=false
    speaker=""
    options=[]
    line=""
    heading=""

func _say(id: String,text: String,answers: Array,clip:="talk2",banner:="") -> void:
    speaker=id
    line=text
    options=answers
    pose=clip
    heading=banner
    open=true

func _host() -> void:
    var hello:="Gude. Einen für dich oder gleich den ganzen Tresen?"
    var last:=["Stammdeckel","stamps"]
    if unlocked() and not plate:
        hello="Der versprochene Handkäs steht noch aus. Ohne Rechnung."
        last=["Handkäs aufs Haus","free"]
    elif nickname!="":
        hello="Ei, "+nickname+"! Geht’s wieder um den Hausrekord?"
    elif rounds>0:
        hello="Rita nimmt Limo. Kalle sauer. Und du?"
    elif served>0:
        hello="Mein Zapfhahn kennt dich schon. Was darfs sein?"
    _say(HOST,hello,[["Schoppen & Bier","beer"],["Limo, Kurzer & Essen","food"],["Runde zu dritt","round"],last])

func _pair(id: String) -> void:
    var other:=RIGHT if id==LEFT else LEFT
    var line_:="Siehst du die 32 da drüben? Seitdem lass ich die Finger von Kreide." if id==LEFT else "Kalle will die Tafel neu. Fünf Jahre gewinnt er, einmal ich."
    var ask:=["Was war da los?","dispute"]
    if agreement==QUESTION and id==RIGHT:
        line_="Schickt dich Kalle? Der kann mir das auch selber sagen."
        ask=["Kalle will Revanche","rita"]
    elif agreement in [PROMISE,COVER] and id==LEFT:
        line_="Na? Was sagt die Chefin? Muss ich die Kneipe wechseln?"
        ask=["Das von Rita erzählen","report"]
    elif agreement==TOGETHER:
        line_="Seit dem Doppel brüllt sie »unser Punkt«. Sonst hieß es »dein Fehler«." if id==LEFT else "Wir spielen jetzt Doppel. Er wirft, ich entschuldige mich."
        if won.has(Cast.DOUBLE):
            line_="Wir haben beschlossen, dass du künftig für uns spielst. Du sagst Rita Bescheid." if id==LEFT else "Kalle hat eine Taktik für die Revanche. Er will dich einwechseln."
        ask=["Auf die neuen Zeiten","cheers"]
    elif agreement==BETRAYED:
        line_="Das hättest du für dich behalten können." if id==LEFT else "Das stand morgen eh in der ganzen Taunusstraße."
        ask=["Tut mir leid","sorry"]
    elif won.has(id):
        line_="Na, einmal gewonnen und schon Stammgast? Frech."
    elif call==id:
        line_="Rechts neben der Kasse. Hinter den Messingstreifen, dann geht’s los."
    var invite:=["An die Scheibe bitten","invite"]
    if call==other: invite=[other+" ablösen","invite"]
    _say(id,line_,[ask,invite,["Dein bester Spruch?","joke"]],"talk")

func withdraw() -> void:
    worried=true
    invitation=false
    ties=STOP

func _neda() -> void:
    match ties:
        DATE:
            if visits>_date_visit and not dedication:
                _say(DANCER,"Für dich hab ich was gemischt. »Blauer Main«. Magst du mal hören?",[["Ja, leg auf","hear"],["Erst mal reden","after"],["Lieber nur Freunde","friends"]],"laugh")
            else:
                _say(DANCER,"Da bist du. Magst du wieder mit mir tanzen oder erst mal reden?",[["Tanzen gehen","invite_box"],["Wie war die Nacht?","after"],["Lieber nur Freunde","friends"]],"laugh")
        FLIRT:
            _say(DANCER,"Mir gefällt, wie du guckst. Ein Tanz, und dann sehen wir weiter.",[["Zur Box verabreden","invite_box"],["Nur als Freunde","friends"],["Dein Sound?","track"]])
        FRIENDS:
            _say(DANCER,"Auf der Box liegt noch mein erster Mix. Einer drückt, alle wackeln.",[["Zusammen tanzen","invite_box"],["Was hast du gemischt?","track"]])
        STOP:
            var text:="Ich will heut bei Cem bleiben. Lass uns einfach Musik hören."
            if worried: text="Nach dem Stress brauch ich Abstand. Lass mich bitte in Ruhe."
            _say(DANCER,text,[] if worried else [["Dein Lieblingsstück?","track"]],"listen")
        _:
            _say(DANCER,"Ich misch sonst Konzerte. Hier nur meine Limo. Und du?",[["Bin zum Tanzen hier","invite_box"],["Ich flirte grad mit dir","flirt"],["Wie klingt Frankfurt?","sound"],["Cem hat meinen Platz","seat_joke"]])

func _red() -> void:
    var who:=TABLE if quiz%2==0 else TABLE2
    var text:="Bülent kennt die Fahrpläne. Ich kenn die Umwege. Du spielst mit?"
    if quiz>0:
        text="Na, noch einen? Bisher %d von %d. Abgucken ist hier ausdrücklich erlaubt."%[right,quiz]
    _say(who,text,[["Kneipenquiz","quiz"],["Taxigeschichten","taxi"],["Die Küche fragen","kitchen"]],"talk")

func _quiz() -> void:
    var row: Array=QUESTIONS[quiz%QUESTIONS.size()]
    var answers: Array=[]
    _answer=(quiz*2+1+int(quiz/3.))%3
    for i in 3:
        answers.append([row[1+posmod(i-_answer,3)],"reply"+str(i)])
    _say(TABLE if quiz%2==0 else TABLE2,row[0],answers,"think","ROTE BANK    /    %d RICHTIG"%right)

func _sheet() -> void:
    var line_:="Zwei Kerben, dann gibt’s beim nächsten Besuch Platte 20 und Handkäs."
    if unlocked():
        line_="Du gehörst dazu. Die Zwanzig in der Box ist jetzt für dich."
    elif next_visit>0:
        line_="Beim nächsten Besuch schalt ich dir die Zwanzig frei. Und ich koche."
    var answers: Array=[]
    for pair in [["Dart","Die Hausrunde spielen"],["Quiz","Am roten Tisch punkten"],["Tanz","Zu zweit tanzen"],["Doppel","Kalle & Rita versöhnen"]]:
        if not stars.has(pair[0]):
            answers.append([pair[1],"tip"+pair[0]])
    answers=answers.slice(0,3)
    answers.append(["Bestellen","bar"])
    _say(HOST,line_,answers,"nod","STAMMDECKEL    /    %d VON 4"%stars.size())

func _jukebox(music: Music) -> void:
    var prompt:="Drück eine Nummer. Geht auf Armin."
    if invitation:
        prompt="Neda wartet auf dein Zeichen. Erst die Platte, dann der Tanz."
    elif secret==1:
        prompt="Cem wünscht sich die Neun. Die Fenster hören mit."
    var answers: Array=[]
    for i in 3:
        answers.append([Music.SIDES[i],"song%d"%i])
    if unlocked() or dedication:
        answers.append(["B-Seiten & Stopp" if music.selected>=0 else "B-Seiten","extras"])
    elif music.selected>=0:
        answers.append(["Zur laufenden Platte","on"])
    _say("",prompt,answers,"","MUSIKBOX    /    GLEIS 13")

func _extras(music: Music) -> void:
    var answers: Array=[]
    if unlocked(): answers.append([Music.SIDES[3],"song3"])
    if dedication: answers.append([Music.SIDES[4],"song4"])
    if music.selected>=0: answers.append(["Platte stoppen","stop"])
    answers.append(["Zurück","jukebox"])
    _say("","Diese Tasten behält Armin für seine Stammgäste.",answers,"","MUSIKBOX    /    B-SEITEN")

func _beer_mat() -> void:
    # Pencil notes abandoned on the front booth's coaster. This seat is
    # several metres from the red booth, out of polite conversation range.
    var notes: Array=[
        "Kalle schuldet mir 3 Mark. Wer ihm den Euro erklärt hat, schuldet mir den Rest.   – R.",
        "19:40 am Eisernen Steg. Bring den Hund mit. Die Verlobung können wir lassen.",
        "Wagen 36. Heute Nacht zweimal zur gleichen Adresse gefahren. Beim dritten Mal bleib ich.   – G.",
        "Handkäs ist ein Liebesbeweis. Man muss ihn bloß zu zweit essen.   – B."
    ]
    var text: String=notes[_coaster%notes.size()]
    var answers: Array=[["Nächster Deckel","coaster"],["Eigene Kerben","tally"]]
    if _coaster==0 and ties==DATE:
        text="Hier stand mal meine Nummer. Diesmal steht hier ein Lied für dich.   – Neda" if dedication else "Dein Tanz, mein Mix. Beim nächsten Mal bring ich ihn mit.   – Neda"
    _coaster=(_coaster+1)%notes.size()
    _say("",text,answers,"","GRÜNE BANK    /    BLEISTIFT AUF PAPPE")

func _on(music: Music) -> void:
    if music.selected<0:
        _jukebox(music)
        return
    var options_:=[["Solo tanzen","solo"],["Andere Platte","jukebox"],["Platte stoppen","stop"]]
    if ties!=STOP:
        options_.insert(0,["Mit Neda tanzen","duet" if invitation else "ask_dance"])
    var text:="Sechzehn Takte für den ganzen Laden."
    if secret==1 and music.selected==1:
        text="Bei der ersten Bassnote lächelt Cem. Sein Wunsch ist erfüllt."
        secret=2
    _say("",text,options_,"","LÄUFT    /    "+Music.SIDES[music.selected])

func _dart() -> void:
    var copy:="Je drei Würfe. Wer mehr Punkte hat, gewinnt. Kein Einsatz."
    var order:=[LEFT,RIGHT]
    if call==RIGHT: order.reverse()
    if call!="":
        copy=call+" wartet auf die Revanche. Drei Würfe pro Nase."
    var options_:=[["Gegen "+order[0],"duel"+order[0]],["Gegen "+order[1],"duel"+order[1]],["Allein üben","duel"]]
    if agreement==TOGETHER:
        options_.append(["Gegen beide","duel"+Cast.DOUBLE])
        copy="Drei Würfe pro Seite. Das Doppel teilt sich die drei. Kein Einsatz."
    _say("",copy,options_,"","HAUSRUNDE    /    REKORD   %d"%record)

func result(dart) -> void:
    duels+=1
    var top: bool=dart.me>record
    record=maxi(record,dart.me)
    var id: String=dart.rival
    var scores: String="DU   %d"%dart.me
    var reaction:="Dein neuer Rekord!" if top else "Noch ’ne Runde üben?"
    var clip:="nod"
    if id!="":
        scores+="      /      "+id.to_upper()+"   %d"%dart.them
        call=""
        if dart.me>dart.them:
            won[id]=true
            clip="shrug"
            reaction="Ei, scheiße. Jetzt steht mein Name wieder drunter." if id==LEFT else "Ich gratulier dir. Und jetzt kauf ich mir ’ne eigene Scheibe."
        elif dart.me==dart.them:
            reaction="Gleichstand. Sagst du’s dem Kalle oder ich?" if id==RIGHT else "Unentschieden. Endlich mal keiner beleidigt."
        else:
            clip="laugh"
            reaction="Schreib’s auf die Tafel. Schön groß, damit Rita’s sieht." if id==LEFT else "Das war die Hausrunde. Kreide liegt da hinten."
        if id==Cast.DOUBLE:
            if dart.me>dart.them:
                reaction="Zu zweit verloren. Jetzt haben wir endlich was gemeinsam."
            elif dart.me==dart.them:
                reaction="Wir teilen uns die Punkte. Kalle teilt sich noch die Rechnung ein."
            else:
                reaction="Unser erster gemeinsamer Sieg! Ich heb die Kreide auf." if not pair_won else "Kalle braucht mich für die Punkte. Ich ihn zum Angeben."
                pair_won=true
        if stamp("Dart"):
            reaction+=" Zwei Kerben! Beim nächsten Mal wartet Armin."
        if won.has(LEFT) and won.has(RIGHT) and nickname=="":
            nickname="Dreifach"
            reaction="Uns beide geschlagen! Ab jetzt nennen wir dich Dreifach."
    var answers:=[["Nochmal","duel"+id],["Gegner wählen","dart"]]
    if id!="" and won.has(id) and nickname=="":
        answers.append(["Spitznamen wählen","nick"])
    _say(RIGHT if id==Cast.DOUBLE else id,reaction,answers,clip,scores)

func danced(together: bool,hits: int) -> void:
    best_dance=maxi(hits,best_dance)
    var banner:="TANZ    /    %d VON 8    ·    BESTE RUNDE   %d"%[hits,best_dance]
    if not together:
        _say("","Sogar die Tische wackeln." if hits>=5 else "Die Schritte sind frei. Der Takt ist verhandelbar.",[["Neue Platte","jukebox"]],"",banner)
        return
    played_together=true
    invitation=false
    var text:="Scheiße, war das gut! Mein nächster Mix gehört dir." if hits>=5 else "Wir waren selten zusammen im Takt. Aber immer zusammen."
    if stamp("Tanz"):
        text+=" Armin hat dir zwei Kerben gemacht!"
    if ties==FLIRT:
        _say(DANCER,"Ich würde dich gern wiedersehen. Zu zweit. Magst du meine Nummer?",[["Ja, gib mir deine","date"],["Nur Freunde","friends"]],"laugh",banner)
    else:
        _say(DANCER,text,[["Nochmal?","ask_dance"],["Musik aussuchen","jukebox"]],"laugh",banner)

func select(code: String,music: Music) -> void:
    match code:
        "bar": _host()
        "stamps": _sheet()
        "tipDart": _say(HOST,"Rechts neben der Kasse. Gegen Kalle oder Rita, bis zum Schluss spielen.",[["Zurück","stamps"]])
        "tipQuiz": _say(HOST,"Hinten links die rote Bank. Gitti prüft ab, was an den Wänden steht.",[["Zurück","stamps"]])
        "tipTanz": _say(HOST,"Die am Fenster heißt Neda. Frag sie oder leg gleich was auf.",[["Zurück","stamps"]])
        "tipDoppel": _say(HOST,"Rede mit Kalle und Rita. Jeder hält den andern für stur. Beide zu Recht.",[["Zurück","stamps"]])
        LEFT,RIGHT: _pair(code)
        "dispute":
            if speaker==RIGHT:
                _say(RIGHT,"Wenn Kalle was will, soll er dich schon selber schicken.",[["Die 32?","board"],["An die Scheibe","invite"]])
            else:
                if agreement==QUIET: agreement=QUESTION
                _say(LEFT,"Ich wollt sie fragen, ob wir zusammen spielen. Fragst du drüben mal?",[["Mach ich","promise"],["Warum ich?","why"]],"shrug")
        "board": _say(RIGHT,"Die 32 ist sein Rest. Ich war auf null. Armin nennt das ein Eheproblem.",[],"laugh")
        "promise": _say(LEFT,"Rita steht rechts am Tresen. Und sag bloß nicht, dass ich nervös bin.",[],"nod")
        "why": _say(LEFT,"Weil sie mit dir noch redet. Mich hat sie seit Dienstag auf stumm.",[],"shrug")
        "rita": _say(RIGHT,"Gegen mich? Bloß nicht. Aber fürs Doppel würd ich sofort zusagen.",[["Ich sag’s ihm","together"],["War doch seine Idee","cover"]],"talk")
        "together","cover":
            agreement=PROMISE if code=="together" else COVER
            _say(RIGHT,"Sag ihm, ich frag ihn. Dann muss er sich einmal im Leben nicht trauen.",[],"laugh")
        "report": _say(LEFT,"Und? Raus mit der Sprache.",[["Rita will mit dir Doppel spielen","peace"],["Sie hat dich ausgelacht","lie"]],"think")
        "peace":
            agreement=TOGETHER
            var extra:=" Zwei Kerben! Armin sagt, komm wieder." if stamp("Doppel") else ""
            _say(LEFT,"Mit mir? Jetzt kannste an der Scheibe gegen uns beide spielen!"+extra,[],"laugh")
        "lie":
            agreement=BETRAYED
            _say(RIGHT,"Was für ’n Scheiß erzählst du da? Lass Kalle in Ruhe.",[],"angry")
        "sorry":
            agreement=QUESTION
            _say(speaker,"Sag’s diesmal richtig. Du kannst noch mal bei Rita anfangen.",[],"nod")
        "cheers": _say(speaker,"Die nächste Runde an der Theke heißt ab jetzt Friedensschoppen.",[],"laugh")
        "invite":
            call=speaker
            _say(speaker,"Rechts am Tresen vorbei. Drück an der Linie auf meinen Namen.",[],"nod")
        "joke": _say(speaker,"Was kostet der Quadratmeter hier? Am Tresen? Vierfuffzich die halbe Stunde." if speaker==LEFT else "Offenbach hat die schönste Aussicht. Auf Frankfurt.",[],"laugh")
        "nick": _say(speaker,"Na los. Was schreib ich an die Tafel?",[["Gleiskönig","nick1"],["Frau Dr. Bull","nick2"],["Schobbe","nick3"]])
        "nick1","nick2","nick3":
            nickname={"nick1":"Gleiskönig","nick2":"Frau Dr. Bull","nick3":"Schobbe"}[code]
            _say(speaker,"Geht klar, "+nickname+". Das kriegste jetzt nicht mehr los.",[],"laugh")
        DANCER: _neda()
        "sound": _say(DANCER,"Die Sechzehn in der Kurve. Und morgens die leeren Flaschen im Hof.",[["Dein Mix?","track"],["Ich wollte eigentlich flirten","flirt"]])
        "seat_joke": _say(DANCER,"Der Platz ist frei, die Gesellschaft freiwillig. So klappt’s hier.",[["Wie klingt Frankfurt?","sound"],["Zusammen tanzen?","invite_box"]])
        "flirt":
            if agreement==BETRAYED:
                withdraw()
                _say(DANCER,"Nee. Ich hab gehört, was du Kalle über Rita erzählt hast. Lass mal.",[],"stand")
            else:
                _say(DANCER,"Gut. Ich nämlich auch. Aber erst tanzen. Mehr versprech ich dir nicht.",[["Ein Tanz, abgemacht","yes"],["Nur als Freunde","friends"],["Dann lass gut sein","no"],["Ich will mehr","push"]],"laugh")
        "push":
            withdraw()
            _say(DANCER,"Ich hab dir gerade gesagt, was ich will. Jetzt will ich meine Ruhe.",[],"arms_crossed")
        "yes":
            ties=FLIRT
            invitation=true
            _say(DANCER,"Ich komm rüber, wenn du an der Box was aussuchst. Die 13 ist von mir.",[],"nod")
        "friends":
            ties=FRIENDS
            invitation=false
            _say(DANCER,"Alles klar. Freunde. Und du darfst meinen Mix trotzdem zerreißen.",[],"nod")
        "no":
            ties=STOP
            invitation=false
            _say(DANCER,"Okay. Dann tanze ich für mich.",[],"stand")
        "date":
            ties=DATE
            _date_visit=visits
            _coaster=0
            _say(DANCER,"Hier. Der Deckel gehört dir. Komm wieder, dann spiel ich dir was Neues.",[],"laugh","NEDA    /    NUMMER AUF DEM DECKEL")
        "hear":
            if ties==DATE and visits>_date_visit:
                dedication=true
                _coaster=0
                music.start(4)
                _say(DANCER,"Die zwei hellen Töne am Anfang? So klingt die Straßenbahn in meinem Kopf.",[["Das ist unser Lied","ours"],["Noch ein Tanz?","invite_box"]],"laugh","BLAUER MAIN    /    FÜR DICH")
        "ours": _say(DANCER,"Dann lass ich die Sechs für dich drin. B-Seiten, ganz unten an der Box.",[],"nod")
        "after": _say(DANCER,"Bin bis fünf am Pult versackt. Hab beim Abbau an dich gedacht.",[["Noch ein Tanz?","invite_box"],["Dein Mix","track"]])
        "track": _say(DANCER,"»Tanz mit mir«. Nummer 13. Die kleine Pause vor dem Refrain war ein Kabelbruch.",[],"laugh")
        "invite_box":
            invitation=true
            _say(DANCER,"Ja, gern. Such was an der Musikbox aus, ich komm dazu.",[],"nod")
        "ask_dance": _say(DANCER,"Ich bin dabei. Einfach tanzen, okay?",[["Ja, zusammen","duet"],["Doch lieber solo","solo"]],"nod")
        PORTER:
            var text:="Seit drei Nächten im Dienst. Noch zwei Stunden, dann hab ich gestern frei."
            if secret==1: text="Die Neun in der Box. Mehr verrat ich nicht."
            elif secret==2: text="Danke für die Neun. Meine Frau und ich haben damals dazu geheiratet."
            _say(PORTER,text,[["Musikwunsch?","wish"],["Das schrägste Zimmer?","room"],["Die große Uhr","clock"]])
        "wish":
            secret=1
            _say(PORTER,"»069«. Leg die Neun auf. Da muss ich an jemanden denken.",[],"think")
        "room": _say(PORTER,"Zimmer 206. Da war mal ’ne ganze Hochzeit drin. Auch die erste Frau.",[],"laugh")
        "clock": _say(PORTER,"Die geht richtig. Die Schilder dahinten? Da fährt höchstens ’ne Runde ab.",[],"nod")
        TABLE,TABLE2: _red()
        "taxi","kitchen":
            var tales:=["Einer wollte ins Westend. Genauer ging’s nicht. War Makler.","Die Messe ist gelaufen, wenn um sechs schon der erste Smoking einsteigt.","Zum Flughafen, aber bitte ohne Autobahn. Ich frag, ob er’s ernst meint. Er sagt, er heiratet."]
            var kitchens:=["Handkäs ohne Musik? Geht. Aber die Zwiebeln sind schon bezahlt.","Wer Rabatt will, muss die Zwiebeln selber schneiden.","Die Grüne Soße mach ich morgen. Wenn ich alle sieben noch weiß."]
            _say(TABLE if code=="taxi" else TABLE2,(tales if code=="taxi" else kitchens)[story%3],[["Noch eine","taxi" if code=="taxi" else "kitchen"],["Kneipenquiz","quiz"]],"laugh")
            story+=1
        "quiz": _quiz()
        "reply0","reply1","reply2":
            var row: Array=QUESTIONS[quiz%QUESTIONS.size()]
            var win:=code=="reply"+str(_answer)
            quiz+=1
            if win: right+=1
            var text: String="Richtig! "+row[4] if win else "Knapp vorbei. "+row[1]+" steht da. Guck ruhig nach!"
            if win and stamp("Quiz"): text+=" Armin hat zwei Kerben für dich!"
            _say(TABLE2 if speaker==TABLE else TABLE,text,[["Noch eine Frage","quiz"],["Zurück","Gitti"]],"laugh" if win else "shrug")
        "dart": _dart()
        "coaster": _beer_mat()
        "tally":
            var text:="%d Kerben · %d Besuche · Dart %d · Tanz %d von 8"%[stars.size(),visits,record,best_dance]
            _say("",text,[["Umdrehen","coaster"]],"","STAMMDECKEL    /    GLEIS 13")
        "extras": _extras(music)
        "jukebox": _jukebox(music)
        "on": _on(music)
        _: back()
