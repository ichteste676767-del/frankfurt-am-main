extends RefCounted
## Memory belongs to this pair of people, for the current game session.
## No attraction score, payment, drinks or minigame result governs intimacy.
const CONTACTS:=[
    ["Rika",34,"Geräuschemacherin","gruen"],
    ["Juri",38,"Filmvorführer","leder"]
]
# Each reply has an immediate answer, and a consequence in the NEXT message.
const STORIES:=[
    [
        [
            "Hörst du den Aufzug auch manchmal singen? Brauche noch einen Wal für einen Film. Und jemanden zum Pizzaessen.",
            "Ich hab dein Lachen noch auf dem Handy. Von der Nacht am Osthafen, als du mir das Mikro gehalten hast.",
            "Was ist mit dem Wal?",
            "Hör mal. Mein Bruder dreht ’nen Film über einen Wal im Main. Ich soll ihm ’ne Stimme geben. Wollen wir den Aufzug nehmen?",
            ["Nur die Bremse. Die seufzt.","Du hast zugehört! Und das tiefe Brummen, kurz bevor die Türen aufgehen, ist sein Herz.","Der Wal seufzt jetzt. Mein Bruder hat sich schlappgelacht."],
            ["Du kannst doch selber singen.","Oh Gott. Ich mach dir ’nen sterbenden Schwan. Aber nur, wenn du den Wal übernimmst.","Hab gesungen. Der Wal hat jetzt Lampenfieber."],
            ["Und wenn er gar nichts sagt?","Ein stummer Wal. Und man hört nur Frankfurt um ihn rum. Ich schreib mir das auf.","Wir haben den Wal stumm gelassen. Man hört sogar das Ratschen am Kai."]
        ],
        [
            "Muss nachher noch ins Studio. Hab aber gerade mehr Lust auf dich als auf meine Kopfhörer.",
            "Sogar mein Bruder guckt so, wenn ich zu spät komme. Ich hab im Aufzug noch mal auf die Vier gedrückt. Aus Versehen.",
            "Was nimmst du gleich noch auf?",
            "Ich muss zwei Leute vertonen, die sich trennen. Keine Musik, kein Gespräch. Woran würdest du’s hören?",
            ["Zwei Schlüssel. Einer bleibt liegen.","Ach, Scheiße. Ich hab meinen damals in die Küchenschublade gelegt. Ganz hinten zu den Gummis.","Der Schlüssel in der Schublade ist drin. Man hört sogar die Gummis."],
            ["Die Kaffeemaschine macht nur eine Tasse.","Das ist gemein. Gefällt mir. Bei mir war’s der Wecker, der plötzlich eine Stunde später geklingelt hat.","Du hast mir die Kaffeemaschine verdorben. Jetzt macht sie mich morgens traurig."],
            ["Eine Person lacht vor Erleichterung.","Genau so war’s bei mir! Ich hab im Treppenhaus losgeprustet. Hab mich richtig dafür geschämt.","Hab ins Mikro gelacht. Musste an die Sache im Treppenhaus denken."]
        ],
        [
            "Es gibt ’nen Job in Hamburg. Ich fahr seit zwanzig Minuten mit der Elf am Main entlang und trau mich nicht zurückzurufen.",
            "Ich bin vorhin an der Gallusanlage ausgestiegen. Hab die Bewerbung am Handy aufgemacht. Und wieder zugemacht.",
            "Was hält dich hier?",
            "Meine Leute. Mein Bruder. Der Kiosk, der mir auch mal anschreibt. Und ich hab hier gerade erst jemanden kennengelernt.",
            ["Willst du denn wirklich hin?","Ja. Verdammt. Das war die erste ehrliche Antwort heute. Kannst du mit mir hier noch ein bisschen stehen?","Ich hab angerufen. Erst mal sechs Wochen in Hamburg zur Probe."],
            ["Meine Couch ist ein prima Rückfahrtticket.","Großartig. Ich schick dir jeden Freitag diese beschissenen Fotos vom Gleiswechsel.","Die erste Gleisänderung hab ich verpasst. Hab an deine Couch gedacht."],
            ["Ich würde dich vermissen.","Ich dich auch. Das ist so angenehm, wenn das mal jemand als Erstes sagt.","Im Zug hab ich deine letzte Nachricht auch ohne Empfang noch mal gelesen."]
        ],
        [
            "Hab ’ne ganze Nacht Ton verloren. Nur so ein winziger Schnipsel ist noch da. Du kommst drin vor.",
            "Ich hab dir was mitgebracht. Hör mal. Hier ziehst du ganz leise die Luft ein, kurz bevor du was sagst.",
            "Was hab ich gesagt?",
            "Genau da hört’s auf. Und jetzt krieg ich den Satz nicht mehr aus dem Kopf. Willst du wissen, was ich mir dazudichte?",
            ["Lass mich zuerst raten.","Du fragst, ob ich wohl bleibe. Und ich tu so, als müsste ich ganz lang überlegen.","Hab den Schnipsel „Bleibst du“ genannt. Der Name ist besser als mein ganzes Archiv."],
            ["Ich hab bestimmt Hunger gehabt.","Ich hatte ’ne Liebeserklärung im Kopf. Aber eine Portion Pommes, mit zwei Gabeln, das geht schon in die Richtung.","War vorhin Pommes holen. Die zweite Gabel steckt noch in meiner Tasche."],
            ["Erfind ein gutes Ende.","Du fragst, ob ich das Mikro jetzt bitte mal ausmache. Und dann hört man eben nichts mehr.","Das Mikro bleibt heute zu Hause. Versprochen."]
        ]
    ],
    [
        [
            "Du hast den Schal im Kino vergessen. Ich würde ihn dir vorbeibringen. Hab mich auf dem Weg schon zweimal verlaufen.",
            "Hab deinen Schal einfach umgebunden. Der lag in Reihe sieben. Ich hab den ganzen Abspann auf dich gewartet.",
            "Wieso gerade Reihe sieben?",
            "Die letzte Filmrolle. Jetzt kommen die Sitze in Höchst raus. In Reihe sieben haben sich meine Eltern kennengelernt. Soll ich zwei retten?",
            ["Einen. Für den Menschen, der allein kommt.","Oh. Ich bin früher immer allein ins Kino. Da musste ich hinterher niemandem sagen, wie ich’s fand.","Ein Sessel steht jetzt vor der Kasse. Da sitzt immer derselbe Mann und liest die Zeitung."],
            ["Beide. Stell sie direkt an den Main.","Und wenn’s regnet, spannen wir ’nen Schirm drüber. Ich seh uns schon zu zweit die Dinger runterschleppen.","Zwei Sitze und ein kaputter Schirm stehen jetzt in meinem Flur."],
            ["Frag deine Mutter, ob die Geschichte stimmt.","Hab sie gerade angerufen. Sie sagt, es war die Acht. Und der Mann war jemand anders.","Reihe acht. Ich hab meine Mutter noch nie so lachen hören."]
        ],
        [
            "Heute nur kurz, ich schließe gleich wieder auf. Spätvorstellung. Kommst du mit runter, wenn ich losmuss?",
            "Die Spätvorstellung ist bis jetzt genau einmal gebucht. Mein Vater. Der schläft schon beim Vorfilm ein.",
            "Warum dann überhaupt aufmachen?",
            "Er hat jeden Sonntag den Platz neben sich frei gelassen. Seit einem Jahr. Heute hat er gefragt, ob ich mich dazusetze.",
            ["Geh hin. Die Maschine läuft auch ohne dich.","Ich weiß. Ich hab nur Schiss, dass er anfängt zu reden. Und noch mehr, dass er’s lässt.","Saß neben meinem Vater. Kein Wort. Aber die Tüte Lakritz haben wir uns geteilt."],
            ["Bring ihm was zum Knabbern mit.","Diese salzigen Fische. Die isst er zuerst am Schwanz. Ich hab mir das leider abgeguckt.","Die Salzfische hat er selber mitgebracht. Wir hatten zwei Tüten."],
            ["Ihr könnt ja auch früher raus.","Abhauen aus dem eigenen Kino. Der Gedanke gefällt mir. Wir könnten runter zum Schlossplatz.","Wir sind vor Schluss raus. Er kannte das Ende sowieso schon."]
        ],
        [
            "Gefunden! Acht Minuten Super 8, keine Beschriftung. Ich glaube, ich weiß, wer hinter der Kamera stand.",
            "Die Frau im Film macht immer dasselbe. Erst winkt sie, dann streckt sie der Kamera die Zunge raus.",
            "Wer war hinter der Kamera?",
            "Meine Mutter. Sie filmt sich in allen Schaufenstern auf der Berger. Soll ich ihr die Rolle zum Geburtstag zeigen?",
            ["Nur ihr. Ganz allein.","Ja. Eine Vorstellung für eine einzige Frau. Und ich warte draußen mit zwei Gläsern.","Sie wollte den Film dreimal sehen. Ich musste jedes Mal wieder raus."],
            ["Film dich heute in denselben Fenstern.","Ich, mit der Zunge draußen, vorm Hörgeräteladen. Das kriegt sie. Und du darfst die Kamera halten.","Hab die Fenster wiedergefunden. Der Hörgeräteladen ist jetzt ein Café."],
            ["Frag sie lieber vorher.","Stimmt. Wenn mir einer überraschend die Neunziger vorspielt, verlass ich auch den Saal.","Sie sagt, alles vor 1998 bleibt unter Verschluss. Ihr gutes Recht."]
        ],
        [
            "Kennst du eine gute Ausrede, wenn man gerade den einzigen Schlüssel fürs Kino im Main versenkt hat?",
            "Hab vorhin am Eisernen Steg die Hand aus der Tasche gezogen. Einmal hat’s noch in der Luft geglitzert.",
            "Und wie kommt ihr jetzt rein?",
            "Mein Ex hat den Ersatzschlüssel. Unser letztes Gespräch war „Du kriegst die Pflanzen“. Wie steigt man da wieder ein?",
            ["Wie geht’s dem Gummibaum?","Der hat nicht überlebt, fürchte ich. Aber jetzt will ich’s wirklich wissen.","Der Gummibaum lebt und heißt mittlerweile Juri. Hab meinen Schlüssel zurück."],
            ["Sag einfach, was passiert ist.","Warte. Ist raus. Jetzt hab ich Herzklopfen wie vor ’ner Premiere vor fünf Leuten.","Antwort war ein Foto vom Schlüssel. An einem riesigen Korken."],
            ["Ich kenn da einen Schlüsseldienst.","Danke. Aber ich ruf jetzt an. Will eigentlich schon seit zwei Jahren noch mal die Stimme hören.","Hab angerufen. Eine Stunde geredet. Fast vergessen, nach dem Schlüssel zu fragen."]
        ]
    ]
]
var contact:=0
var who: String
var memory: Dictionary
var chapter:=0
var episode: Array
var date:=false
var short_visit:=false
var kissed:=false
var private_time:=false
var at_window:=false
var discussed:=false
var drinks:=0
var drink:=""
var page:=""
var line:=""
var options: Array=[]
var pose:="talk2"
var warmth:=.23
var callback:=""
var last:=""

