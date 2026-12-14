extends RefCounted
## Six customers, no cash risk. An order is a multiset, including duplicates.
const QUEUE:=[
    ["Paketbote","Was für die Augen. Schwarz. Und was Kaltes ohne Geschmack.",[0,1]],
    ["Aus der Maske","Kennst du den Witz mit der Maus? Ich nehm zweimal das mit Käse.",[3,3]],
    ["Am Gleis","Eine Spätausgabe und was zwischen die Zähne, bitte.",[4,3]],
    ["Die Frühschicht","Zweimal wach werden. Einmal für mich, einmal für meinen Chef.",[0,0]],
    ["Spätheimkehrer","Einen pur, einen sauer. Beides vom Apfel.",[2,2]],
    ["Vom Nachtexpress","Kein Alkohol. Einmal Wasser, einmal was Warmes im Becher.",[1,0]],
    ["Gleiswechsel","Ein Geripptes voll und die Schlagzeilen dazu.",[2,4]],
    ["Kofferträger","Zwei Flaschen Wasser. Viel zu schleppen heut.",[1,1]],
    ["Vor der Probe","Ich brauch was zum Lesen. Ach, und was gegen Durst. Wasser reicht.",[4,1]],
    ["Kartenkontrolle","Einen zum Wachbleiben und ein Käsebrötchen für die Pause.",[0,3]],
    ["Die vom Licht","Erst das Käsebrötchen, dann den Schoppen. Wasser nehm ich auch.",[3,2,1]],
    ["Kalle vom Kegelclub","Zwei vom Apfel und einen Schwarzen für den, der uns fährt.",[2,2,0]],
    ["Das junge Paar","Ein Echo zum Teilen. Beim Kaffee hört die Liebe auf, davon zwei.",[4,0,0]],
    ["Der Nachbar","Zwei Käsebrötchen und den ganzen Klatsch auf Papier.",[3,3,4]],
    ["Vier vor Abfahrt","Dreimal Wasser. Das vierte hab ich noch von daheim.",[1,1,1]],
    ["Pits Cousine","Dreimal Kaffee. Halt, streich einen. Dafür einmal Käse.",[0,0,3]],
    ["Vom Gleis 13","Je einen Kaffee, Schoppen und Wasser. Auf drei Rechnungen!",[0,2,1]],
    ["Letzte Runde","Zwei Zeitungen! Eine für mich, eine für den Boden. Und einen Schoppen.",[4,4,2]],
    ["Das Nachbarhaus","Zweimal trocken lesen, einmal nass trinken. Zwei Echo, ein Wasser.",[4,4,1]],
    ["Die Offenbacher","Kaffee, Käse, Wasser. Wir verhandeln noch, wer was kriegt.",[0,3,1]]
]
var line: Array=[]
var which:=0
var tray: Array=[]
var needed: Array=[]
var left:=.0
var limit:=.0
var points:=0
var pause:=.0
var comment:=""
var streak:=0
var longest:=0
var rng:=RandomNumberGenerator.new()

func start() -> void:
    points=0
    streak=0
    longest=0
    which=0
    line.clear()
    for offset in [0,10]:
        var deck:=range(offset,offset+10)
        for i in 3:
            line.append(QUEUE[deck.pop_at(rng.randi_range(0,deck.size()-1))])
    _next()

func _next() -> void:
    pause=.0
    tray.clear()
    comment=""
    if which>=line.size(): return
    needed=line[which][2].duplicate()
    limit=11. if needed.size()==2 else 13.
    left=limit

func _close(good: bool,reason: String) -> void:
    if good:
        points+=1
        streak+=1
        longest=maxi(longest,streak)
        pause=.79
    else:
        streak=0
        pause=1.87
    comment=reason

func add(i: int) -> void:
    if pause>.0 or which>=line.size(): return
    if i not in needed:
        _close(false,"„Das hab ich nicht bestellt!“")
        return
    tray.append(i)
    needed.erase(i)
    if needed.is_empty():
        _close(true,["„Passt!“","„Stimmt so!“","„Du kennst dich aus!“"][which%3])

func tick(dt: float) -> void:
    if which>=line.size(): return
    if pause>.0:
        pause-=dt
        if pause<=.0:
            which+=1
            _next()
    else:
        left=maxf(0.,left-dt)
        if left<=.0: _close(false,"„Oje, meine Bahn!“")
