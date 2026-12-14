extends RefCounted
## Conversation and till. A visit can be interrupted at any point. Traveller
## and till only change hands on explicit confirmation, never on a timer.
const Book=preload("res://hbf/verkauf/geschichten.gd")
const Games=preload("res://hbf/verkauf/spiele.gd")
const CYCLES:=[[0,1,2,3],[0,2,1,3],[0,3,2,1],[0,1,3,2],[0,3,1,2],[0,2,3,1]]
var challenge:=Games.new()
var game
var id:=-1
var mode:=""
var line:=""
var title:=""
var sub:=""
var rows: Array=[]
var selected:=0
var product:=0
var price:=0
var speech_id:=0
var sound:=""
var mood:=0
var gesture:=""
var day:=-1
var _yesterday:=-1.
var _calendar:=0
var _night:=0
var _visits:=[0,0,0,0]
var _last:=[-1,-1,-1,-1]
var _answer:=[-1,-1,-1,-1]
var _answered:=[-1,-1,-1,-1]
var _read:=[-1,-1,-1,-1]
var _pages:=0
var best:=[0,0,0,0]
var record:=["","","",""]
var round_no:=[0,0,0,0]
var wins:=[false,false,false,false]
var stamps:=0
var credits:=0
var sender:=-1
var receiver:=-1
var snack_from:=-1
var snack:=-1
const FAVORITES:=[Vector2i(3,4),Vector2i(0,3),Vector2i(0,4),Vector2i(0,0)]
var treated:=[-1,-1,-1,-1]
var tipped:=false
var route: Array=[]
var passed:=0
var open_page:=0

func carrying() -> bool:
    return sender>=0 or snack_from>=0

func setup(owner_) -> void:
    game=owner_
    # New daily material after a relaunch too, without adding to the user's
    # save. During play the station clock can cross midnight independently.
    var today:=Time.get_date_dict_from_system()
    _calendar=int(Time.get_unix_time_from_datetime_dict(today)/86400)
    clock(game.city.weather.hours if game else 20.52)

func clock(hour: float) -> void:
    if _yesterday-hour>12.: _night+=1
    _yesterday=hour
    if day==_calendar+_night or id>=0: return
    day=_calendar+_night
    round_no.fill(0)
    wins.fill(false)
    _visits.fill(0)
    stamps=0
    credits=0
    _pages=0
    if sender<0: new_route()

func new_route() -> void:
    route=CYCLES[posmod(day,CYCLES.size())]
    passed=0
    sender=-1
    receiver=-1

func enter(index: int, rain: float) -> void:
    id=index
    var daytime:=0 if _yesterday>=5. and _yesterday<11. else (1 if _yesterday>=11. and _yesterday<21. else 2)
    var greeting: String=Book.WELCOME[id][daytime]
    if rain>.26: greeting=Book.RAIN[id]
    if _visits[id]>0: greeting=Book.AGAIN[id]
    if _last[id]>=0 and id in [0,3]:
        greeting="Wie beim letzten Mal? %s? Ich merk mir das."%Book.GOODS[id][_last[id]][0]
    if treated[id]==day:
        greeting=["Hab Papa von dir erzählt. Er will dir eine Kirsche aufheben.","Unsere Titelseite ist gerettet. Dank deiner Nervennahrung!","Schön, Sie wiederzusehen. Diesmal hatte ich sogar eine richtige Pause.","Mein Lieblingsgast! Jetzt würfelt sich’s gleich besser."][id]
    if receiver==id and sender>=0:
        greeting="Ist das von %s? Ich glaub, du hast da was für mich."%Book.PEOPLE[sender]
    elif snack_from>=0 and id!=snack_from:
        greeting=["Riecht’s hier nach Mandeln?","Das raschelt ja schöner als meine Zeitung!","Das riecht nach der Backstube. Ich hatte noch keine Pause.","Zeig mal. Ist die Tüte von Sibel?"][id]
        if snack_from==3:
            greeting=["Willi! Ich hab doch extra die Tür zugemacht!","Sieben Kräuter. Ich komm immer nur auf sechs.","Riecht’s hier nach Mandeln?"][snack-2]
            if id==2: greeting="Hat Willi Sie geschickt? Meine Pause ist erst in zehn Minuten."
    elif _answered[id]>=0 and _answered[id]<day and _read[id]<=_answered[id]:
        greeting=Book.LINES[id][3][_answer[id]]
        _read[id]=day
    _visits[id]+=1
    main(greeting)
    sound="paper"
    gesture="hello"