func _init(which:int,book:Dictionary) -> void:
    contact=which
    who=CONTACTS[contact][0]
    memory=book
    chapter=memory.get("visits",0)%STORIES[contact].size()
    episode=STORIES[contact][chapter]
    short_visit=chapter==1
    callback=memory.get("letter","")
    last=memory.get("last","")

func message() -> String:
    if callback!="":
        return callback+" "+episode[0]
    return episode[0]

func accept(romance:bool) -> void:
    date=romance
    # A previous evening has no authority over this one.
    if romance and short_visit:
        line="Ein Date gern. Küssen vielleicht. Aber heute bleib ich nicht über Nacht, und ich will keinen Sex."
    elif romance:
        line="Ja, ein Date. Ich bin in der Nähe. Gib mir zehn Minuten." if contact==0 else "Ja. Dann komm ich ausnahmsweise mal ohne Popcorn."
    else:
        line="Gut. Ein Abend unter Freunden. Bin gleich da."

func arrived() -> void:
    memory.visits=memory.get("visits",0)+1
    memory.letter=""
    memory.last="friends" if not date else "date"

func _show(tag:String,text:String,answers:Array,gesture:="talk2",smile:=.23) -> void:
    page=tag
    line=text
    options=answers
    pose=gesture
    warmth=smile

