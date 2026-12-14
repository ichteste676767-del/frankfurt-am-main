extends RefCounted
## Four counter games. Rules and dealing are independent of input, animation
## and rendering. Indices handed to choose() start at one, as on the slips.
const LETTERS:=[
    ["BEMBEL","Der Krug mit den blauen Blumen."],
    ["RÖMER","Drei Giebel und Hochzeitspaare."],
    ["MAINUFER","Hier stehen die Museen in einer Reihe."],
    ["GESTERN","Das Datum der Zeitung für den Fisch."],
    ["FRANKFURT","Auf der Postkarte immer mit Türmen."],
    ["BÖRSE","Wo sich Bulle und Bär gegenüberstehen."],
    ["HENNINGER","Ein Turm wie ein Bierfass in Sachsenhausen."],
    ["HANDKÄS","Mit Musik bestellt. Ohne Kapelle."],
    ["GRÜNEBURG","Ein Park im Westend. Lass den Park weg."],
    ["WÄLDCHE","Hier feiern wir am Dienstag nach Pfingsten."],
    ["BREZEL","Hat zwei Ärmchen und einen Bauch."],
    ["QUELLE","Wo der Fluss anfängt. Und eine gute Meldung."],
    ["KIOSK","Bei mir kriegst du beides. Blätter und Blättchen."],
    ["UMSTIEG","Einmal raus, einmal rein. Hoffentlich rechtzeitig."],
    ["GEPÄCK","Was du trägst, wenn die Rollen klemmen."],
    ["SENFGLAS","Erst scharf, dann Trinkglas."],
    ["SCHOPPEN","Eine kleine Portion flüssiger Apfel."],
    ["EINTRACHT","Bei Heimspielen trägt die Stadt den Adler."],
    ["ZEIL","Vier Buchstaben für sehr viele Tüten."],
    ["MARKT","Wo die sieben Kräuter auf dem Wochenplan stehen."],
    ["KAISER","Eine Straße vorm Bahnhof. Ohne Straße."],
    ["ABFAHRT","Die letzte Zeile, die man beim Rennen liest."],
    ["RÖMERBERG","Gerechtigkeit mit Waage vor dem Rathaus."],
    ["FERNWEH","Tut besonders an Gleis zwölf weh."]
]
const NAMES:=["Ada","Cem","Ute","Max","Ali","Eva","Leo","Mia","Tom","Ari","Ole","Bea"]
const BIDS:=[31,32,41,42,43,51,52,53,54,61,62,63,64,65,11,22,33,44,55,66,21]
const CUP:=250.
const WAIT:=.53
const TAIL:=.17
var rng:=RandomNumberGenerator.new()
var kind:=0
var day:=0
var serial:=0
var line:=""
var sound:=""
var mood:=0
var done:=false
var won:=false
var result:=""
var points:=0
var timer:=.0
# A press closes the spout. The little bit still in the air counts too.
var flight:=.0
var pouring:=false
var volume:=.0
var speed:=.0
var target:=0
var errors: Array[int]=[]
var total_error:=0
# Typesetting.
var answer:=""
var clue:=""
var tiles:=""
var picked:=-1
var moves:=0
var assists:=0
var optimal:=0
# Train compartment (two rows of four, facing).
var seats: Array[int]=[]
var solution: Array[int]=[]
var passengers: Array[String]=[]
var needs: Array[String]=[]
var blocked:=-1
var cursor:=0
var retry:=0
# Mäxchen.
var ours:=0
var his:=0
var dice:=Vector2i.ONE
var claim:=-1
var announced:=-1
var suggested:=-1
var stage:=""
var he_starts:=false
var shaking:=.0
var reveal:=""
var suspicion:=.0
var tell:=0
var wait_action:=""

func start(i: int, date: int, number: int) -> void:
    kind=i
    day=date
    serial=number
    rng.seed=day*17171+serial*83111+i*307
    done=false
    won=false
    points=0
    timer=.0
    result=""
    mood=0
    sound="click"
    match kind:
        0:
            errors.clear()
            total_error=0
            next_cup()
            line="Ruf Stopp, wenn ich am Strich bin. Drei Becher, zusammen höchstens 45 ml daneben."
        1: typeset()
        2: compartment()
        3:
            ours=0
            his=0
            suspicion=.0
            new_hand()

