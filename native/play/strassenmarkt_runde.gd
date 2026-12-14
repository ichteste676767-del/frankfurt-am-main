extends RefCounted
## Session-only friendship, orders and records. There is deliberately no
## transaction, save key or navigation marker in this part of the market.
const Post=preload("res://play/strassenmarkt_post.gd")
const PEOPLE:=Post.NAMES
const HERBS:=["Kresse","Kerbel","Borretsch","Petersilie","Pimpinelle","Sauerampfer","Schnittlauch"]
const FRUIT:=["Apfel","Birne","Orange"]
const TAPS:=["Klack","Tick","Kling"]
const TASTE:=[
    ["Der knackt bis rüber zum Bahnhof! Wenn du die Kerne einpflanzt, fällt die nächste Runde auf dich.",
     "Die reifen leg ich immer ganz nach vorn. Die haben es eilig.",
     "Aus Oberrad sind die Kräuter, die Orange ist zugereist. Wie die halbe Kaiserstraße."],
    ["Erst mal pur. Mein Vater hat immer gesagt, am ersten Stück erkennst du den Grill.",
     "Die erste Hälfte mit Senf. Die zweite geht immer für die Serviette drauf.",
     "Mit scharf! Wenn dir die Ohren glühen, sag Bescheid. Dann spar ich mir das Licht."]
]
const FAVOURITES:=[["den Knackapfel","die weiche Birne","die Orange"],["das Endstück","den Senf","die scharfe Soß"]]
const HELLO:=[
    ["Gude! Halt mal die Hand auf. Bei uns im Riedhof geht die erste Probe aufs Haus.",
     "Die Kräuter hab ich heut früh in Oberrad gebunden. Riechst du den Schnittlauch?",
     "Mein Vater konnt drei Äpfel auf einmal werfen. Ich kann einen. Aber den fang ich!",
     "Das Schönste am Bahnhof? Alle haben’s eilig, bis einer die Birnen riecht."],
    ["Ei, komm näher! Erst probieren, dann sagst du mir, ob’s scharf genug ist.",
     "Hörst du’s klappern? Die Zange hat mehr Takt als der ganze Bahnhof.",
     "Die letzte Worscht ist für mich. Das sag ich seit drei Stunden.",
     "Lotte schickt mir sieben Kräuter und kriegt dafür achtmal Hunger."]
]
const MENU:=[["Obstflug","Post für Rita"],["Zangensolo","Post für Lotte"]]
const THROW_COUNT:=5
const WINDOW:=1.52
const PEAK:=.936
const SLACK:=.137
const INTERVAL:=1.96
enum { HOME, TASTE_MENU, BRIEF, TOSS, LISTEN, ECHO, RESULT, DISPATCH, DELIVER, REPLY }
signal speech(line: String,cheer: bool)
signal pitch(index: int)
signal beat(index: int)
signal portion(index: int)
signal sound(cue: String)
signal recover(amount: int)
signal asked
var phase:=HOME
var stall:=0
var visits:=[0,0]
var favourite:=[-1,-1]
var eaten:=[0,0]
var wins:=[0,0]
var best:=[0,0]
var post:=Post.new()
var stamp:=0
var special:=false
var headline:=""
var line:=""
var footer:=""
var options: Array=[]
var hint:=""
var welcome:=""
var cue:=-1
var highlight:=-1
var picked:=-1
var reaction:=""
var time:=.0
var index:=0
var caught:=0
var perfect:=0
var pattern: Array[int]=[]
var mistakes:=0
var result: Array[int]=[]
var flashes:=.0
var _rng:=RandomNumberGenerator.new()

func _init() -> void:
    _rng.randomize()

