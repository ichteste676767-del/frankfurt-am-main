extends "res://play/stand.gd"
## Four places to spend an evening at Pit's Wasserhäuschen.
## Only the shared cash ledger persists. Horst, the league, bottle returns
## and the newspaper archive remember the current play session.
const Table=preload("res://play/durstfink_domino.gd")
const Echo=preload("res://play/durstfink_echo.gd")
const Caps=preload("res://play/durstfink_deckel.gd")
const Shift=preload("res://play/durstfink_schicht.gd")
const Press=preload("res://play/durstfink_druck.gd")
const Pane=preload("res://play/durstfink_fenster.gd")
const Snack=preload("res://play/durstfink_imbiss.gd")
const Sound=preload("res://play/durstfink_klang.gd")
const DESK:="kiosk_customer"
const RACK:="kiosk_press"
const SEAT:="kiosk_player"
const WINDOW:="kiosk_window"
const OK_KEYS:=[KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
const GOODS:=["Kaffee","Wasser","Apfelwein","Käsebrötchen","Taunus-Echo"]
const PRICES:=[200,100,300,300,200]
const HEALTH:=[13,8,6,29]
const SALES:=["Kaffee   2 €","Wasser   1 €","Apfelwein   3 €","Käsebrötchen   3 €","Taunus-Echo   2 €"]
const STAMPS:=[
    "Kaffee","Wasser","Apfelwein","Käsebrötchen","Taunus-Echo","Pfand","Horst","Domino",
    "Sieg","Rätsel","Aushilfe","Fenster","Leserbrief","Reportage","Sechs Richtige","Platz eins"
]
const THANKS:=[
    "Den ersten Schluck im Stehen. Der Rest schafft’s eh nicht bis zur Tür.",
    "Die Flasche hat noch 25 Cent Pfand. Bring sie mir wieder.",
    "Ein Schoppe im Gerippten. Bloß nicht am glatten Rand packen.",
    "Der Käse guckt auf beiden Seiten raus. So muss das."
]
const ALIASES:=["Doppelnull","Bembel","Gallusblitz","Nachtfink"]
const SCHICHT:=[
    ["Einmal hat mir einer um halb zwei ’ne Blechdose in die Hand gedrückt. »Für den Fahrer.« Was hättste gemacht?",
        "Reingucken","Zum Fundbüro","Hab ich auch. War ein einziger Dominostein drin. Doppelblank. Und ein Zettel.",
        "Vorbildlich. Ich hab reingeguckt. Ein weißer Dominostein ohne Punkte und ein Zettel."],
    ["Auf dem Zettel stand: »Letzte Runde am Wasserhäuschen. Frag nach der Frau, die immer gewinnt.«",
        "Leyla vom Aushang?","War’s deine Mutter?","Hab ich auch gedacht. Leyla hat nur gelacht und nach hinten gezeigt.",
        "Meine Mutter ließ mich manchmal gewinnen. Die hier nie. Leyla hat nach hinten gezeigt."],
    ["Hinten stand eine alte Dame mit ’nem Knirps. »Du bist der Fahrer, der jeden Abend wartet?« Woher wusste sie das?",
        "Sie fährt mit dir","Vielleicht vom Pit?","Die seh ich zum ersten Mal, dachte ich. Dann machte sie den Schirm auf.",
        "Pit kann nix für sich behalten. Aber diesmal war’s der Schirm. Sie hat ihn aufgespannt."],
    ["Blau mit gelben Sternen. Auf den Schirm wart ich seit Jahren an der letzten Haltestelle. Aufs Gesicht hab ich nie geguckt.",
        "Und die Blechdose?","Verknallt, Horst?","Sie packt ihre Steine aus. Einer fehlt. Klar, der war ja bei mir.",
        "In die Pünktlichkeit, ja. Dann holt sie ihre Steine raus. Einer fehlt. Meiner."],
    ["Ich leg die Doppelnull vor sie hin. »Für jede Minute, die du auf mich wartest, spiel ich eine Runde mit dir.«",
        "Wie viele waren’s?","Hat sie dich besiegt?","Wir waren nach zwölf noch nicht durch. Ich hab zehn verloren.",
        "Zehnmal. Zweimal war ich besser. Sagt sie. Ich glaub, sie hat mich gelassen."],
    ["Jetzt fahr ich früher. Und sie spielt mittags. Die Dose lässt sie für die Spätschicht hier. Was schreiben wir drauf?",
        "Hier wartet einer","Einer geht noch","Hier wartet einer. Ja. Den Tisch halten wir frei, gell?",
        "Einer geht noch. Hätt sie gesagt. Also gut. Misch die Steine."]
]
const TALES:=[
    "Wenn einer in die volle Bahn ruft »Ist da noch Platz?«, sagt nie einer ja. Aber alle rutschen.",
    "Griesheim erkennt man mit geschlossenen Augen. Ich mach sie natürlich erst im Depot zu.",
    "Einmal hat ein Gast zum Abschied »Gute Nacht, Chef« gesagt. Eine ganze Woche bin ich mit Krawatte gefahren.",
    "Im Fundbüro stand mal ein Bügelbrett. Ich will wissen, was der unterwegs vorhatte.",
    "Meine Lieblingshaltestelle? Die vor deiner. Da weißt du, gleich bist du daheim.",
    "Die Leute fragen, wann die nächste kommt. Keiner fragt, wann ich nach Hause komm. Außer Pit.",
    "Ich hab mir mal im Urlaub ’ne Fahrkarte gekauft. Bin zwei Stationen mitgefahren. Einfach nur hinten sitzen.",
    "Wenn die Schiene in der Kurve singt, summ ich die zweite Stimme. Hab ja sonst keinen im Führerstand."
]
var paper:=Echo.new()
var pane:=Pane.new()
var table:=Table.new()
var caps:=Caps.new()
var shift:=Shift.new()
var printshop:=Press.new()
var sound:=Sound.new()
var snack: Snack
var visits:={}
var mode:=""
var title:=""
var line:=""
var choices: Array=[]
var cursor:=0
var columns:=2
var note:=""
var note_time:=.0
var age:=.0
var avatar
var focus:=Vector3.INF
var framed:=false
var pad:=false
var bottles:=0
var refunds:=0
var orders:=[0,0,0,0]
var carried:=-1
var gifts:=0
var stamps:={}
var redeemed:=0
var served_best:=0
var cap_best:=0
var rounds:=0
var wins:=0
var draws:=0
var score:=0
var solved:=0
var last_result:=0
var playing:=false
var chapter:=0
var ending:=""
var alias_name:=""
var pointed:={}
var stamp_time:=.0
var last_stamp:=""
var _start_yaw:=.0
var _steered:=false
var tale:=0
var sheet: Dictionary={}
var page:=0
var wire:=0
var clipping: Dictionary={}
var _pause:=.0

func setup(app) -> void:
    super.setup(app)
    table.rng.randomize()
    shift.rng.randomize()
    caps.rng.randomize()
    add_child(sound)
    game.player.splashed.connect(_splash)
    game.club.dance_won.connect(_dance)
    if game.klang.mix: sound.bus=game.klang.mix.body

func _clock() -> String:
    var minutes:=posmod(int(game.city.weather.hours*60.),1440)
    return "%02d:%02d"%[minutes/60,minutes%60]

func _splash(_where: Vector3,_velocity: Vector3) -> void:
    paper.splash(_clock())

func _dance(hits: int) -> void:
    paper.dance(hits,_clock())

func stations() -> Dictionary:
    return {DESK:["Bei Pit bestellen · Durstfink",1.77],RACK:["Taunus-Echo lesen",1.53],
        SEAT:["Horst · Domino & Geschichten",1.68],WINDOW:["Kronkorken am Fenster",1.46]}

func begin(at: String) -> void:
    if active: finish()
    if not stations().has(at) or not venue.spots.has(at): return
    super.begin(at)
    avatar=game.player.avatar
    if game.kaiser.people: _start_yaw=game.camera.yaw
    visits[at]=visits.get(at,0)+1
    age=.0
    note_time=.0
    _pause=.0
    pad=not Input.get_connected_joypads().is_empty()
    match site:
        DESK: _shop()
        SEAT:
            _address()
            _horst()
        RACK:
            _news()
            if paper.at_scene: _assignment()
        WINDOW: _window()

func finish() -> void:
    if avatar and is_instance_valid(avatar) and focus.is_finite() and avatar.attention==focus:
        avatar.attention=Vector3.INF
    if framed: game.camera.conversation(Vector3.INF)
    framed=false
    if _steered:
        game.camera.yaw=_start_yaw
        _steered=false
    focus=Vector3.INF
    avatar=null
    mode=""
    sheet={}
    note_time=.0
    stamp_time=.0
    if snack: snack.stop(game.player)
    sound.hush()
    super.finish()

func _address() -> void:
    if game.kaiser.people:
        if site==SEAT: game.kaiser.people.address("kiosk_local",2.4)
        elif site==DESK: game.kaiser.people.address("kiosk_seller",2.2)

func _show(next: String,head: String,body: String,options: Array,cols:=2) -> void:
    mode=next
    title=head
    line=body
    choices=options
    columns=mini(cols,maxi(1,options.size()))
    cursor=0
    note_time=.0

func _note(text: String,seconds:=3.4) -> void:
    note=text
    note_time=seconds

func _stamp(id: String) -> void:
    if stamps.has(id): return
    stamps[id]=true
    last_stamp=id
    stamp_time=4.

func coupons() -> int:
    return floori(stamps.size()/4.)-redeemed

func _usual() -> int:
    return orders.find(orders.max())

func _shop() -> void:
    var welcome:="Gude! Horst ist schon rechts am Tisch. Die Zeitung liegt links am Fenster."
    if carried>=0: welcome="%s für Horst ist schon bezahlt. Hinten rechts am Tisch abgeben!"%GOODS[carried]
    elif coupons()>0: welcome="Vier Stempel voll! Unter „Extras“ kriegst du einen Kaffee aufs Haus."
    elif bottles>0: welcome="Bring mir deine Flaschen. Unter „Extras“ gibt’s %s Pfand zurück."%game.euro(bottles*25)
    elif orders.max()>0: welcome="Wieder %s? Oder willst du mir heute hier mal ’ne Schicht helfen?"%GOODS[_usual()]
    elif game.city.weather.rain>.44: welcome="Komm rein, es schüttet. Den Schirm kannste da abstellen."
    elif game.city.weather.rain>.05: welcome="Feiner Niesel. Den merkste erst, wenn der Kaffee überläuft."
    if alias_name!="": welcome="Gude, "+alias_name+"! "+welcome.trim_prefix("Gude! ")
    _show("shop","Pit   /   Wasserhäuschen",welcome,SALES+["Extras & Aushilfe"],3)

func _extras() -> void:
    _show("extras","Pit   /   Hinter der Kasse","Pro Sorte, Spiel und Gefallen gibt’s einen Stempel. Vier sind ein Kaffee. Heute hast du %d."%stamps.size(),
        ["Für Horst holen","Aushilfe spielen","Pfand   "+game.euro(bottles*25),"Freikaffee   × %d"%coupons(),"Stempelkarte","Zur Theke"],3)

func _order(i: int,gift:=false,free:=false) -> void:
    if i==4:
        _news()
        return
    if gift and carried>=0:
        _note("Du hast schon etwas für Horst. Bring es erst zum Tisch.")
        return
    var price:=0 if free else int(PRICES[i])
    if game.cash<price:
        _note("Noch %s fehlen. Am Fenster und am Tisch spielst du gratis."%game.euro(price-game.cash))
        return
    if free:
        if coupons()<1: return
        redeemed+=1
    else:
        game.earn(-price,GOODS[i]+(" für Horst" if gift else " · Durstfink"))
    sound.play("glass" if i in [1,2] else ("paper" if i==3 else "tile"))
    _address()
    if gift:
        carried=i
        _show("receipt","Für Horst   /   "+GOODS[i],"Hinten rechts am Tisch. Drück dort E und gib’s ihm selbst. Bis dahin heb ich’s dir auf.",["Zum Tisch gehen","Weiter bestellen"])
        return
    if game.player.has_method("play_event"):
        if not snack:
            snack=Snack.new()
            add_child(snack)
        snack.take(game.player,i)
    var before: int=game.ordnung.health
    game.ordnung.health=mini(100,before+HEALTH[i])
    game.player.stamina=1.
    orders[i]+=1
    if not free: _stamp(GOODS[i])
    if i==1: bottles+=1
    var gain: int=game.ordnung.health-before
    var sub: String="Ausdauer voll"+("   ·   +%d Leben"%gain if gain>0 else "")
    _show("receipt",GOODS[i]+"   /   "+("aufs Haus" if free else game.euro(price)),THANKS[i]+"   "+sub,["Danke, Pit!","Weiter bestellen","Extras & Aushilfe"],3)

func _extra(i: int) -> void:
    match i:
        0:
            if carried>=0:
                _note("%s für Horst ist schon bezahlt. Am Tisch mit ihm reden."%GOODS[carried])
            else:
                _show("gift","Eine Runde für Horst","Was willst du ihm mitbringen? Das Pfand für sein Wasser behält Horst.",SALES.slice(0,4)+["Zurück"],3)
        1: _brief()
        2:
            if bottles==0:
                _note("Wasser für dich kostet 1 € inklusive 25 Cent Pfand.")
                return
            var count:=mini(bottles,floori((99999999-game.cash)/25.))
            if count<=0:
                _note("Dein Geldbeutel ist voll.")
                return
            game.earn(25*count,"Flaschenpfand")
            bottles-=count
            refunds+=count
            _stamp("Pfand")
            _extras()
            _note("%d zurück   ·   +%s"%[count,game.euro(25*count)])
        3:
            if coupons()>0: _order(0,false,true)
            else: _note("Noch %d neue Stempel bis zum nächsten Kaffee."%(4-stamps.size()%4))
        4:
            var head:="Stempelkarte   /   %d von %d"%[stamps.size(),STAMPS.size()]
            var info:="Vier verschiedene Stempel für einen Kaffee. Freikaffees: %d. Gilt für diese Spielsitzung."%coupons()
            _show("stamps",head,info,["Zurück zu Pit"])
        5: _shop()

func _brief() -> void:
    _show("brief","Pits Aushilfe   /   Bestwert %d von 6"%served_best,"Sechs Gäste. Leg die passenden Sachen auf die Theke, Reihenfolge egal. Für vier richtige Bestellungen gibt’s einen Stempel. Kein Einsatz!",["Schicht starten","Zurück"])

func _horst() -> void:
    var greet:="Horst, aus Griesheim. Fahr Straßenbahn. Jetzt fahr ich höchstens noch dich an die Wand. Eine Runde?"
    if carried>=0: greet="Für mich? Komm her, stell’s zwischen die Steine. Ich schieb die Doppelnull rüber."
    elif playing: greet="Hab alles liegen lassen. Kein Mensch war an deinen Steinen. Nicht mal ich."
    elif ending!="": greet="„%s“ steht auf der Dose. Unser Spruch. Komm, stell dich dazu."%ending
    elif visits.get(SEAT,0)>1:
        if last_result>0: greet="Na, Meister? Ich hab die Steine nachgezählt. Alle da. Diesmal spiele ich mit Brille."
        elif rounds>0: greet="Wieder da! Ich hab die Doppelnull schon gewärmt. Oder soll ich vom Fahrdienst erzählen?"
        else: greet="Da biste ja. Ich wollt grad gehen. Wie vor ’ner Stunde auch schon."
    if not playing and carried<0 and visits[SEAT]>1:
        var threads: Array=[
            [paper.filed>0,"file","Die Kolumne im Echo ist von dir? Leg mir die nächste Ausgabe zurück, ich les im Depot vor."],
            [paper.splashes>0,"swim","Im Wasser gewesen? Bei mir in der Bahn setzt du dich aber auf ’ne Zeitung."],
            [paper.best_dance>0,"dance","Das mit dem Tanzduell hat sich rumgesprochen. Kannste Walzer? Ich zähl bis drei."],
            [cap_best>0,"cap","Die Fensterbank ist schief. Sonst hätt ich das mit den Kronkorken besser hingekriegt."],
            [served_best==6,"shift","Sechs Leute am Stück glücklich gemacht? Bei mir steigen so viele nicht mal gleichzeitig ein."],
            [score>18,"title","Leyla hat schon zweimal nach der Tabelle geguckt. Ich hab den Zettel sicherheitshalber festgeklebt."]
        ]
        for row in threads:
            if row[0] and not pointed.has(row[1]):
                greet=row[2]
                pointed[row[1]]=true
                break
    if alias_name!="": greet="Ei, "+alias_name+"! "+greet
    _show("horst","Horst   /   Griesheim",greet,
        ["Weiterspielen" if playing else "Letzter Stein","Rätseldose   %d/10"%solved,"Feierabend","Echo zeigen",GOODS[carried]+" geben" if carried>=0 else "Was trinken?","Rangliste"],3)
    if carried>=0: cursor=4

func _talk(i: int) -> void:
    _address()
    match i:
        0:
            if playing:
                _show("game","","",[])
            else:
                _show("rules","Letzter Stein   /   Kein Einsatz","Sieben Steine, kein Nachziehen. Gleiche Augen aneinanderlegen. Wer leer ist, gewinnt. Passen beide, zählen die wenigsten Augen.",["Austeilen","Rangliste","Zurück"],3)
        1:
            if playing:
                _show("park","Noch ’ne Partie offen","Wenn wir die Dose aufmachen, räumen wir das laufende Spiel ab. Die Punkte auf dem Aushang bleiben.",["Weiterspielen","Abräumen & Rätsel","Zurück"],3)
            else: _puzzle()
        2: _story()
        3:
            if paper.archive.is_empty():
                _note("Hol ein Taunus-Echo für 2 € bei Pit oder am Zeitungsständer.")
            else:
                clipping=paper.archive.front()
                _clip()
        4:
            if carried<0:
                _show("reply","Horst   /   Letzte Bestellung","Bei Pit unter Extras. Ein Kaffee wär gut. Ach, weißt was? Überrasch mich.",["Zurück an den Tisch"])
            else:
                var reactions:=["Genau so. Schwarz wie der Tunnel. Den ersten Schluck kriegt die Oberlippe.","Mit Sprudel? Prima. Das Pfand kommt in die Dose für die Weihnachtstour.","Auf dich! Nach Feierabend schmeckt der sogar auf dieser Seite vom Main.","Danke. Eine Hälfte jetzt, eine in der Früh. Quatsch. Beide jetzt."]
                var snack: int=carried
                carried=-1
                gifts+=1
                _stamp("Horst")
                sound.play("glass")
                _show("reply","Horst   /   "+GOODS[snack],reactions[snack],["Zurück an den Tisch","Wie war die Schicht?"])
        5: _rank()

func _clip() -> void:
    var lead: Dictionary=clipping.pages[0]
    _show("clipping","Horst   /   Echo Nr. %d"%clipping.nr,"»%s«   %s"%[lead.head,lead.reply],["Nächster Ausschnitt","An den Tisch"])

func _story() -> void:
    _address()
    if chapter<SCHICHT.size() and stamps.size()>=chapter:
        var row: Array=SCHICHT[chapter]
        _show("story","Die Blechdose   /   %d von %d"%[chapter+1,SCHICHT.size()],row[0],[row[1],row[2],"Später"],3)
    else:
        var more:="Noch %d neue Stempel für den nächsten Teil."%(chapter-stamps.size()) if chapter<SCHICHT.size() else "Die Blechdose   /   "+ending
        _show("more",more,TALES[tale%TALES.size()],["Noch ’ne Geschichte","Zurück"])
        tale+=1

func ranking() -> Array:
    var board: Array=[["Leyla",18],["Rudi",16],["Miro",10],["Toni",7]]
    var pos:=0
    while pos<board.size() and board[pos][1]>=score: pos+=1
    board.insert(pos,[alias_name if alias_name!="" else "Du",score])
    return board

func _rank() -> void:
    var title_:="Spitzenplatz!" if score>18 else "Noch %d bis zur Spitze"%(19-score)
    var record:="Siege %d   /   Remis %d   /   Verloren %d"%[wins,draws,rounds-wins-draws]
    _show("rank","Nachtschicht   /   "+title_,"Sieg +3, Remis +1, jedes neue Rätsel +1.   "+record,["An den Tisch","Rätseldose","Tischname"],3)

func _nickname() -> void:
    if rounds+solved==0:
        _note("Spiel erst eine Partie zu Ende oder lös ein Rätsel.")
        return
    _show("alias","Horst   /   Wie nenn ich dich?","So kommt’s auf den Aushang. Pit hört mit. Und das Echo erst recht.",ALIASES+["Kein Name","Zurück"],3)

func _league(points: int) -> void:
    var previous:=score
    score+=points
    if previous<=18 and score>18:
        _stamp("Platz eins")
        sound.play("bell",1.17)
        _note("Leyla überholt! Deine Sonderausgabe wartet am Zeitungsständer.",7.)

func _puzzle() -> void:
    var level:=solved%Table.PUZZLES.size()
    _show("puzzle","Offene Hand   /   "+Table.NAMES[level],"Horst zeigt seine Steine. Nur ein erster Zug führt sicher zum Sieg. Er spielt perfekt. Passen beide, gewinnt die Hand mit weniger Augen.",["Rätsel %d spielen"%(level+1),"An den Tisch"])

func _deal(level:=-1) -> void:
    playing=true
    table.deal(level,rounds%2==0)
    sound.play("tile",.78)
    _show("game","","",[])

func _table_key(k: Key) -> void:
    if not table.turn or table.result!=Table.RUNNING: return
    var moves:=table.options(table.me,table.ends())
    if k in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN]:
        table.cycle(-1 if k in [KEY_LEFT,KEY_UP] else 1)
        note_time=.0
        return
    if k>=KEY_1 and k<=KEY_7:
        var i:=int(k)-KEY_1
        if i>=table.me.size(): return
        var hits: Array=[]
        for m in moves:
            if m.x==i: hits.append(m)
        if hits.is_empty():
            _note("Der passt nicht. Such eine der beiden Außenzahlen.",1.65)
            return
        if hits.size()>1:
            if table.selected==i: table.cycle(1 if table.side==0 else -1)
            else: table.choose(i)
            _note("Beide Enden passen. Pfeil wechselt, E legt an.",2.2)
            return
        table.choose(i)
    elif k not in OK_KEYS: return
    _play(Vector2i(table.selected,table.side))