func finish(success: bool, value: int, title: String, reply: String) -> void:
    won=success
    done=true
    points=value
    result=title
    line=reply
    mood=1 if success else -1
    sound="win" if success else "tap"

func advance(dt: float) -> void:
    if done: return
    timer+=dt
    if kind==0 and pouring:
        var elapsed:=minf(timer,flight) if flight>0. else timer
        var t:=maxf(elapsed-WAIT,.0)
        # Integrate the ramp analytically. A slower machine should not change
        # the order or the final amount of a pour.
        volume=minf(CUP,speed*(t-.16*(1.-exp(-t/.16))))
        if volume>=CUP or (flight>0. and timer>=flight):
            pouring=false
            var delta:=roundi(volume)-target
            total_error+=absi(delta)
            errors.append(delta)
            mood=1 if absi(delta)<=15 else -1
            sound="clink"
            line=("Auf den Milliliter! Wie hast du das gemacht?" if delta==0 else
                ("%d ml zu viel. Die Kanne läuft noch ein bisschen nach."%delta if delta>0 else "%d ml Luft. Da passt noch ein Schluck rein."%(-delta)))
            if errors.size()==3:
                finish(total_error<=45,maxi(0,300-total_error),"%d ml daneben"%total_error,
                    "Du kannst mich vertreten. Ich geh mal fünf Minuten vor die Tür." if total_error<=45 else "Wenn ich die Milch schon rieche, mach ich dicht. Versuch’s noch mal.")
    elif kind==3 and shaking>.0:
        shaking=maxf(.0,shaking-dt)
        if shaking==.0:
            _resolve()

func choose(number: int) -> void:
    if done: return
    mood=0
    match kind:
        0:
            if number!=1: return
            if pouring:
                if flight<=.0:
                    flight=maxf(WAIT,timer)+TAIL
                    sound="stop"
            else:
                next_cup()
                timer=.0
                pouring=true
                sound="pour"
                line=["Ein bisschen Platz für Milch.","Der hier geht rüber zur Presse.","Und jetzt der für mich. Ruhige Hand!"][errors.size()]
        1: exchange(number)
        2: place(number)
        3: bluff(number)

func next_cup() -> void:
    flight=.0
    volume=.0
    pouring=false
    target=rng.randi_range(10,22)*10
    speed=90.+errors.size()*22.+rng.randf_range(-8.,12.)

func typeset() -> void:
    var pick: int=posmod(day+serial*7,LETTERS.size())
    answer=LETTERS[pick][0]
    clue=LETTERS[pick][1]
    tiles=answer
    var bag:=range(answer.length())
    while bag.size()>1:
        var a: int=bag.pop_at(rng.randi_range(0,bag.size()-1))
        var b: int=bag.pop_at(rng.randi_range(0,bag.size()-1))
        swap(a,b)
    if tiles==answer: tiles=tiles.right(-1)+tiles[0]
    optimal=0
    for j in tiles.length():
        if tiles[j]!=answer[j]: optimal+=1
    optimal=ceili(optimal*.5)
    picked=-1
    assists=0
    moves=0
    line="Die Lettern sind mir runtergefallen. Nenn mir zwei Nummern zum Tauschen."
    sound="paper"

func swap(a: int,b: int) -> void:
    var c:=tiles[a]
    tiles[a]=tiles[b]
    tiles[b]=c