func greet() -> void:
    var greeting: String=episode[1]
    if last=="night":
        greeting="Hey. Hab nach unserer Nacht kurz überlegt, ob ich noch mal klingele. Unten im Foyer. Im Schlafanzug." if contact==0 else "Ich hab nach unserer Nacht in der Bahn bis Niederrad gegrinst. Bin fast am Hbf vorbeigefahren."
    elif last=="kiss":
        greeting="Hi. Du, ich hab vorhin im Aufzug an den Kuss denken müssen. Und dann bin ich eine Etage zu früh raus."
    elif last=="stop":
        greeting="Schön, dich zu sehen. Danke, dass du beim letzten Mal gesagt hast, was du wolltest."
    home(greeting,"talk2" if last=="" else "nod")

func home(text:String="",gesture:="talk2") -> void:
    var picks:=[]
    if not discussed:
        picks.append([episode[2],"story"])
    if drinks<2:
        picks.append(["Was magst du trinken?" if drinks==0 else "Noch was zu trinken?","menu"])
    if date and not private_time:
        picks.append(["Komm mal ein bisschen näher." if not kissed else "Ich würde dich gern noch mal küssen.","flirt"])
    if not at_window:
        picks.append(["Zeig ich dir den Blick auf den Main?","window"])
    if picks.size()<4 and not picks.is_empty():
        picks.append(["Ich lass dich kurz allein.","free"])
    if picks.size()<4:
        picks.append(["Ich bring dich zum Aufzug.","bye"])
    if text.is_empty():
        text="Noch ein bisschen Zeit zu zweit?" if date else "Willst du noch was machen?"
    _show("home",text,picks,gesture,.32 if date else .21)