func _play(move: Vector2i) -> void:
    if not table.play(move): return
    note_time=.0
    sound.play("tile",.69 if table.passed else (1.13 if table.last_from_me else .95))
    if not table.last_from_me: _address()
    if table.result==Table.RUNNING: return
    playing=false
    _pause=.32
    var sum_text:="Augen   ·   Du %d   /   Horst %d"%[table.pips(table.me),table.pips(table.horst)]
    if table.puzzle>=0:
        if table.result>0:
            var first:=table.puzzle==solved
            if first:
                solved+=1
                _stamp("Rätsel")
            _show("puzzle_win","Gelöst   /   "+Table.NAMES[table.puzzle]+("   +1" if first else ""),"„Der erste Stein war der Knackpunkt.“   "+sum_text,["Nächstes Rätsel","Zurück"],2)
            if first: _league(1)
        else:
            _show("puzzle_loss","Endstation   /   "+Table.NAMES[table.puzzle],"„Such einen Weg, bei dem ich passen muss.“   "+sum_text,["Noch einmal","Zurück"])
        return
    _stamp("Domino")
    last_result=table.result
    rounds+=1
    wins+=int(table.result>0)
    draws+=int(table.result==0)
    if table.result>0: _stamp("Sieg")
    var end: String=["Horst gewinnt","Gleichstand   +1","Du gewinnst   +3"][table.result+1]
    var banter: String=["„Aussteigen, Endstation!“","„Halb so wild. Jeder eine Hälfte.“","„Das steht garantiert gleich im Echo.“"][table.result+1]
    _show("final",end+"   /   "+("Blockade" if table.passed else "Letzter Stein"),banter+"   "+sum_text,["Revanche","Rangliste","Zu Horst"],3)
    _league([0,1,3][table.result+1])
    if table.result>0: sound.play("bell")