func exchange(number: int) -> void:
    var i:=number-1
    if number==0:
        i=0
        while tiles[i]==answer[i]: i+=1
        picked=-1
        for j in tiles.length():
            if tiles[j]==answer[i] and tiles[j]!=answer[j]:
                picked=j
                if answer[j]==tiles[i]: break
        assists+=1
        line="Da. Ich hab dir das %s gesetzt."%answer[i]
    if i<0 or i>=tiles.length(): return
    sound="click"
    if picked<0 or i==picked:
        picked=-1 if picked==i else i
        return
    swap(picked,i)
    picked=-1
    moves+=1
    sound="type"
    if tiles==answer:
        finish(true,maxi(0,30+optimal-moves-assists*3),answer+"  ·  %d Züge"%moves,
            "Druckreif. Du sitzt morgen mit am Tisch bei der Blattkritik." if assists==0 else "Das Wort setzen wir morgen auf Seite eins. Deinen Namen drunter?")
    elif number!=0:
        line=["Noch nicht ganz. Lies mal laut.","Ein Buchstabe macht aus Main gleich mein.","Ich halte dir die erste Seite frei."][moves%3]

static func window(i: int) -> bool:
    return i%4 in [0,3]

func compartment() -> void:
    # Construct from a valid seating, then forget the arrangement. Any
    # satisfying permutation is accepted, including mirrored alternatives.
    var side:=rng.randi_range(0,1)*3
    var aisle:=1 if side==0 else 2
    var a:=4*rng.randi_range(0,1)+side
    var b:=a-side+aisle
    var c:=a^4
    var e:=(a^3)^(4*rng.randi_range(0,1))
    var f:=e^1
    var g:=e^4
    var bag:=NAMES.duplicate()
    var variants:=[0,1,2,3]
    for j in variants.size():
        var k:=rng.randi_range(j,3)
        var v: int=variants[j]
        variants[j]=variants[k]
        variants[k]=v
    var pair: int=variants[0]
    solution.assign([[a,b,c,e,f,g],[a,c,b,f,g,e],[b,a,c,g,e,f],[c,a,b,e,g,f]][pair])
    blocked=(b^4) if rng.randi_range(0,1)==1 else (f^4)
    passengers.clear()
    seats.clear()
    for i in 6:
        passengers.append(bag.pop_at(rng.randi_range(0,bag.size()-1)))
        seats.append(-1)
    cursor=0
    retry=0
    needs.clear()
    for j in 6:
        var s:=solution[j]
        var relation:="Fenster" if window(s) else "Gang"
        if j in [1,2,4,5]:
            for k in range(j-1,-1,-1):
                var diff:=solution[k]^s
                if diff in [1,4]:
                    relation=("neben " if diff==1 else "gegenüber ")+passengers[k]
                    break
        if j==3: relation+=", andere Seite"
        needs.append(relation)
    line="Sechs Leute, zwei Reihen. Der Gang ist in der Mitte. Gruppe zwei sitzt auf der anderen Gangseite als Gruppe eins."
    sound="paper"

func valid(i: int) -> bool:
    var seat:=seats[i]
    if seat<0 or seat==blocked: return false
    if seats[0]>=0 and (((seats[0]^seat)&2)!=0)!=(i>=3): return false
    if needs[i].begins_with("neben") or needs[i].begins_with("gegenüber"):
        var other:=passengers.find(needs[i].get_slice(" ",1))
        return seats[other]>=0 and seat==(seats[other]^(1 if needs[i].begins_with("neben") else 4))
    if window(seat)!=window(solution[i]): return false
    return true

func place(number: int) -> void:
    if number==0:
        cursor=wrapi(cursor+1,0,6)
        sound="click"
        return
    if number<1 or number>8: return
    if number-1==blocked:
        line="Der Sitz ist gesperrt. Die Lehne hängt am seidenen Faden."
        sound="tap"
        return
    var k:=seats.find(number-1)
    if k>=0: seats[k]=seats[cursor]
    seats[cursor]=number-1
    sound="stamp"
    for j in 6:
        cursor=(cursor+1)%6
        if seats[cursor]<0: return
    for j in 6:
        if not valid(j):
            cursor=j
            retry+=1
            mood=-1
            line="Da stimmt was nicht. %s möchte %s. Wählen Sie einen neuen Platz zum Tauschen."%[passengers[j],needs[j].replace("Gang","an den Gang").replace("Fenster","ans Fenster")]
            return
    finish(true,maxi(0,20-retry),"Alle sechs an Bord","Alle zufrieden. Das schafft bei uns sonst nur der Mann mit dem Kaffeewagen.")