func leave() -> void:
    id=-1
    mode=""
    sound=""
    gesture=""

func say(copy: String, noise: String="", feel:=0, acting: String="") -> void:
    line=copy
    speech_id+=1
    sound=noise
    mood=feel
    gesture=acting

func page(which: String, heading: String, info: String, items: Array) -> void:
    mode=which
    title=heading
    sub=info
    rows=items
    selected=0

func main(copy: String="") -> void:
    var post: String="Botengang" if sender<0 else ("Etwas abgeben" if receiver==id else "In meiner Tasche")
    if receiver==id and sender<0: post="Nächste Lieferung"
    if passed>=4: post="Pausenrunde geschafft"
    if snack_from>=0: post="Meine Tüte öffnen"
    var personal: String=Book.ASK[id] if _answered[id]!=day else "Noch kurz reden"
    var data: Array=[[Book.SERVICE[id],""],[Book.GAME_NAMES[id],"✓" if wins[id] else "Spiel"],[post,"%d/4"%passed if snack_from<0 else ""],[personal,""],["Stempelkarte","%d/4"%stamps]]
    var detail: String="Heute im Bahnhof" if credits==0 else ("%d Gutschein"%credits+("e" if credits!=1 else "")+" bis Mitternacht")
    page("main",Book.SHOPS[id],detail,data)
    if copy!="": say(copy)

func menu() -> void:
    var choices: Array=[]
    for row in Book.GOODS[id]:
        var owned:=id==1 and (_pages&(1<<choices.size()))!=0
        choices.append([row[0],"lesen" if owned else (game.euro(row[1]) if row[1]>0 else "")])
    page("menu",Book.SERVICE[id],"Auskunft" if id==2 else game.euro(game.cash)+" im Portemonnaie",choices)
    if _last[id]>=0: selected=_last[id]
    say(["Noch warm oder lieber was Süßes?","Die Zeitung ist von heute, die Karten mal ich selber.","Womit kann ich Ihnen helfen?","Komm, ich lass dir die Karte da."][id],"paper",0,"show")

func order(n: int) -> void:
    product=n
    var row: Array=Book.GOODS[id][n]
    price=row[1]
    if id==2:
        page("info",row[0],"Frankfurt (Main) Hbf",[["Noch eine Frage",""],["Danke",""]])
        say(row[2],"stamp",0,"point")
        return
    if id==1 and (price==0 or (_pages&(1<<n))!=0):
        open_paper(n)
        return
    var ask: Array=[["Bezahlen",game.euro(price)]]
    if credits>0: ask.append(["Gutschein einlösen","gratis"])
    if can_pack(): ask.append(["Zum Mitnehmen",game.euro(price)])
    ask.append(["Doch nicht",""])
    var info: String=game.euro(game.cash)+" zur Verfügung"
    if Book.HEAL[id][n]>0: info+="   +%d Kraft"%Book.HEAL[id][n]
    page("confirm",row[0],info,ask)
    say(("Hier essen oder einpacken? Du kannst es auch jemandem in der Halle schenken." if can_pack() else ["Noch etwas dazu? Ach, du hast es eilig.","Alles frisch aus der Druckerei.","","Was darf’s sein?"][id]),"click")

func can_pack() -> bool:
    return not carrying() and (id==0 or (id==3 and product>=2))