func _news(buy_now:=false) -> void:
    if not buy_now or sheet.is_empty(): sheet=paper.refresh(self)
    page=0
    if buy_now and not sheet.owned:
        if game.cash<200:
            _note("Für das Echo fehlen noch "+game.euro(200-game.cash))
            return
        game.earn(-200,"Taunus-Echo Nr. %d"%sheet.nr)
        paper.buy()
        _stamp("Taunus-Echo")
    sound.play("paper")
    _read()

func _read() -> void:
    var buttons: Array
    if sheet.owned:
        buttons=["Umblättern","Vorige Seite","Lokalreporter","Leserbrief" if not sheet.letter else "Brief gedruckt","Archiv","Zurück"]
    else:
        buttons=["Kaufen   2 €","Presse weltweit","Archiv","Zurück"]
        if paper.beat>=0: buttons.append("Meine Reportage")
    _show("read","Taunus-Echo",("Dein Exemplar   ·   Seite %d / %d"%[page+1,sheet.pages.size()]) if sheet.owned else "Titelseite frei   •   Im Heft: Deine Stadt, Leserbriefe und eine bezahlte Reportage.",buttons,1)

func _reader(i: int) -> void:
    if not sheet.owned:
        match i:
            0: _news(true)
            1: _wire()
            2: _archive()
            3: _return_from_press()
            4: _assignment()
        return
    match i:
        0,1:
            page=posmod(page+(1 if i==0 else -1),sheet.pages.size())
            sound.play("paper",1.14)
            _read()
            cursor=i
        2: _assignment()
        3:
            if sheet.letter: _news()
            else:
                _show("letter","Schreib ans Echo","Wie lautet deine Antwort auf »%s«?"%sheet.pages[0].head,["Stimmt. Und ich war noch bescheiden.","So groß stand das nicht auf meinem Deckel.","Druckt lieber mal, was Horst im Schilde führt!","Doch nicht schreiben"],1)
        4: _archive()
        5: _return_from_press()