func new_hand() -> void:
    claim=-1
    announced=-1
    suggested=-1
    tell=0
    reveal=""
    shaking=.0
    stage="first"
    he_starts=(serial+ours+his)%2==1
    line="Höher ansagen oder aufdecken. Flunkern erlaubt! Pasch schlägt Zahlen, 21 schlägt alles. Wer zweimal gewinnt, gewinnt den Abend." if ours+his==0 else ("Jetzt bin ich zuerst dran." if he_starts else "Du fängst an. Gib mir den Becher.")
    sound="clink"

func _roll() -> void:
    var a:=rng.randi_range(1,6)
    var b:=rng.randi_range(1,6)
    dice=Vector2i(maxi(a,b),mini(a,b))

func rank_now() -> int:
    return BIDS.find(dice.x*10+dice.y)

func adjust_bid(delta: int) -> void:
    if stage=="player" and shaking<=.0:
        suggested=wrapi(suggested+delta,claim+1,BIDS.size())
        sound="click"

func _shake(action: String) -> void:
    shaking=.91
    wait_action=action
    sound="dice"
    line="Pssst. Jetzt hört man die Würfel bis nach Offenbach."

func bluff(number: int) -> void:
    if shaking>.0: return
    match stage:
        "first":
            if number==1: _shake("willi" if he_starts else "player")
        "player":
            if number!=1 and number!=2: return
            if number==2: suggested=BIDS.size()-1
            announced=suggested
            var confidence:=float(announced)/20.
            var jump:=.076*maxi(0,announced-claim-5) if claim>=0 else .0
            var chance:=.07+.28*pow(confidence,3.)+jump+suspicion
            if claim>=13: chance*=.65
            if announced==20 or rng.randf()<clampf(chance,.08,.88):
                var honest:=rank_now()>=announced
                suspicion=clampf(suspicion+(-.13 if honest else .18),-.16,.23)
                settle_hand(honest,"Du sagst %d. Ich schau nach. Da liegt %d!"%[BIDS[announced],BIDS[rank_now()]])
            else:
                claim=announced
                _shake("willi")
        "willi":
            if number==1:
                settle_hand(rank_now()<claim,"Ich hab %d gesagt. Unterm Becher liegt %d."%[BIDS[claim],BIDS[rank_now()]])
            elif number==2 and claim<20:
                _shake("player")
        "next":
            if number==1: new_hand()

func _resolve() -> void:
    _roll()
    if wait_action=="player":
        stage="player"
        suggested=maxi(rank_now(),claim+1)
        line="Dein Wurf. Sag an! Mit den Pfeilen kannst du die Zahl ändern." if suggested==rank_now() else "Der reicht nicht. Schau mir in die Augen und lüg."
    else:
        stage="willi"
        var fake:=rank_now()<=claim or (rank_now()<17 and rng.randf()<.24)
        claim=rank_now() if not fake else mini(20,maxi(rank_now(),claim)+rng.randi_range(1,3))
        # Tells are useful without ever being a guarantee.
        tell=1 if rng.randf()<(.67 if fake else .33) else -1
        line=("Also … ganz sicher %d. Hand drauf!" if tell>0 else "Ich sag %d. Jetzt bist du dran.")%BIDS[claim]
        if claim==20: line="Mäxchen! Den musst du aufdecken."
    sound="tap"

func settle_hand(point: bool,reason: String) -> void:
    if point: ours+=1
    else: his+=1
    stage="next"
    tell=0
    reveal="%d"%BIDS[rank_now()]
    mood=1 if point else -1
    sound="tap"
    line=reason+(" Punkt für dich." if point else " Punkt für mich.")
    if ours==2 or his==2:
        finish(ours==2,ours*10-his,"%d zu %d"%[ours,his],line+(" Revanche?" if ours==2 else " Noch ’ne Runde?"))
