extends RefCounted
## A small field guide to playable places. Points are for the visitor,
## never for the person behind the counter or the centre of a building.
const Station=preload("res://hbf/lage.gd")
const Clerk=preload("res://hbf/verkauf/dienst.gd")
const PLAY:=1
const NIGHT:=2
const PASSAGE:=4
const INSIDE:=8

class Place:
    var id:String
    var name:String
    var activity:String
    var where:String
    var story:String
    var action:String
    var point:Vector3
    var tags:int
    var icon:String
    var metres:=INF
    var direct:=INF
    var bay:=0
    var side:=0
    var night_only:=false
    var landmark:=""

var places:Array[Place]=[]

func _add(id:String,point:Vector3,title:String,activity:String,where:String,story:String,action:String,icon:String,tags:=0) -> Place:
    var row:=Place.new()
    row.id=id
    row.name=title
    row.activity=activity
    row.where=where
    row.story=story
    row.action=action
    row.point=point
    row.tags=tags
    row.icon=icon
    places.append(row)
    return row

func _hall(i:int,title:String,activity:String,story:String,action:String,icon:String,tags:=PLAY) -> void:
    var desk:Vector3=Clerk.PLACE[i]
    var p:=Station.FRAME*Vector3(desk.x,.04,signf(desk.z)*10.54)
    var row:=_add("hbf"+str(i),p,title,activity,"Hbf · Empfangshalle",story,action,icon,tags|INSIDE)
    row.landmark="Vom Vorplatz rein · "+("1." if i<2 else "2.")+(" rechts" if desk.z<0. else " links")

# Some tills are on clear but isolated cells next to shelving. Accept a
# neighbouring cell only within conversational distance, on the same side
# of the furniture, connected to the public aisle through the door.
static func _till(net,aisle:Vector3,desk:Vector3) -> Vector3:
    var p:=Vector2(desk.x,desk.z)
    var start:=Vector2(aisle.x,aisle.z)
    if not net.route(start,p).is_empty(): return desk
    for radius in [.26,.5,.75,.94]:
        for i in 12:
            var q:Vector2=p+Vector2.from_angle(i*TAU/12.)*radius
            if net.clear(p,q,1) and not net.route(start,q).is_empty():
                return Vector3(q.x,desk.y,q.y)
    return desk

func _passage(game) -> void:
    var venue=game.kaiser.venue
    var net=game.nav.foot.net
    # In pairs, looking in from Kaiserstraße. Keep both the physical row
    # and the side for the little floor plan, independent of list order.
    var shops:=[
        ["grill","Közbogen","Grie-Soß-Döner bei Hasan",
            "Sieben Kräuter im Fladen für 8,50 €. Rosi trägt sie quer über den Gang.","E an Hasans Theke","food",0],
        ["obst","Rosi am Main","Obst wiegen & Saft pressen",
            "Der Saft heißt Main. Beim zweiten Schluck meldet sich der Ingwer.","E an Rosis Theke","fruit",0],
        ["friseur","Welle 069","Haarschnitt ausprobieren",
            "„Nur die Spitzen“ sagt sich leicht. Schau erst mal in den Spiegel.","E zum Probesitzen","cut",0],
        ["mode","Nachtfalter","Vintage anprobieren",
            "Einmal umziehen fürs Gleis 13. Der Gang ist dein Laufsteg.","E zum Anprobieren","hanger",0],
        ["cafe","Café Goldammer","Kuchen & Espresso",
            "Der Kranz kostet 5 €. Rezept von 1957, Krokant von heute.","E an der Kuchentheke","cup",0],
        ["foto","Silberbild","Vier Bilder vom Fotohocker",
            "Vier Posen für 4 €. Beim dritten Bild blinzeln ist hier Tradition.","E vor der Fotokabine","photo",PLAY],
        ["salon","Nachtspiel","Flipper & Kuss-Orakel",
            "Pech & Schwefel braucht zwei Finger. Das Kuss-Orakel nur deinen Puls.","E an der Kasse für Spielmarken","game",PLAY|NIGHT],
        ["vinyl","Nadelsteg","Platten hören & Tape mischen",
            "Malik legt dir Schleusenfunk auf. Was auf Band kommt, bestimmst du.","E bei Malik an der Theke","vinyl",NIGHT],
        ["nacht","Samtkuss · 18+","Stöbern & Wunschkarte schreiben",
            "Vera steht an der Kasse. Für die Wunschkarte geht’s in die Nische.","E im Laden bei Vera","heart",NIGHT],
        ["kiosk","Durstfink","Domino mit Horst & Taunus-Echo",
            "Pit kennt deinen Durst. Horst kennt bestimmt schon deine Steine.","E bei Pit am Tresen","dice",PLAY|NIGHT]
    ]
    for i in shops.size():
        var s:Array=shops[i]
        var key:String="foto_portrait" if s[0]=="foto" else s[0]+"_customer"
        if not venue.spots.has(key): continue
        var point:=_till(net,venue.SOUTH,venue.spots[key].point)
        var side:=signi(roundi(venue.to_local(point).x))
        var row:=_add(s[0],point,s[1],s[2],"Kaiserpassage",s[3],s[4],s[5],PASSAGE|INSIDE|s[6])
        row.bay=1+floori(i*.5)
        row.side=side