func _archive() -> void:
    var n:=paper.archive.size()
    if n==0:
        _note("Gekaufte Ausgaben landen hier. Du kannst sie Horst zeigen.")
        return
    sheet=paper.archive.front()
    page=0
    _browse()

func _browse() -> void:
    _show("archive","Deine Ausschnitte","Ausgabe %d von %d. Pit hebt die letzten acht für dich auf."%[paper.archive.find(sheet)+1,paper.archive.size()],["Diese lesen","Älter","Neuer","Heutiges Echo","Presse weltweit"],1)

func _return_from_press() -> void:
    if site==DESK: _shop()
    elif site==WINDOW: _window()
    else: finish()

func _wire() -> void:
    var row: Array=Echo.WIRE[wire]
    sound.play("paper",.89)
    _show("wire",row[0]+"   /   "+row[1],row[2]+"   •   "+row[3],["Nächste Zeitung","Vorige","Zum Echo"],3)

func _assignment() -> void:
    if paper.beat<0 and paper.filed>=Echo.BEATS.size():
        _show("press_done","Nachtredaktion   /   8 von 8","Alle acht Reportagen im Druck. Pit: „Wenn du hier deinen Namen draufschreibst, ist das schon fast ein Buch.“",["Zum Echo"])
        return
    var data: Array=Echo.BEATS[paper.filed]
    if paper.at_scene:
        _show("file","Redaktionsschluss   /   "+data[1],"Welchen Text gibst du ab? Das Echo zahlt einmalig 5 € Honorar.",[data[3],data[4],"Erst später"],1)
        return
    var key_name:=OS.get_keycode_string(data[0])
    var how:="Geh am Kartenziel ein paar Schritte zu Fuß und komm zum Echo zurück. 5 € Honorar. Karte: M, %s. Rückweg: M, E."%key_name
    _show("assignment","Nachtredaktion   /   "+data[1],data[2]+"   "+how,
        ["Annehmen" if paper.beat<0 else "Unterwegs","Ziel auf Karte setzen","Zur Zeitung"],3)