func resume(rain:bool,day:bool,music:bool) -> void:
    var reply:="Kann man von hier oben bis Offenbach gucken? Ich tu immer so, als wüsste ich, wo Frankfurt aufhört."
    if music:
        reply="Lass die Platte bitte laufen. Das ist genau die Stelle, an der ich immer zu früh einsetze."
    elif rain:
        reply="Ich find’s schön, dass du die Tropfen an der Scheibe zuerst siehst. Unten klappt erst gleich jemand den Schirm auf."
    elif day:
        reply="Bei dem Licht kann man unten die Leute auf den Bänken zählen. Ich frag mich, wer von denen gerade hochguckt."
    elif at_window:
        reply="Das gelbe Licht da unten sieht genauso aus wie bei uns im Hof. Wenn man lange genug guckt, wird man ein bisschen still."
    home(reply,"listen")

func tomorrow() -> void:
    var close:=private_time or kissed
    var line_out:="Schick mir was, wenn du Lust hast. Ich schreib dir auch, wie die Sache ausgeht." if discussed else "Mein Handy vibriert schon die ganze Zeit. Ich muss los. Mach’s gut."
    if close:
        line_out="Ein bisschen würde ich gerade gern die letzte Bahn verpassen. Mach’s gut, ja?"
    _show("bye",line_out,[["Bis bald.","depart"]],"wave",.37 if close else .19)