func _street(game,night:bool) -> void:
    var street=game.nachtleben.viertel
    if not street: return
    var entries:={
        "Hakan":["Hakans Kiosk","Kaffee & Kennzeichenwette","Taunusstraße",
            "Einen Kaffee für dich, einen für Wolle. Oder 5 € auf die letzte Ziffer."],
        "Wolle":["Wolle vorm Rouge","Einen Kaffee vorbeibringen","Taunusstraße",
            "Hakan hat den Kaffee. Nimm zwei mit und schau bei Wolle vorbei."],
        "Livia":["Livia vorm Rouge","Draußen tanzen · 18–5 Uhr","Am Cabaret Rouge",
            "Der Bass geht durch die Tür. Ob du mit reinkommst, frag lieber Livia."],
        "Rana":["Rana an der Bar","Ein langsamer Tanz · 18–5 Uhr","Bahnhofsviertel",
            "Ihr Blind Date nennt sich Alpha. Deine Chancen stehen ganz gut."],
        "Nela":["Nela am Bahnhof","Tanzen bis zum Zug · 18–5 Uhr","Hbf · Vorplatz",
            "Um sechs fährt ihr Zug. Bis dahin ist noch Zeit für eine dumme Idee."]
    }
    for person in street.streets:
        var who:String=person.title
        if not entries.has(who) or game.elapsed<person.cooldown: continue
        var late:bool=person.kind==street.FLIRT
        if late and not night: continue
        var pos:Vector2=person.at if is_instance_valid(person.lead) else person.base
        var p:=Vector3(pos.x,.02,pos.y)+Vector3(sin(person.yaw),.0,cos(person.yaw))*1.91
        var s:Array=entries[who]
        var row:=_add(who,p,s[0],s[1],s[2],s[3],who+" ansehen · 7 zum Ansprechen","heart" if late else "cup",NIGHT)
        row.night_only=late

func _trips(game) -> void:
    # These are actual boarding points, not calls to the transport app.
    # Only include the taxi when it really is at the station.
    var nav=game.nav
    if game.taxi.car and game.taxi.car.position.distance_squared_to(game.taxi.STAND)<1.:
        _add("taxi",nav.point(nav.taxi_index),"Wagen 69","Eine Taxischicht fahren","Hbf · Taxistand",
            "Heute mal auf der anderen Seite der Trennscheibe. Der Funk hat Arbeit.","F einsteigen · G für den Funk","taxi")
    _add("tram",nav.point(nav.tram_index),"Linie 16","Zum Platz der Republik fahren","Hbf · Straßenbahn",
        "Erst aussteigen lassen. Die nächste Sechzehn kommt bestimmt.","E an der offenen Wagentür","train")
    _add("mona",nav.point(1),"Motorboot MONA","Selbst über den Main fahren","Eiserner Steg · Nordufer",
        "Vom Steg zur Maininsel. Am Lenkrad hast du die Skyline für dich allein.","F am Ufer zum Einsteigen","boat",PLAY)
    var stop=null
    var best:=INF
    for stand in game.rad.depots.stands:
        var dist:float=game.player.global_position.distance_squared_to(stand.centre)
        if dist>=best or not nav.foot.net.clearance(Vector2(stand.centre.x,stand.centre.z)): continue
        best=dist
        stop=stand
    if stop:
        var names:=["Hbf","Zeil","Eiserner Steg","Römerberg","Hauptwache","Schaumainkai","Biebergasse","Stadion","Taunusstraße"]
        var where:String=names[stop.number] if stop.number<names.size() and stop.centre.distance_squared_to(game.rad.depots.HOME[stop.number][0])<25. else "Abstellort"
        _add("rad",stop.centre,"Mainwerk 069","Per Rad auf Kuriertour",where+" · Stadtrad",
            "Die Klingel ist kein Blaulicht. Auch wenn die Post es eilig hat.","F aufsteigen · I für die Tour","bike",PLAY)