func _accept(mark: bool) -> void:
    var data: Array=Echo.BEATS[paper.filed]
    var idx: int=game.nav.PLACE_KEYS.find(data[0])
    if idx<0:
        _note("Der Ort ist gerade nicht auf der Karte.")
        return
    paper.beat=paper.filed
    paper.target=game.nav.point(idx)
    if not game.player.stepped.is_connected(_report):
        game.player.stepped.connect(_report)
    if mark: game.nav.choose(idx)
    _show("out","Echo   /   Auftrag angenommen","Schau dich am Ziel %s zu Fuß um. Das Echo meldet sich vor Ort. Gib deine Reportage dann am Zeitungsständer ab."%data[1],["Losgehen","Zur Zeitung"])

# The only out-of-shop hook. It exists only during an accepted assignment.
func _report(point: Vector3,_speed: float) -> void:
    if paper.beat<0 or paper.at_scene or point.distance_squared_to(paper.target)>15.*15.: return
    if game.player.state!="foot": return
    paper.at_scene=true
    game.player.stepped.disconnect(_report)
    game.hud.notice("Taunus-Echo   ·   Notizen vollständig! Am Kiosk abgeben   /   M, E",5.2)

func _window() -> void:
    _show("window","Fensterplatz   /   Kaiserpassage","Schnipp drei Kronkorken auf den Bierfilz. Die Ringe zählen 1, 2, 3 Punkte. Oder tipp mit Horst, wer als Nächstes vorbeiläuft.",["Kronkorken","Links oder rechts?","Presse weltweit"],3)