func open(i: int,hour: float,rain: float,clue: String) -> void:
    stall=i
    hint=clue.strip_edges()
    var v: int=visits[i]
    welcome=HELLO[i][v%HELLO[i].size()]
    if rain>.2 and v%3==0:
        welcome="Unters Dach mit dir! Die Birnen sind schon nass genug." if i==0 else "Stell dich unter die Klappe. Hier wird höchstens der Senf dünn."
    elif hour<5. and v%2==0:
        welcome="Noch wach? Ich sortier für die Frühschicht. Die vom ersten Zug mögen’s knackig." if i==0 else "Du auch noch wach? Bis die Letzten von der Schicht kommen, bleibt der Grill an."
    elif v>0 and favourite[i]>=0 and v%2==1:
        welcome="Da bist du ja! Ich hab dir %s aufgehoben. Wie beim letzten Mal."%FAVOURITES[i][favourite[i]]
    elif v>0 and stamp>=7:
        welcome="Einmal Platz für meinen Stammgast! Sieben Kräuter sind sieben gute Gründe, wiederzukommen."
    elif v>0 and hour>=18. and v%3==0:
        welcome="Die Abendsonne macht jede Tomate rot. Lass dir bloß nix andrehen!" if i==0 else "Heute Abend wird’s laut. Die Zange ist schon warmgespielt."
    visits[i]+=1
    flashes=.0
    if post.source==1-stall: _post()
    else: _home(welcome)

func _page(step: int,title: String,copy: String,keys: Array,tip: String,cheer:=false) -> void:
    phase=step
    headline=title
    line=copy
    options=keys
    footer=tip
    picked=-1
    highlight=-1
    cue=-1
    time=.0
    flashes=.0
    reaction=""
    if not copy.is_empty(): speech.emit(copy,cheer)

func _home(copy: String="") -> void:
    var action: String=MENU[stall][1]
    if post.source>=0: action="Bestellung" if post.source!=stall else "Auftrag lesen"
    var prize:=stamp>=7 and stall==1 and not special
    var keys:=["Grie Soß abholen" if prize else "Kostprobe",MENU[stall][0],action]
    if hint!="": keys.append("Bembel?")
    var tip:="Gratis   ·   Sieben Kräuter für Ritas Fritten mit Grie Soß"
    if stamp>=7:
        tip="Stammgast   ·   Deine Fritten warten bei Rita" if not special else "Stammgast   ·   Alle sieben Kräuter aus Oberrad"
    if copy.is_empty(): copy="Was darf’s noch sein?" if stall==0 else "Und, hast du noch Platz?"
    _page(HOME,"Riedhof" if stall==0 else "Rindsworscht",copy,keys,tip)

func _tastes() -> void:
    var line_:="Knackig, saftig oder was zum Schälen? Such dir eins aus." if stall==0 else "Mit scharf? Und jetzt überleg dir gut, was du sagst."
    _page(TASTE_MENU,"Kostprobe",line_,FRUIT if stall==0 else ["Pur","Mit Senf","Mit scharf"],"Ein Stück aufs Haus   ·   Jede Sorte erholt dich einmal")

func _prize() -> void:
    special=true
    _page(REPLY,"Stammgast","Alle sieben! Hier, Fritten mit Grie Soß. Für dich nehm ich sogar mein gutes Schälche.",["Noch was?","Zangensolo","Marktpost"],"Grie Soß   ·   Die Hausportion geht auf Rita",true)
    portion.emit(3)
    sound.emit("crunch")
    recover.emit(25)

func _taste(which: int) -> void:
    var first: bool=eaten[stall]==0
    var fresh: bool=(int(eaten[stall]) & (1<<which))==0
    var copy: String=TASTE[stall][which]
    if not fresh:
        copy="Noch mal %s? Ich wusst’s doch. Für dich mach ich ’ne Ausnahme."%FAVOURITES[stall][which]
    eaten[stall]=int(eaten[stall]) | (1<<which)
    favourite[stall]=which
    _page(REPLY,"Kostprobe",copy,["Noch was?",MENU[stall][0],"Marktpost"],"Deine Lieblingssorte   ·   "+String(options[which]),true)
    portion.emit(which)
    sound.emit("crunch")
    if first: _stamp()
    if fresh: recover.emit(6)