func purchase(free: bool,pack:=false) -> void:
    if mode!="confirm": return
    if free:
        if credits<=0: return
        credits-=1
    elif game.cash<price:
        say("Das reicht leider nicht. Spiel eine Runde mit uns. Für den ersten Sieg am Tag gibt’s einen Gutschein.","tap",-1)
        return
    else:
        game.cash-=price
        game.jobs.changed()
        game.club.programme.balance_changed()
    _last[id]=product
    if pack:
        snack_from=id
        snack=product
        main()
        say("Gut eingepackt. An jedem Tresen kannst du mit 3 deine Tüte öffnen.","paper",1,"serve")
        return
    if id==1:
        _pages|=1<<product
        open_paper(product)
        return
    var healed:=mini(100-int(game.ordnung.health),Book.HEAL[id][product])
    game.ordnung.health+=healed
    game.player.stamina=1.
    var row: Array=Book.GOODS[id][product]
    var desc:=("Gutschein" if free else "Bezahlt")+"   ·   "+str(game.euro(game.cash))+" übrig"
    if healed>0: desc+="   +%d Kraft"%healed
    page("receipt",row[0],desc,[["Noch etwas",""],["Bleib noch",""]])
    say(row[2],"clink",1,"serve")

func open_paper(n: int) -> void:
    product=n
    open_page=posmod(day,4)
    if n==0:
        var chapters: Array=[]
        for i in 4: chapters.append([Book.PAPER[i],""])
        page("paper","Taunus-Echo","Spätausgabe  "+str(day%1000),chapters)
        say(Book.GOODS[1][n][2],"paper",1,"show")
    else:
        page("read",Book.GOODS[1][n][0],"Lesestoff",[["Weiterblättern",""],["Zurück zum Kiosk",""]])
        page_text()

func page_text() -> void:
    var text: String
    match product:
        0:
            text=Book.LEADS[open_page]
            if _answer[open_page]>=0:
                text=Book.PEOPLE[open_page]+" erzählt uns: »"+str(Book.LINES[open_page][2][_answer[open_page]])+"«"
        1: text=Book.CARDS[open_page]
        2: text=Book.POEMS[open_page]
        3: text=Book.NOTES[open_page]
    sub="Blatt %d von 4"%(open_page+1)
    if product==0: title=Book.PAPER[open_page]
    say(text,"paper",1,"show")

func personal() -> void:
    var story: Array=Book.LINES[id]
    var options: Array=[]
    for part in story[1]: options.append([part,""])
    page("advice",Book.PEOPLE[id],"Unter uns",options)
    say(story[0],"",0,"ask")
    if _answered[id]==day:
        page("advised","Unter uns","Heute schon gesprochen",[["Mein Rat bleibt",""],["Ich hab’s mir überlegt",""]])
        say("Dein Rat von vorhin war gut. "+str(story[2][_answer[id]]),"",1)

func answer(n: int) -> void:
    _answered[id]=day
    _answer[id]=n
    page("thanks",Book.PEOPLE[id],"Morgen erfährst du mehr.",[["Bis dahin",""],["Anderer Vorschlag",""]])
    say(Book.LINES[id][2][n],"",1,"thanks")

func post_hint() -> String:
    if snack_from>=0: return "Zum Mitnehmen   ·   "+str(Book.GOODS[snack_from][snack][0])
    if sender>=0: return str(Book.GIFTS[sender][receiver])+"  ·  "+(str(Book.SHORT[receiver]) if tipped else "Pausenrunde")
    if receiver>=0: return "Nächste Lieferung  ·  "+str(Book.SHORT[receiver])
    return ""