func _watch() -> void:
    pane.setup(venue.spots[WINDOW])
    _show("view","Horsts Fensterplatz","Wer kreuzt zuerst die gelbe Linie? Tipp die Laufrichtung. Kein Einsatz.",["Nach links","Nach rechts","Zurück"],3)
    if game.kaiser.people: game.kaiser.people.address("kiosk_local",1.3)

func _crossing(dt: float) -> void:
    pane.tick(dt,venue,game.camera)
    if pane.result==0 and not pane.timeout: return
    var answer:="Niemand an der Linie. Deine Serie bleibt stehen."
    if not pane.timeout:
        var side:="Links" if pane.result<0 else "Rechts"
        answer=side+"!   "+("„Woher wusstest du das denn?“" if pane.guess==pane.result else "„Ei, falschrum. Aber weiterspielen kost nix.“")
        sound.play("bell" if pane.guess==pane.result else "tile")
        _stamp("Fenster")
    _show("watched","Serie %d   /   Beste %d   /   Treffer %d von %d"%[pane.streak,pane.best,pane.correct,pane.played],answer,["Nach links","Nach rechts","Zurück"],3)
    _pause=.24

func _choose(i: int) -> void:
    if i<0 or i>=choices.size(): return
    match mode:
        "shop":
            if i==5: _extras()
            elif i==4: _news()
            else: _order(i)
        "receipt":
            if i==0: finish()
            elif i==1: _shop()
            else: _extras()
        "extras": _extra(i)
        "stamps": _extras()
        "gift":
            if i==4: _extras()
            else: _order(i,true)
        "brief","shift_end":
            if i==0:
                shift.start()
                _show("shift","Aushilfe","",GOODS,5)
            else: _extras()
        "shift":
            if shift.pause<=0.:
                shift.add(i)
                sound.play("tile",1.22 if shift.comment=="" else .74)
        "horst": _talk(i)
        "reply":
            if i==1: _story()
            else: _horst()
        "clipping":
            if i==1: _horst()
            else:
                clipping=paper.archive[(paper.archive.find(clipping)+1)%paper.archive.size()]
                _clip()
        "story":
            if i==2:
                _horst()
                return
            var row: Array=SCHICHT[chapter]
            chapter+=1
            _address()
            if chapter==SCHICHT.size(): ending=row[i+1]
            _show("reply","Horst   /   Die Blechdose",row[3+i],["An den Tisch","Weiterreden"])
        "more":
            if i==0: _story()
            else: _horst()
        "rank":
            if i==0: _horst()
            elif i==1: _talk(1)
            else: _nickname()
        "alias":
            if i<4:
                alias_name=ALIASES[i]
                _address()
                var answer: String=["Die Null ist manchmal der wertvollste Stein.","Dann halt ich dich ab jetzt am Henkel fest.","Dann seh ich dich ja nur ganz kurz.","Dann sind wir schon zwei. Der dritte sitzt auf dem Schild."][i]
                _show("reply","Horst   /   "+alias_name,answer,["Zurück an den Tisch"])
            else:
                if i==4: alias_name=""
                _rank()
        "park":
            if i==0: _talk(0)
            elif i==1:
                playing=false
                _puzzle()
            else: _horst()
        "rules","final":
            if i==0: _deal()
            elif i==1: _rank()
            else: _horst()
        "puzzle":
            if i==0: _deal(solved%Table.PUZZLES.size())
            else: _horst()
        "puzzle_loss","puzzle_win":
            if i==0: _deal((table.puzzle+int(mode=="puzzle_win"))%Table.PUZZLES.size())
            else: _horst()
        "read": _reader(i)
        "letter":
            if i<3:
                paper.letter(sheet,i)
                _stamp("Leserbrief")
                _news()
                _note("Leserbrief gedruckt. Die neue Titelseite ist da!")
            else: _read()
        "archive":
            match i:
                0: _read()
                1,2:
                    sheet=paper.archive[posmod(paper.archive.find(sheet)+(1 if i==1 else -1),paper.archive.size())]
                    sound.play("paper")
                    _browse()
                    cursor=i
                3: _news()
                4: _wire()
        "assignment":
            if i==2: _read()
            else: _accept(i==1)
        "out":
            if i==0: finish()
            else: _read()
        "press_done": _read()
        "file":
            if i<2:
                if game.cash>99999999-500:
                    _note("Kein Platz für 5 € Honorar. Dein Text wartet hier.")
                    return
                paper.file(i)
                game.earn(500,"Echo · Honorar")
                _stamp("Reportage")
                _news()
                _note("Dein Text auf Seite eins   ·   +5 €")
            else: _read()
        "wire":
            if i==2:
                if site==WINDOW: _window()
                else: _news()
            else:
                wire=posmod(wire+(1 if i==0 else -1),Echo.WIRE.size())
                _wire()
                cursor=i
        "window","caps_end":
            if i==0:
                caps.start()
                _show("caps","","",[])
            elif mode=="caps_end": _window()
            elif i==1: _watch()
            else: _wire()
        "view","watched":
            if i==2:
                _window()
            else:
                pane.start(-1 if i==0 else 1)
                _show("watch","","",[])