func _stamp() -> void:
    if stamp>=HERBS.size(): return
    footer="+ "+String(HERBS[stamp])+"   ·   "+str(stamp+1)+" von 7 Kräutern"
    stamp+=1
    if stamp==HERBS.size(): footer="Alle sieben!   ·   Hol dir bei Rita Fritten mit Grie Soß ab"
    sound.emit("stamp")

func _post() -> void:
    post.open(stall,_rng)
    if post.source==stall:
        _page(DISPATCH,"Marktpost",post.current[0],["Mach ich!","Zurück"],Post.WALK[stall]+"   ·   24 m")
    else:
        var keys:=post.choices.duplicate()
        keys.append("Später")
        var sender: String=PEOPLE[post.source]
        _page(DELIVER,"Marktpost von "+sender,"„%s“"%post.current[0],keys,"Was soll’s für %s sein?   ·   Geht aufs Haus"%sender)

func _delivery(which: int) -> void:
    if which==post.correct:
        var who: String=PEOPLE[post.source]
        var tally:="1 Bestellung" if post.solved==0 else "%d Bestellungen"%(post.solved+1)
        _page(REPLY,"Für "+who,post.current[4],["Noch was?",MENU[stall][0],"Rückweg"],"Ausgerichtet   ·   "+tally,true)
        post.solve()
        _stamp()
        recover.emit(8)
        return
    post.attempts+=1
    footer="Guck noch mal auf die Tafel. Ich hab Zeit!" if post.attempts<2 else "Ich glaub, %s meint %s."%[PEOPLE[post.source],post.current[1]]
    speech.emit(footer,false)
    sound.emit("miss")
    flashes=.42
    picked=which
    reaction="Daneben"

func _brief() -> void:
    var copy:="Fünf Würfe! Ruf die richtige Frucht, bevor ich sie wieder unten hab. Vier Treffer für ein Kraut."
    var tip:="Auf dem grünen Strich   ·   +1 Erholung pro Volltreffer bei einem Sieg"
    if stall==1:
        copy="Ich spiel dir %d Töne vor. Merk dir die Reihenfolge und spiel sie nach. Dann gibt’s ein Kraut."%_length()
        tip="1 Klack   ·   2 Tick   ·   3 Kling   ·   Du kannst noch mal hören"
    if stamp>=7:
        copy=copy.replace("Vier Treffer für ein Kraut.","Ab vier hast du gewonnen.").replace("Dann gibt’s ein Kraut.","Schaffst du’s auswendig?")
    _page(BRIEF,MENU[stall][0],copy,["Los!","Zurück"],tip)

func _length() -> int:
    return mini(7,3+int(wins[1]))

func _start() -> void:
    caught=0
    perfect=0
    mistakes=0
    pattern.clear()
    result.clear()
    var previous:=-1
    for j in (THROW_COUNT if stall==0 else _length()):
        var n:=_rng.randi_range(0,2)
        if j>1 and previous==n and pattern[j-2]==n: n=(n+1)%3
        pattern.append(n)
        previous=n
    if stall==0:
        _page(TOSS,"Obstflug","",FRUIT,"Vier von fünf   ·   Ruf die Frucht, bevor sie unten ist")
        time=-.42
        index=-1
    else:
        _listen()

func _listen() -> void:
    _page(LISTEN,"Zangensolo","",TAPS,"Rita spielt vor   ·   Merk dir die Reihenfolge")
    index=-1
    time=-.46