# Read the same stage of a little errand that will greet the player at
# the counter. Never open a conversation or mark anything read here.
func _notes(game) -> void:
    var visit=game.hbf.schalter.visit
    var market=game.markt.round_
    var pub=game.gleis.book
    var tape=game.kaiser.vinyl.crate.tape
    for row in places:
        if row.id.begins_with("hbf") and visit.sender>=0 and visit.receiver==int(row.id.right(1)):
            row.activity="Päckchen abgeben"
            row.story="Das Päckchen von %s gehört zu %s. Die Pause wird schon kurz."%[visit.Book.PEOPLE[visit.sender],visit.Book.PEOPLE[visit.receiver]]
        match row.id:
            "riedhof","rita":
                var other:=1 if row.id=="riedhof" else 0
                if market.post.source==other:
                    row.activity="Marktpost von "+market.PEOPLE[other]
                    row.story="Für %s was bestellen. Den Weg zwischen den Ständen zahlst du in Schritten."%market.PEOPLE[other]
                elif row.id=="rita" and market.stamp==7 and not market.special:
                    row.activity="Grie Soß abholen"
                    row.story="Sieben Stempel, sieben Kräuter. Deine Portion wartet schon."
            "vinyl":
                if not tape.is_empty():
                    row.story=("Ein Titel ist" if tape.size()==1 else "%d Titel sind"%tape.size())+" schon auf Band. Abspielen geht auch unter „Mein Tape“."
            "gleis":
                if pub.invitation:
                    row.activity="Mit Neda tanzen"
                    row.story="Neda hat zugesagt. Geh vom Tresen zur Musikbox und leg was auf."
                elif pub.call!="":
                    row.activity="Dart mit "+pub.call
                    row.story=pub.call+" hat die Scheibe im Blick. Vom Tresen geht’s weiter zum Dart."
            "Wolle":
                if game.nachtleben.viertel.story.kiosk.takeout:
                    row.activity="Den zweiten Kaffee abgeben"
                    row.story="Noch warm? Jetzt rüber zu Wolle. Den Zucker hat Hakan schon reingetan."
            "bolz":
                if game.bolz.playing>.0:
                    row.story="%d Tore, %d Paraden. Der Platz ist immer noch derselbe, der Ball rollt."%[game.bolz.goals,game.bolz.saves]
            "mainstern":
                row.landmark="Am Bahnsteig durch die erste Tür"
            "rouge":
                row.landmark="Nachtgold · Bühne, Bar und Loge"
            "tower":
                if game.city.weather.rain>.18:
                    row.story="Unten nasse Füße, oben ein trockener Platz am Flügel. Der 45. ist deiner."