func key(k: Key) -> void:
    if not active: return
    if k in [KEY_ESCAPE,KEY_P]:
        finish()
        return
    if _pause>.0: return
    if mode=="game":
        _table_key(k)
        return
    if mode=="caps":
        if k in [KEY_LEFT,KEY_UP,KEY_A,KEY_W]: caps.adjust(-1.)
        elif k in [KEY_RIGHT,KEY_DOWN,KEY_D,KEY_S]: caps.adjust(1.)
        elif k in OK_KEYS: caps.press()
        return
    if mode=="watch":
        if k in OK_KEYS: _watch()
        return
    if k>=KEY_1 and k<=KEY_9:
        _choose(int(k)-KEY_1)
    elif k in OK_KEYS: _choose(cursor)
    elif k in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN]:
        var jump:=1
        if columns>1 and choices.size()>columns and k in [KEY_UP,KEY_DOWN]: jump=columns
        if k in [KEY_LEFT,KEY_UP]: jump*=-1
        cursor=posmod(cursor+jump,choices.size())

func _look(dt: float) -> void:
    if not game.kaiser.people or game.player.pace>.42: return
    if site==WINDOW:
        var mark: Dictionary=venue.spots[WINDOW]
        focus=mark.point+Vector3(sin(mark.yaw)*5.25,1.54,cos(mark.yaw)*5.25)
    elif site in [SEAT,DESK]:
        var person_id:="kiosk_local" if site==SEAT else "kiosk_seller"
        var actor=game.kaiser.people.actor(person_id)
        if not actor or not actor.visible: return
        focus=actor.eyes_world()
    else: return
    var direction: Vector3=focus-game.player.global_position
    direction.y=.0
    if direction.length_squared()<.2: return
    var yaw:=atan2(direction.x,direction.z)
    game.player.turn_to(yaw,dt,4.7)
    avatar.attention=focus
    var camera=game.camera
    if camera.mode==2 or camera.movement_amount<=.0: return
    var delta:=wrapf(yaw-camera.yaw,-PI,PI)
    # The entering heading was captured before the final walking frame.
    _steered=true
    camera.yaw+=clampf(delta*(1.-exp(-dt*5.2)),-dt*3.1,dt*3.1)
    if absf(delta)<.68:
        var view:=focus
        if snack and snack.age>=.0:
            var weight:=smoothstep(.0,.65,snack.age)*(1.-smoothstep(1.43,2.23,snack.age))
            view=focus.lerp(avatar.eyes_world()-Vector3.UP*.09,.53*weight)
        camera.conversation(view)
        framed=true

