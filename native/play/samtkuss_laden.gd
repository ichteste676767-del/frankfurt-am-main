extends RefCounted
## The names and prices are printed on the cases and the chalkboard.
## A reservation costs nothing. Each edition can be bought once per
## protagonist and reread at either stand for the rest of the session.
const Extra=preload("res://play/samtkuss_extra.gd")
const LABELS:=["Kondome  ·  3 Stück","Gleitgel","Augenmaske","Paarvibrator","Bettgeflüster"]
const TAGS:=["HAUT","FLUSS","SEIDE","ZWEI","NR. 69"]
const CENTS:=[400,900,1400,4900,700]
const VERA:=[
    "Dreierpack. Einmal für die Nacht, einmal für morgens. Das dritte hab ich noch nie erklärt bekommen.",
    "Ohne Geschmack. Falls du Erdbeer willst, der Eisladen ist weiter vorn.",
    "Die halten alle erst mal gegen die Augen. Dann fragen sie, wo ich bin.",
    "Ja, man hört ihn. Nein, vom Nachbartisch aus hab ich’s noch nicht getestet.",
    "Diesmal mit Kontaktanzeigen aus Sachsenhausen. Die Hälfte sucht was Festes, die andere Hälfte einen Parkplatz."
]
const STOCK:=[
    "Drei einzeln verpackte Kondome. Auf jedem Briefchen steht eine andere Frage für danach.",
    "Eine kleine Pumpflasche. Hinten stehen drei Widmungen für den Fall, dass du’s verschenkst.",
    "Schwarze Seide, zwei rote Bänder und ein kleines Spiel für die Ohren.",
    "Das Vorführmodell steht vor dir. Drei Programme, ein winziger Knopf.",
    "Spitz auf Sachsenhausen? Die Frankfurter Ausgabe mit dem roten Strumpf auf dem Titel."
]
const WRAP:=[
    "Dreimal einzeln? Ach, ich frag gar nicht.",
    "Ich mach ’ne Schleife um den Hals. Von der Flasche.",
    "Gucken kannst du ja nächstes Jahr noch.",
    "Ich nehm den Finger vom Knopf, dann raschelt’s auch weniger.",
    "Lass die Schleife bis Seite sieben dran."
]
const BROWN:=[
    "Die Tüte ist blickdicht. Du musst jetzt nur noch aufhören zu grinsen.",
    "Hier, mit Papier drum. Heute kriegt keiner einen Fleck auf die Hose.",
    "Falls du den Ausgang suchst, erst abnehmen.",
    "Nimm die Wunschkarte dazu. Das Ding kann viel, aber Gedanken lesen noch nicht.",
    "Nur auf’m Bahnsteig aufpassen. Die lesen über die Schulter mit."
]
const SAMPLE:=["Fragen lesen","Etiketten lesen","Im Dunkeln hören","Vibration testen","Ins Heft schauen"]
const PAGE_TITLE:=[
    ["Nach dem Sex","Noch wach?","Die letzte Frage"],
    ["Für frisch Verliebte","Für Fortgeschrittene","Für Frankfurter"],
    ["Augen zu","Zweites Geräusch","Drittes Geräusch"],
    ["Langsam","Doppelschlag","Welle"],
    ["Kontaktanzeigen","Post an Vera","Spitz auf Sachsenhausen?   1/3","Spitz auf Sachsenhausen?   2/3","Spitz auf Sachsenhausen?   3/3"]
]
const PAGES:=[
    ["Was willst du beim nächsten Mal genauso machen?",
     "Wenn ich dir was ins Ohr sagen darf, soll’s eher zärtlich oder richtig dreckig sein?",
     "Wer geht nackt in die Küche und holt das Wasser?"],
    ["Für einen geschmeidigen Übergang von Sie zu Du.",
     "Wir hätten die Wohnung auch ohne Parkett genommen.",
     "Wenn’s in Sachsenhausen mal wieder klemmt."],
    ["Die Türglocke von Vera. Mit geschlossenen Augen klingt sie fast wie das Klingeln an deiner Haustür.",
     "Da stellt jemand ein Glas ab. Das zweite steht schon da.",
     "Die letzte Bahn. Noch schnell hinterher oder heute Nacht hierbleiben?"],
    ["Ein gleichmäßiges Summen. Zum Testen auf der Handfläche.",
     "Zwei kurze Impulse, eine Pause. Nichts für die lose Schublade.",
     "Erst fast unhörbar, dann vibriert die ganze Auslage."],
    ["Sie, 41, sucht ihn mit Ausdauer. Aufzug seit März kaputt, fünfter Stock, Schweizer Straße. / Er, 38, hat Werkzeug. Bitte beide Anzeigen zusammen drucken.",
     "„Meine Freundin redet im Bett so schmutzig, dass ich rot werde. Was mach ich?“ — „Licht an. Vielleicht gefällt ihr das.“",
     "Eva, 36, hatte zwei Regeln. Keine Dates im eigenen Lokal. Und niemals mit jemandem schlafen, der noch seine Radlerhose anhat.",
     "Luz, 39, kam kurz vor Schluss. Sie stellte das Rad ab, küsste Eva auf den Mund und fragte, ob die Küche noch offen sei.",
     "Eine Stunde später hing die Hose über der Espressomaschine. Eva schrieb die erste Regel mit Kreide neu. Montags Ruhetag."]
]
var item:=Extra.new()
var own:=false
var product:=0
var reserved:=-1
var bag: Dictionary={}
var page:=0
var studying:=false
var wrapping:=false
var pick:=0
var message:=""
var error:=false
var sample_time:=.0
var paid: bool:
    get: return bag.has(product)