func _finish(win: bool) -> void:
    var score:=caught if stall==0 else (pattern.size() if win else index)
    best[stall]=maxi(best[stall],score)
    if win: wins[stall]+=1
    var copy: String
    if stall==0:
        if caught==5:
            copy="Fünf von fünf! Da muss ich wohl anfangen, mit zweien zu üben."
            if perfect>=3: copy="Fünf von fünf und %d direkt am höchsten Punkt. Machst du morgen meine Schicht?"%perfect
        elif win: copy="Vier Treffer! Der Rest zählt als Fallobst."
        else: copy="Du hast %d von fünf. Schau auf die Form. Die Birne hat oben einen Hals."%caught
    else:
        copy="Genau mein Takt! Beim nächsten Mal geb ich dir die Zange und du machst die Musik." if win else "Fast! Hier ist meine Folge. Bei der nächsten Runde hör ich wieder zu."
        if win and pattern.size()==7: copy="Sieben Töne! Komm, jetzt gründen wir ’ne Band. Die Kaiserstraßenzangen."
    var detail:="Rekord   ·   "+str(best[stall])+(" Treffer" if stall==0 else " Töne")
    if stamp==7 and stall==0 and perfect>0:
        detail+="    /    "+str(perfect)+" Volltreffer"
    if not win and stall==1:
        detail="Ritas Folge   ·   "
        for n in pattern: detail+=str(n+1)+"   "
    _page(RESULT,MENU[stall][0],copy,["Noch mal","Zurück","Marktpost"],detail,win)
    if win:
        if stamp>=7: sound.emit("stamp")
        else: _stamp()
        recover.emit(10+perfect if stall==0 else 10)
    else:
        sound.emit("miss")

func _catch(which: int) -> void:
    if cue<0 or picked>=0 or time<.062 or time>WINDOW: return
    picked=which
    var hit:=which==cue
    if hit:
        caught+=1
        var bull:=absf(time-PEAK)<SLACK
        if bull: perfect+=1
        reaction="Volltreffer!" if bull else "Richtig!"
    else:
        reaction="Das war "+String(["ein Apfel","eine Birne","eine Orange"][cue])
    result.append(1 if hit else -1)
    sound.emit("hit" if hit else "miss")
    flashes=.48

func _echo(which: int) -> void:
    beat.emit(which)
    highlight=which
    flashes=.235
    if pattern[index]!=which:
        mistakes+=1
        if mistakes==1:
            _listen()
            footer="Knapp daneben   ·   Noch ein Versuch mit derselben Folge"
        else:
            _finish(false)
        return
    result.append(1)
    index+=1
    if index==pattern.size(): _finish(true)

func choose(which: int) -> void:
    if which<0 or which>=options.size(): return
    match phase:
        HOME:
            match which:
                0:
                    if stall==1 and stamp==7 and not special: _prize()
                    else: _tastes()
                1: _brief()
                2: _post()
                3:
                    _page(REPLY,"Bembel",hint,["Noch was?",MENU[stall][0],"Marktpost"],"Kaiserstraße")
                    asked.emit()
        TASTE_MENU: _taste(which)
        BRIEF,RESULT:
            if which==0: _start()
            elif which==1: _home()
            else: _post()
        DISPATCH: _home()
        DELIVER:
            if which==3: _home()
            else: _delivery(which)
        TOSS: _catch(which)
        LISTEN: pass
        ECHO:
            if which==3: _listen()
            else: _echo(which)
        REPLY:
            if which==0: _home()
            elif which==1: _brief()
            else: _post()

func advance(dt: float) -> void:
    time+=dt
    flashes=maxf(.0,flashes-dt)
    if phase==TOSS:
        if index>=0 and time>=WINDOW and picked<0:
            picked=3
            reaction="Zu spät"
            result.append(-1)
            sound.emit("miss")
            flashes=.33
        if (time>=.0 and index<0) or time>=INTERVAL:
            index+=1
            if index>=pattern.size():
                _finish(caught>=4)
                return
            time=.0
            cue=pattern[index]
            picked=-1
            reaction=""
            pitch.emit(cue)
    elif phase==LISTEN:
        if (time>=.0 and index<0) or time>=.73:
            index+=1
            if index>=pattern.size():
                _page(ECHO,"Zangensolo","",TAPS+["Vorspielen"],"Du bist dran   ·   Spiel Ritas Folge nach")
                index=0
                result.clear()
                return
            time=.0
            cue=pattern[index]
            beat.emit(cue)
            highlight=cue
            flashes=.48