func step(dt: float,_move: Vector2) -> void:
    if not active: return
    if not is_instance_valid(avatar) or avatar!=game.player.avatar or game.player.state!="foot":
        finish()
        return
    if game.player.global_position.distance_squared_to(venue.spots[site].point)>9.:
        finish()
        return
    age+=dt
    note_time-=dt
    stamp_time-=dt
    _pause-=dt
    _look(dt)
    if snack: snack.tick(game.player,dt)
    match mode:
        "watch": _crossing(dt)
        "game":
            table.age+=dt
            table.lag-=dt
            if not table.turn and table.lag<=.0:
                _play(table.reply())
        "shift":
            shift.tick(dt)
            if shift.which==shift.line.size():
                served_best=maxi(shift.points,served_best)
                if shift.points>=4: _stamp("Aushilfe")
                if shift.points==6: _stamp("Sechs Richtige")
                _show("shift_end","Schichtende   /   %d von 6 richtig"%shift.points,"Beste Serie: %d am Stück. "%shift.longest+("„Hier, dein Stempel. Morgen wieder?“" if shift.points>=4 else "„Macht nix. Es kommt immer noch ’ne Bahn.“"),["Nochmal","An die Kasse"])
                sound.play("bell",1.12)
                _pause=.27
        "caps":
            caps.tick(dt)
            if caps.hit:
                sound.play("cap",1.05 if caps.pos.size()%2==1 else .91)
                caps.hit=false
            if caps.mode==Caps.DONE:
                cap_best=maxi(cap_best,caps.result[0])
                _stamp("Fenster")
                _show("caps_end","Du %d   /   Horst %d   •   Bestwert %d"%[caps.result[0],caps.result[1],cap_best],caps.words,["Revanche","Zurück"])
                _pause=.3

func draw(display) -> void:
    if active: printshop.draw(display,self)