func post() -> void:
    if snack_from>=0:
        var bag: Array=[["Selbst genießen","+%d Kraft"%Book.HEAL[snack_from][snack]]]
        if id!=snack_from: bag.append(["Verschenken",Book.PEOPLE[id]])
        bag.append(["Aufheben",""])
        page("snack",Book.GOODS[snack_from][snack][0],"Von "+str(Book.PEOPLE[snack_from]),bag)
        say("Das gehört dir. Aber falls du teilen möchtest …","paper",0,"ask")
        return
    if passed==4:
        card()
        return
    if sender>=0:
        var choices: Array=[["Hier abgeben",""],["Hinweis",""],["Weitertragen",""]]
        if id==sender: choices=[["Hinweis",""],["Hier zurückgeben",""],["Weitertragen",""]]
        page("give",Book.GIFTS[sender][receiver],"Von "+str(Book.PEOPLE[sender]),choices)
        say(Book.QUESTIONS[sender][receiver],"paper",0,"ask")
    elif receiver<0 or receiver==id:
        var target: int=route[(route.find(id)+1)%4]
        page("take",Book.GIFTS[id][target],"Pausenrunde  ·  %d/4"%passed,[["Nehm ich mit",""],["Jetzt nicht",""]])
        say(Book.QUESTIONS[id][target],"paper",0,"show")
    else:
        main("Geh mal rüber zu %s. Da wartet schon das nächste Päckchen."%Book.PEOPLE[receiver])

func unwrap(n: int) -> void:
    if n==rows.size()-1:
        main("Dann heben wir’s für später auf.")
        return
    var item: String=Book.GOODS[snack_from][snack][0]
    var text: String
    if n==0:
        var amount:=mini(100-int(game.ordnung.health),Book.HEAL[snack_from][snack])
        game.ordnung.health+=amount
        game.player.stamina=1.
        text="Guten Appetit!"+("  ·  +%d Kraft"%amount if amount>0 else "")
    else:
        var favorite: bool=Vector2i(snack_from,snack)==FAVORITES[id]
        treated[id]=day
        text=[
            "Willi gibt mir sonst nie eins ab! Die Mandeln heb ich für Papa auf.",
            "Puddingstückchen! Das Papier leg ich unter die Schreibmaschine. Für die Krümel.",
            "Großer Kaffee. Sie wissen gar nicht, wie lange ich mir den schon wünsche.",
            "Die Brezel vom Blech, noch warm! Die eine Hälfte bring ich meiner Schwester."
        ][id] if favorite else [
            "Für mich? Das letzte Stück teile ich mit Papa.",
            "Das Beste am Beruf ist die Laufkundschaft. Danke!",
            "Danke. Für mich hat heute noch niemand angehalten.",
            "Ich geb dir was aus, wenn du mal Feierabend hast."
        ][id]
    snack_from=-1
    snack=-1
    page("shared",item,"Ausgepackt" if n==0 else "Verschenkt",[["Gern",""],["Noch etwas",""]])
    say(text,"clink",1,"thanks")

func give(n: int) -> void:
    if n==2: main("Danke, dass du es mitnimmst.")
    elif (id==sender and n==0) or (id!=sender and n==1):
        tipped=true
        say("Versuch’s bei %s. %s."%[Book.PEOPLE[receiver],["Backstube am Stadtausgang","Zeitungskiosk gegenüber der Backstube","Reisezentrum nahe der Rampe","Ausschank gegenüber der Auskunft"][receiver]],"tap",1,"point")
    elif id==sender:
        sender=-1
        receiver=id if passed>0 else -1
        main("Kein Problem. Ich lass es hier, falls du später Zeit hast.")
    elif id!=receiver:
        say("Das ist lieb. Aber das gehört zu %s."%Book.PEOPLE[receiver],"tap",-1,"ask")
    else:
        passed+=1
        sender=-1
        if passed==4:
            credits+=1
            receiver=-1
            card()
            say("Du hast die ganze Runde gemacht! Heute geht noch eine Bestellung auf uns.","win",1,"thanks")
        else:
            page("next","Angekommen","Pausenrunde  ·  %d/4"%passed,[["Nächstes Päckchen",""],["Später",""]])
            say(Book.THANKS[id],"stamp",1,"thanks")