func next(dest:String) -> String:
    match dest:
        "home":
            home()
        "story":
            _show("story",episode[3],[[episode[4][0],"a"],[episode[5][0],"b"],[episode[6][0],"c"]],"talk",.17)
            if chapter==0:
                options.append(["Noch mal abspielen","memo"])
        "a","b","c":
            var reply: Array=episode[4+["a","b","c"].find(dest)]
            memory.letter=reply[2]
            discussed=true
            home(reply[1],"laugh" if dest=="b" else "nod")
        "menu":
            var first:=drinks==0
            var picks:=[["Rosmarin-Tonic","tonic"],["Apfel mit viel Sprudel","apfel"]]
            if first:
                picks.append(["Einen Sauergespritzten für mich","sauer"])
            picks.append(["Lass uns einfach reden.","home"])
            _show("menu","Für mich Tonic. Ich fahr mit dem Rad heim. Was nimmst du?" if first else "Ich nehm diesmal ’ne Schorle. Und du?",picks,"nod")
        "apfel","tonic","sauer":
            drink=dest
            drinks+=1
            _show("toast","Auf die falsche Straßenbahn. Sonst wär ich nie am Osthafen gelandet." if contact==0 else "Auf die Leute, die beim Abspann noch sitzen bleiben.",[],"listen",.4)
            return "toast"
        "glasses":
            var back: Array=memory.get("tune",[])
            var challenge:="Kennst du das? Ich spiel dir was auf dem Glas vor. Du klaust mir die Melodie. Dann tauschen wir."
            if not back.is_empty():
                challenge="Hab ich da vorhin deine Melodie von neulich gespielt? Hilf mir mal auf die Sprünge."
            _show("glasses",challenge,[["Spiel vor. Ich mach’s nach.","echo"],["Ich denk mir selbst was aus.","compose"],["Prost. Lass uns weiterreden.","put"]],"talk",.34)
        "music":
            _show("music","Na bitte. Das spiel ich dir nächstes Mal vor. Mal sehen, ob du’s erkennst.",[["Noch mal mit einem anderen Schluss.","compose"],["Ich will’s noch mal hören.","listen"],["Abstellen und weiterreden.","put"]],"laugh",.44)
        "miss":
            _show("miss","Das war jetzt deine eigene Version. Darf ich die behalten?",[["Ja. Spiel’s mir vor.","keep"],["Spiel noch mal dein Original.","echo"],["Für heute reicht’s.","put"]],"laugh",.39)
        "hit":
            _show("hit","Haargenau! Jetzt du. Mach mir was, das ich auf dem Heimweg pfeifen kann.",[["Ich hab da was.","compose"],["Später. Lass uns reden.","put"]],"laugh",.47)
        "flirt":
            if not date or private_time:
                home()
            elif kissed:
                _show("again","Ja. Wenn du noch möchtest, küss mich.",[["Ja, komm her.","kiss"],["Lieber nur reden.","friends"]],"listen",.44)
            elif last=="night" or last=="kiss":
                _show("flirt","Seit dem letzten Mal hab ich dauernd an den kleinen Moment gedacht, bevor du mich geküsst hast. Ich würd dich gern wieder so nah bei mir haben.",[["Gibst du mir deine Hand?","hand"],["Soll ich dich noch mal küssen?","ask"],["Heute lieber nur reden.","friends"]],"listen",.41)
            elif contact==0:
                _show("flirt","Ich tu die ganze Zeit so, als würde ich mir deine Wohnung angucken. Dabei schau ich dir auf den Mund.",[["Darf ich deine Hand nehmen?","hand"],["Ich würde dich gern küssen.","ask"],["Ich will lieber mit dir reden.","friends"]],"talk2",.45)
            else:
                _show("flirt","Das hier geht im Kino leichter. Zwei Hände in einer Tüte Popcorn. Jetzt steh ich hier und weiß nicht, wohin mit meinen.",[["Du kannst mir eine geben.","hand"],["Ich hätte eine Idee. Küssen?","ask"],["Heute lieber ohne Körperkontakt.","friends"]],"shrug",.4)
        "hand":
            if not date: return ""
            _show("hand","Ja. Die sind immer so kalt, wenn ich aufgeregt bin." if contact==0 else "So ist gut. Lass uns mal eben so bleiben.",[["Deine Hand drücken","squeeze"],["Darf ich dich küssen?","ask"],["Loslassen und weiterreden","home"]],"nod",.32)
            return "hand"
        "squeeze":
            _show("hand","Jetzt kribbelt’s bis hier hoch. Guck mal, Gänsehaut." if contact==0 else "Ich war mal gut darin, mir nichts anmerken zu lassen. Scheint vorbei zu sein.",[["Darf ich dich küssen?","ask"],["Loslassen und weiterreden","home"]],"listen",.51)
            return "squeeze"
        "ask":
            if not date: return ""
            _show("ask","Ja. Ganz langsam. Ich will den Moment, kurz bevor du mich küsst, noch ein bisschen länger." if contact==0 else "Ja. Ich hab vorhin im Aufzug schon gedacht, wie schön das wäre.",[["Langsam küssen","kiss"],["Warte, ich will doch nicht.","friends"]],"listen",.37)
        "after_kiss":
            kissed=true
            memory.last="kiss"
            if short_visit:
                _show("after","Das war schön. Und ich mein das ernst mit nachher. Ich will heute nicht mit dir ins Bett.",[["Ja. Lass uns noch reden.","friends"],["Ich bring dich zum Aufzug.","bye"]],"nod",.25)
            else:
                _show("after","Ich hab Lust auf Sex mit dir. Hast du die auch? Küssen ist für mich auch schön." if contact==0 else "Ich möchte heute mit dir schlafen. Wenn du auch willst. Sonst bleiben wir einfach hier.",[["Nur noch ein Kuss.","again"],["Ja. Ich will auch Sex mit dir.","consent"],["Mir reicht das für heute.","friends"]],"listen",.29)
        "again":
            _show("again","Komm her. Nur küssen.",[["Küssen","kiss_only"],["Doch lieber nicht.","friends"]],"nod",.46)
        "consent":
            if not date or short_visit or not kissed: return ""
            _show("consent","Mit Kondom. Und wenn sich’s für uns beide gut anfühlt. Wir können jederzeit aufhören.",[["Zusammen ins Schlafzimmer gehen","private"],["Warte. Lass uns hierbleiben.","friends"]],"nod",.22)
        "after_private":
            private_time=true
            memory.last="night"
            var pillow:="Ich hab grad dein Herz gehört. Und dann wieder diesen verdammten Aufzug. Ich hab Hunger. Du auch?" if contact==0 else "Du hast da noch ’nen Abdruck vom Kissen. Warte, in der Scheibe kannst du’s sehen. Ich bleib noch ein bisschen, ja?"
            home(pillow,"laugh")
        "friends","stop":
            date=false
            if dest=="stop": memory.last="stop"
            home("Klar. Danke, dass du’s sagst. Lass uns noch ein bisschen reden." if dest=="friends" else "Okay. Wir hören auf. Brauchst du einen Moment?","nod")
        "bye":
            tomorrow()
        _:
            return dest
    return ""