func open() -> void:
    reset()
    if reserved>=0: product=reserved

func reset() -> void:
    message=""
    error=false
    page=0
    sample_time=.0
    own=false
    studying=false
    wrapping=false
    pick=0

func select(index: int) -> void:
    reset()
    product=wrapi(index,0,LABELS.size())

func pages() -> int:
    return 2 if product==4 and not paid else PAGES[product].size()

func turn(index: int) -> void:
    sample_time=.0
    page=wrapi(index,0,pages())

func inspect() -> void:
    var opening:=not studying
    reset()
    studying=opening

func unwrap(tone) -> void:
    if not paid: return
    reset()
    studying=true
    own=product<4
    if own:
        item.start(product,tone)
        page=item.labels.get(product,0)

func attach() -> void:
    if own and product<2:
        item.labels[product]=page
        reset()
        message="Ich hab dir die Karte dazugelegt."

func reserve() -> void:
    reset()
    reserved=-1 if product==reserved else product
    message="Liegt für dich an der Kasse. Bezahlt wird erst dort." if reserved>=0 else "Wieder ins Regal gelegt."

func request(cash: int) -> bool:
    reset()
    if paid:
        inspect()
    elif cash<CENTS[product]:
        error=true
    else:
        wrapping=true
    return wrapping

func accept(index: int,game) -> bool:
    if not wrapping or paid or index<0 or index>2: return false
    reset()
    if index==2: return false
    if game.cash<CENTS[product]:
        error=true
        return false
    bag[product]=index
    if reserved==product: reserved=-1
    game.earn(-CENTS[product],"Samtkuss  ·  "+LABELS[product])
    message=WRAP[product] if index==1 else BROWN[product]
    return true

func text(browse: bool,game) -> String:
    if error: return "Es fehlen "+game.euro(maxi(0,CENTS[product]-game.cash))+". Im Regal kannst du alles gratis ausprobieren."
    if studying: return PAGES[product][page]
    if wrapping: return "Wie willst du’s haben?"
    if message!="": return message
    if paid:
        if product==4: return "Dein Heft. Mit der ganzen Geschichte aus Sachsenhausen."
        if item.labels.has(product): return "Beigelegt   „"+PAGES[product][item.labels[product]]+"“"
        return ["Such dir eine Frage für hinterher aus. Ich leg sie dir dazu.",
            "Eine Widmung für die Flasche? Drei hab ich noch da.",
            "Lust auf ’ne Runde mit verbundenen Augen? Ich spiel dir vier Geräusche vor.",
            "Die drei Programme kannst du noch toppen. Leg deinen eigenen Rhythmus fest."][product]
    if browse: return STOCK[product]
    return VERA[product]