func card() -> void:
    var table: Array=[]
    for i in 4:
        var mark: String="✓ " if wins[i] else ""
        table.append([Book.GAME_NAMES[i],mark+(record[i] if record[i]!="" else "–")])
    page("card","Stempelkarte","%d Gutscheine   ·   %d/4 Botengänge"%[credits,passed],table)
    say("Pro Spiel gibt’s beim ersten Sieg des Tages eine Bestellung gratis. Eine extra für alle vier Botengänge. Gilt bis Mitternacht.","paper",1,"show")

func play() -> void:
    challenge.start(id,day,round_no[id])
    round_no[id]+=1
    var status: String="Runde %d"%round_no[id]
    if record[id]!="": status+="   ·   Rekord "+str(record[id])
    page("play",Book.GAME_NAMES[id],status,[])
    played()

func played() -> void:
    var g:=challenge
    if g.done:
        var improved: bool=g.won and (g.points>best[id] or record[id]=="")
        if improved:
            best[id]=g.points
            record[id]=["%d ml"%g.total_error,"%d Pkt."%g.points,"%d Fehler"%g.retry,"%d zu %d"%[g.ours,g.his]][id]
        var extra: bool=g.won and not wins[id]
        if extra:
            wins[id]=true
            stamps+=1
            credits+=1
        var message: String="+1 Gutschein für heute" if extra else ("Gewonnen" if g.won else "Knapp vorbei")
        if improved and not extra: message="Neuer Rekord   ·   "+str(record[id])
        page("result",g.result,message,[["Noch eine Runde",""],["Zurück",""]])
    if line!=g.line or mode=="result": say(g.line,g.sound,g.mood,"thanks" if g.done and g.won else "")
    else: sound=g.sound
    g.sound=""

func advance(dt: float) -> void:
    if mode=="play":
        challenge.advance(dt)
        if challenge.sound!="" or line!=challenge.line or challenge.done: played()

func back() -> bool:
    match mode:
        "main": return false
        "confirm","info","receipt","paper": menu()
        "read":
            if product==0: open_paper(0)
            else: menu()
        _: main("Lass dir ruhig Zeit.")
    return true

func choose(num: int) -> void:
    if mode=="play":
        challenge.choose(num)
        played()
        return
    if num<1 or num>rows.size(): return
    var n:=num-1
    match mode:
        "main":
            match n:
                0: menu()
                1: play()
                2: post()
                3: personal()
                4: card()
        "menu": order(n)
        "confirm":
            if n==rows.size()-1: menu()
            elif n==0: purchase(false)
            elif n==1 and credits>0: purchase(true)
            else: purchase(false,true)
        "snack": unwrap(n)
        "shared":
            if n==0: main("Schön, dass du da bist.")
            else: menu()
        "info","receipt","result","next":
            if n==1: main("Was kann ich noch für dich tun?" if id!=2 else "Was kann ich noch für Sie tun?")
            elif mode=="result": play()
            elif mode=="next": post()
            else: menu()
        "paper":
            open_page=n
            page("read","","",[["Weiterblättern",""],["Zurück zum Blatt",""]])
            page_text()
        "read":
            if n==1: back()
            else:
                open_page=(open_page+1)%4
                page_text()
        "advice": answer(n)
        "thanks","advised":
            if n==0: main("Bleib noch einen Moment, wenn du magst.")
            else:
                var stored: int=_answered[id]
                _answered[id]=-1
                personal()
                _answered[id]=stored
        "take":
            if n==0:
                sender=id
                tipped=false
                receiver=route[(route.find(id)+1)%4]
                main()
                say("Danke. Mit E kannst du los. Den Hinweis findest du bei jedem von uns in deiner Tasche.","paper",1,"serve")
            else: main("Dann ein andermal.")
        "give": give(n)
        "card":
            if n==id: play()
            else: say("Dafür musst du zu %s. Du findest uns alle hier in der Halle."%Book.PEOPLE[n],"tap",0,"point")