func collect(game,night:bool) -> void:
    places.clear()
    _hall(0,"Kranz am Hbf","Mit Sibel „Sag Stopp!“ spielen",
        "Eine Brezel für 1,60 €. Für wen die Kirsche auf dem Kranz ist? Frag Sibel.","E bei Sibel","food")
    _hall(1,"Lesestoff","Buchstabensalat bei Eddi",
        "Eddi verkauft dir für 90 Cent ein Gedicht. Das Schwarze Brett liest du gratis.","E am Zeitungskiosk","paper")
    _hall(2,"Reisezentrum","Sechs Leute unterbringen",
        "Frau Kern weiß, wo’s langgeht. Kriegst du sechs Reisende sortiert?","E bei Frau Kern","train")
    _hall(3,"Goldener Bembel","Mäxchen & Handkäs mit Musik",
        "Die Würfel bringt Willi. Die Musik kommt von den Zwiebeln.","E an Willis Ausschank","dice",PLAY|NIGHT)
    _add("mainstern",game.nav.point(game.nav.express_index),"Mainstern","In den Fernzug steigen","Hbf · Gleis 12",
        "Drinnen am Einstieg in den Gang abbiegen. Fensterplatz 11 ist nah.","E am Sitz zum Hinsetzen","train",INSIDE)
    if not game.markt.stage.sellers.is_empty():
        _add("riedhof",game.markt.counter("riedhof"),"Riedhof","Obst probieren · gratis","Kaiserstraße · Markt",
            "Apfel, Birne oder Orange? Lotte kennt auch den Klatsch vom Grill.","Lotte ansehen · E für die Probe","fruit")
        _add("rita",game.markt.counter("rita"),"Ritas Grill","Senf oder scharf · gratis","Kaiserstraße · Markt",
            "Die erste Hälfte mit Senf. Die zweite zum Testen der Serviette.","Rita ansehen · E für die Probe","food")
    var home:bool=game.kater.story==game.kater.Story.HOME
    _add("nadja",game.kater.to_global(Vector3(10.43,.04,12.08)),"Bei Nadja","Bembel besuchen" if home else "Bei der Katzensuche helfen","Kaiserstraße · Fotoladen",
        "Bembel ist wieder da. Schau, was Nadja im Fenster hat." if home else "Ein Kater namens Bembel. Nadja hat ein Foto im Schaufenster.",
        "E vor der Ladentür bei Nadja","cat",PLAY)
    _passage(game)
    _add("gleis",game.gleis.venue.to_global(Vector3(0.,.04,-7.32)),"Gleis 13","Dart, Musikbox & Kneipenquiz","Taunusstraße · Kneipe",
        "Hier fährt nichts ab. Außer Neda auf die Musikbox. Bei Gitti gibt’s ein Quiz.","E bei Armin am Tresen","dice",PLAY|NIGHT|INSIDE)
    _add("rouge",game.club.DOOR.lerp(game.club.OUTSIDE,.32),"Cabaret Rouge","Revue & Tanzduell · 18+","Taunusstraße",
        "B für den Bühnenblick. Wenn’s dir in den Füßen juckt, G fürs Tanzduell.","E am Eingang zum Cabaret","moon",PLAY|NIGHT|INSIDE)
    _street(game,night)
    _add("tower",game.nav.foot.LIFT,"Main Tower","Aufzug, Flügel & Fernrohr","Neue Mainzer Straße",
        "Im 45. Stock steht ein Flügel. Von der Terrasse siehst du den Main.","E am Aufzug im Foyer","tower",INSIDE)
    _add("lotte",game.musikant.to_global(Vector3(.0,.04,2.4)),"Lottes Schoppephon","Mit Lotte im Duett spielen","Hauptwache · St. Katharinen",
        "„Bembel im Gepäck“ geht auch ohne Gepäck. Lotte hat alles dabei.","Lotte ansehen · E zum Mitspielen","music",PLAY)
    for shop in game.service.hosts:
        var bakery:bool=shop.id=="kranz"
        var counter:=_till(game.nav.foot.net,shop.door,shop.counter)
        _add(shop.id,counter,"Backstube Kranz" if bakery else "Mainkauf",
            "Kaffee & Frankfurter Kranz" if bakery else "Proviant bei Deniz holen",
            "Römerberg" if bakery else "Zeil",
            "Mara hat Römerlaib und Kranz. Den Kaffee für 2,50 € nimmst du dazu." if bakery else "Ein Apfel für 80 Cent. Oder doch gleich das ganze Bauernbrot?",
            "E an Maras Theke" if bakery else "E an der Kasse bei Deniz","cup" if bakery else "fruit",INSIDE)
    var pier=game.ausflug.line.quays[0]
    _add("pauline",pier.to_global(Vector3(.0,.06,-1.85)),"MS Pauline","Auf dem Main mitfahren","Mainkai · Anleger",
        "Die Pauline fährt bis St. Leonhard. Der Platz an der Reling ist gratis.","E am Anleger zum Einsteigen","boat")
    # Approach from the bridge side of the chalk spot. Aiming at the
    # centre would make the last walking stride kick the ball away.
    var kickoff:Vector3=game.bolz.to_global(game.bolz.SPOT+Vector3(-.62,.0,-.21))
    _add("bolz",kickoff,"Bolzplatz am Steg","Mit Mila und Ben kicken","Südufer · Schaumainkai",
        "Mila spielt ab, Ben hält. Drei Tore gegen drei Paraden. Der Main hat spielfrei.","E passen · für den Schuss halten","ball",PLAY)
    _trips(game)
    _notes(game)

