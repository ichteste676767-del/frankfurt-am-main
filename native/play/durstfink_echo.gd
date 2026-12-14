extends RefCounted
## Taunus-Echo. A purchased issue is a snapshot, even after the clock,
## records or the front page change. Circulation is local to this session.
const PLACES:={
    "Waldstadion":["WALD IM STADION?","Am Waldstadion zählen wir die Bäume. Im Block die Schals. Bei deiner Spur in der Nähe tippt Pit auf einen neuen Fan."],
    "Eiserner Steg":["HÄNGT DA WAS?","Du warst beim Eisernen Steg. Pit wettet auf ein neues Liebesschloss. Wir haben vorsichtshalber nachgezählt und uns bei 47 verliebt."],
    "Sachsenhausen":["ÜBER DEN BERG?","Eine Spur von dir in Sachsenhausen. Schon wird bei Pit am Tresen verhandelt, ob man südlich des Mains noch Gude sagen darf."],
    "Römerberg":["EIN RÖMER FÜR ZWEI","Du warst am Römerberg. Jetzt rechnet Pit aus, wie viele Wasserhäuschen mit Balkon da hinpassen. Horst besteht auf einer Haltestelle."],
    "Hauptbahnhof":["KOMMST DU ODER GEHST DU?","Deine Spur am Hauptbahnhof wirft Fragen auf. Die Gerüchte reichen von Weltreise bis einmal Kaffee und zurück."],
    "Zeil":["KAUFRAUSCH?","Du warst in der Nähe der Zeil. Für eine große Einkaufsstory fehlt uns noch die Rechnung. Oder reicht ein Kassenbon vom Kiosk?"],
    "Hühnermarkt":["WO IST DAS HUHN?","Deine Spur führt an den Hühnermarkt. Vom Geflügel fehlt jede Spur. Wenn du noch mal dort bist, sag dem Hahn, es ist längst hell."],
    "Alte Brücke":["MAIN VON OBEN","Bei der Alten Brücke wurde deine Spur gesichtet. Die Redaktion schickt eine Flaschenpost los. Bitte Pfand zurück."],
    "Hauptwache":["ALLES WACHT","Bei der Hauptwache warst du. Nur die Wache haben wir nach Redaktionsschluss nicht mehr erreicht. Schläft die etwa schon?"]
}
const ADS:=[
    ["VERLOREN","Zweiter Handschuh. Rechts. Der linke wartet am Schalter."],
    ["BIETE","1A Aussicht auf die Zeil. Leiter bitte selbst mitbringen."],
    ["SUCHE","Mitfahrer für die letzte 16. Bin der Fahrer. H. aus G."],
    ["GRÜSSE","An die Frau mit dem Sternenschirm. Der Tisch ist frei."],
    ["GESUCHT","Zwei linke Füße für einen Tanz im Gleis 13. Biete zwei rechte."],
    ["TAUSCHE","Kaffeebecher mit Aussicht gegen Aussichten auf Kaffee."],
    ["LESERPOST","Aus der Galluswarte: Warum wartet die Galluswarte?"],
    ["FUNDBÜRO","Einkaufszettel ohne Einkäufe. Muss Liebe gewesen sein."],
    ["ANKAUF","Gute Ausreden fürs Zuspätkommen. Zahle in Kleingeld."],
    ["KONTAKT","Du mit dem blauen Koffer. Ich mit dem gleichen. Bitte melden!"]
]
const JOBS:=[
    ["BANKER DURCH!","Börsenstart ist abgehakt. Der Mann ist am Rathenauplatz. Die Börse hat sich noch nicht bedankt.","An der Börse heißt zu spät Verlust. Bei mir heißt das Anschluss."],
    ["GOLDSTÜCK WIEDER DA","Der goldene Bembel ist zurück. Auf dem Auftrag steht ein Haken, auf dem Krug hoffentlich kein Sprung.","So einen hatte meine Mutter. Der war Gold wert, weil er dicht war."],
    ["SIEBEN AUF EINEN STREICH","Alle sieben Kräuter für Oma! Die Zeil war ein Salatbuffet. Nur die Eier muss sie noch selber pellen.","Pimpinelle. Einmal vergessen, und du hörst es jedes Ostern."],
    ["KALLE ZAHLT!","Tanzauftrag im Rouge erledigt. An der Theke wird noch diskutiert, ob der letzte Schritt als Überstunde zählt.","Tanzen kann ich. Bloß nicht, wenn einer zuguckt."]
]
# Map key, name, subtitle, two possible angles, two matching copy texts.
const BEATS:=[
    [KEY_H,"Hauptbahnhof","Wer wartet, wenn der Zug längst weg ist?",
        "KEINER WILL ZUERST GEHEN","DER KUSS AUF GLEIS NULL",
        "Auf dem Vorplatz stehen zwei mit einem Koffer. Die eine sagt fünfmal Tschüss. Der andere steigt in vier Zügen nicht ein.",
        "Mitten auf dem Vorplatz. Ein Abschied so lang, dass selbst die Bahnhofsuhr kurz wegguckt."],
    [KEY_2,"Eiserner Steg","Was hängt zwischen zwei Ufern?",
        "SCHLÜSSEL ZUM GLÜCK WEG","MAIN MIT HERZKLOPFEN",
        "Ein Schloss, vier Initialen, drei davon durchgestrichen. Der Schlüssel? Der Main schweigt.",
        "Zwei Hände am Geländer. Dazwischen genau eine Handbreit Mut. Unten macht der Main auf diskret."],
    [KEY_1,"Römerberg","Wie klingt die Stadt nach dem letzten Foto?",
        "DAS FOTO OHNE MICH","KOPFSTEIN SCHLÄGT TAKT",
        "Alle vor die Fassade, bitte. Auf hundert Bildern fehlt der Mensch, der am längsten hier stand. Er hält die Kamera.",
        "Ein Rollkoffer rumpelt über den Platz. Eine Absatzspitze antwortet. Auf einmal hat der ganze Römerberg Swing."],
    [KEY_4,"Zeil","Wer hat hier wirklich das letzte Wort?",
        "MEIN SCHATTEN KAUFT EIN","FÜNF TÜTEN, EINE BANK",
        "Die Auslage strahlt. Im Glas trägt mein Spiegelbild den teuersten Mantel der Stadt. Ich lasse ihn da.",
        "Eine Bank unter den Bäumen. Vier Leute stehen. Fünf Einkaufstüten sitzen. Frankfurt, wir müssen reden."],
    [KEY_6,"Alte Brücke","Wo hat Frankfurt die meisten Hochhäuser?",
        "SKYLINE ZUM HALBEN PREIS","TÜRME GEHEN BADEN",
        "Jeder Turm kriegt einen Zwilling im Wasser. Beide mit Mainblick, einer mit sehr feuchtem Keller.",
        "Die Skyline steht Kopf im Main. Ein einziges kleines Boot genügt für den größten Wackelpudding der Stadt."],
    [KEY_7,"Sachsenhausen","Was bleibt vom Fest am anderen Ufer?",
        "DER LETZTE SAURE","RIPPEN MIT AUSSICHT",
        "Am Ufer schwört einer: Das ist mein allerletzter. Der Apfelwein hört geduldig zu. Er kennt das schon.",
        "Durch ein Geripptes sieht der Main aus wie eine Ziehharmonika. Ein Schluck, und das Nordufer spielt Walzer."],
    [KEY_5,"Hauptwache","Welche Richtung ist hier oben?",
        "B-EBENE SUCHT LICHT","AUFTAUCHEN ERLAUBT",
        "Ein Mensch kommt aus der Tiefe, sucht die Hauptwache und steht direkt davor. Kleine Pause für Ortskenntnis.",
        "Die Rolltreppe spuckt einen Schwarm aus. Drei Sekunden Sonne im Gesicht. Dann alle ab in die Zeil."],
    [KEY_3,"Hühnermarkt","Was ist alt genug, um neu zu sein?",
        "GESTERN FRISCH GEMACHT","EIN PLATZ, VIER ECHOS",
        "In der Neuen Altstadt fragt einer nach der Alten Neustadt. Am Hühnermarkt denkt man noch über die Antwort nach.",
        "In der Gasse sagt einer Gude. Vier Wände sagen Gude zurück. Freundlicher wird es heute nicht mehr."]
]
const SMALL:=[
    ["LETZTE BAHN VERPASST?","Horst stellt den Fahrplan auf den Kopf. Jetzt fährt die Letzte als Erste. Im Durstfink sind sie mit der Lösung sehr zufrieden.","Einsteigen, Türen freimachen. Ach, lass. Ich hab Feierabend."],
    ["GROSSE KLAPPE, KLEINES FENSTER","Stadtgespräch am Wasserhäuschen: Wenn Pit die Klappe hält, wie sollen wir dann bestellen? Betroffener schweigt seit vier Sekunden.","Vier Sekunden? Dann war das Band an der Kasse verklemmt."],
    ["WEG MIT DER NULL?","Braucht ein Dominostein ohne Punkte eine Brille? Horst tippt auf Schwarzarbeit. Der Doppelblanke gibt sich unbeschrieben.","Der steht bei mir für zwei freie Tage. Sehr selten."],
    ["EIN MAL OHNE ALLES","Am Kiosk wurde ein Käsebrötchen ohne Käse und ohne Brötchen verlangt. Pit reichte eine Tüte. Der Gast wollte keine.","So einen hab ich in der Bahn. Der will am liebsten am Einstieg aussteigen."],
    ["WER HAT DEN MAIN UMGERÜHRT?","Ein Löffel ist aus der Kaffeetasse verschwunden. Gleichzeitig dreht das Wasser unter der Brücke Kreise. Zufall? Wir meinen: Ja.","Guck mal in Pits Schürzentasche. Aber erst, wenn er sie ausgezogen hat."],
    ["DIE NACHT HAT PFAND","In der Kaiserpassage gilt ein neues Naturgesetz: Wo eine leere Flasche steht, hat irgendwer noch was gut.","Ein Bierdeckel ist wie ein Brief. Irgendwann kommt die Rechnung an."]
]
const WIRE:=[
    ["Main Postası","Gece vardiyası","Die Nachtschicht","Im Bahnhofsbistro legt eine Frau drei Stück Zucker zur Seite. Für ihren Mann. Sie wechseln die Schicht, ohne sich zu sehen."],
    ["NIGHT WIRE","The last tram","Die letzte Bahn","Ein Fahrer erzählt vom besten Platz der Stadt. Ganz vorn, beide Hände warm, bei jeder Fahrt ein anderes Fensterbild."],
    ["Sera Nuova","Voci sul Meno","Stimmen am Main","Auf dem Eisernen Steg zählt einer die Sprachen. Bei zwölf hört er auf. Es hat jemand seine gesprochen."],
    ["LE QUAI","Sans sommeil","Schlaflos","Eine Bäckerei macht Licht. Die halbe Straße fragt nach Frühstück, die andere Hälfte hätte gern noch Abendessen."],
    ["RILLE","Bass im Hof","12 Zoll für Frankfurt","Eine Nadel fällt, das Fenster vibriert. Gegenüber klopft jemand an die Wand. Im Takt. Platten gibt’s bei Malik."]
]
var current: Dictionary={}
var archive: Array[Dictionary]=[]
var printed: Dictionary={}
var serial:=0
var cutoff:=-999.
var edition:=""
var last_letter: Dictionary={}
var beat:=-1
var target:=Vector3.INF
var at_scene:=false
var filed:=0
var latest: Dictionary={}
var letters:=0
var splashes:=0
var best_dance:=0
var wet_time:=""
var show_time:=""

func splash(clock: String) -> void:
    splashes+=1
    wet_time=clock

func dance(hits: int,clock: String) -> void:
    if hits>best_dance:
        best_dance=hits
        show_time=clock

func _copy(tag: String,head: String,text: String,reply: String,art: String) -> Dictionary:
    return {"tag":tag,"head":head,"text":text,"reply":reply,"art":art}

func _points(n: int) -> String:
    return "%d Punkt"%n if n==1 else "%d Punkte"%n

func _facts(k) -> Dictionary:
    var g=k.game
    var facts:={}
    # A visited map pin means proximity only. It cannot prove a boat ride,
    # entry to a building or a particular way of getting there.
    for place in PLACES:
        if g.nav.visited.has(place):
            facts["ort/"+place]=_copy("KLATSCH   /   "+place.to_upper(),PLACES[place][0],PLACES[place][1],"Guck, wegen dir brauchen die jetzt ’nen zweiten Fotografen.","sky")
    if not g.service.history.is_empty():
        var purchase: Dictionary=g.service.history.back()
        var shop:="Backstube Kranz" if purchase.source=="kranz" else "Mainkauf"
        facts["bon/%d"%g.service.history.size()]=_copy("DER KASSENZETTEL","WER KAUFT DENN SO WAS?","%s bei %s, für %s. So steht es auf deinem letzten Bon von Kranz oder Mainkauf. Die Spesenprüfung im Durstfink ist eröffnet."%[purchase.name,shop,g.euro(purchase.price)],"Schneid den Preis unten ab, dann sieht’s gleich nach Geschenk aus.","cup")
    var pub=g.gleis.book
    if pub.record>0:
        facts["dart/%d"%pub.record]=_copy("GLEIS 13   /   DART","%d! DAS SITZT"%pub.record,"Deine beste Dartrunde im Gleis 13 hat %s auf die Tafel gebracht. Der Radiergummi hat sich krankgemeldet."%_points(pub.record),"Immer schön auf die Wand. Dann bleiben wenigstens die Gläser ganz.","dart")
    if pub.best_dance>0:
        facts["tanz/%d"%pub.best_dance]=_copy("GLEIS 13   /   TANZ","DIE SOHLEN GLÜHEN","Deine beste Runde an der Musikbox: %d von 8 Treffern. Der Boden wollte sich dazu nicht äußern."%pub.best_dance,"Wenn du noch mal hingehst: Für mich was mit ganz viel Akkordeon.","vinyl")
    if pub.right>0:
        facts["quiz/%d"%pub.right]=_copy("STAMMTISCHWISSEN","WEISS DA WER WAS?","Deine richtigen Antworten beim Kneipenquiz im Gleis 13: %d. Pit will zur Sicherheit sämtliche Bierdeckel auf Spickzettel untersuchen."%pub.right,"Ich hätt die Fragen gewusst. Bei den Antworten hapert’s.","cup")
    if g.kaiser.vinyl:
        var crate=g.kaiser.vinyl.crate
        if not crate.tape.is_empty():
            var id: int=crate.tape.back()
            var record: Dictionary=crate.releases[id]
            facts["tape/%d"%id]=_copy("NADELSTEG   /   MUSIK","OHRWURM MIT NADEL","Auf deinem Tape: »%s« von %s. Maliks Nachbarn können angeblich die Basslinie mitsingen. Durch zwei Wände."%[record.title,record.artist],"Bring mir doch mal was mit, das im Takt von den Schienen läuft.","vinyl")
    for shop in g.kaiser.activities:
        var source: String=shop.get_script().resource_path
        if source=="res://play/schmaus.gd" and shop.visited.size()==3:
            facts["schmaus"]=_copy("PASSAGE   /   KULINARISCH","EINMAL ALLES BITTE!","Bei Közbogen, Rosi und im Café Goldammer hast du bestellt. Die Passage hat keinen Stern. Aber jetzt immerhin einen Restaurantkritiker.","Nächstes Mal bringst du mir ein Stück Kuchen mit. Danke.","cup")
        if source!="res://play/daddel.gd": continue
        for id in shop.records:
            var points: int=shop.records[id]
            if points<=0 or not shop.NAMES.has(id): continue
            facts["spiel/%s/%d"%[id,points]]=_copy("NACHTSPIEL   /   BESTE RUNDE",_points(points).to_upper()+"!","Dein Bestwert bei »%s« hängt uns noch in den Augen. Susi hat Marken, Pit hat Kaffee. Das kann spät werden."%shop.NAMES[id],"Bei mir am Tisch brauchst du keine Marke. Nur Nerven.","vinyl")
    for id in g.jobs.done:
        if id is int and id>=0 and id<JOBS.size():
            var j: Array=JOBS[id]
            facts["auftrag/%d"%id]=_copy("DEINE AKTE   /   ERLEDIGT",j[0],j[1],j[2],"sky" if id!=3 else "vinyl")
    if splashes>0:
        var splash_text:="Dein Bad hat Wellen geschlagen. Der Main konnte nicht ausweichen. Pit bietet ein Handtuch, Horst eine ehrliche Meinung."
        if splashes>1: splash_text="Schon %d Mal mit einem Platscher ins Wasser! Die Fische fordern feste Badezeiten. Einen Bademeister stellt das Echo nicht."%splashes
        facts["bad/%d"%splashes]=_copy("AM WASSER   /   "+wet_time,"WER BADEN GEHT …",splash_text,"Erst abtrocknen, dann die Zeitung lesen. Sonst haste die Schlagzeile auf der Stirn.","sky")
    if best_dance>0:
        facts["rouge/%d"%best_dance]=_copy("ROUGE   /   "+show_time,"KALTE FÜSSE? VON WEGEN!","Mit %d von 12 Treffern hast du das Tanzduell im Rouge gewonnen. Unser Reporter hat beim Mitschreiben den Takt verloren."%best_dance,"Bei mir wird auch getanzt. Immer wenn ich an der Haltestelle anfahre.","vinyl")
    if k.bottles>0 and k.refunds==0:
        facts["pfand"]=_copy("PFANDFAHNDUNG","25 CENT AUF FREIEM FUSS","Bei Pit steht noch Pfand für dich offen. Am Tresen gegen Bares einzulösen. Wir bitten die Bevölkerung, ruhig zu bleiben.","Das musste in die Zeitung? Ich hätt’s dir auch so gesagt.","cup")
    if k.served_best>0:
        facts["schicht/%d"%k.served_best]=_copy("AUSHILFE BEI PIT","DIE KASSE SINGT","Dein Rekord am Nachtfenster: %d von 6 Bestellungen richtig. Pit findet, so könne er endlich mal in Ruhe im Stehen sitzen."%k.served_best,"Ich hätte gern einen Kaffee. Das war jetzt die leichte Aufgabe.","cup")
    if k.pane.best>=2:
        facts["fenster/%d"%k.pane.best]=_copy("AM FENSTER   /   PASSAGE","BLICK IN DIE ZUKUNFT","Du hast %d Mal in Folge richtig getippt, wohin der nächste Mensch am Fenster läuft. Die Redaktion möchte dringend die Lottozahlen."%k.pane.best,"Ich wusste das auch. Ich sag’s nur immer erst hinterher.","tram")
    if k.cap_best>0:
        facts["deckel/%d"%k.cap_best]=_copy("FENSTERBANKSPORT","DECKEL DRAUF!","Deine beste Serie beim Kronkorkenschnippen am Fenster: %s. Die erste Reihe wird gebeten, die Getränke festzuhalten."%_points(k.cap_best),"Die Kronkorken unter der Heizung holt ihr aber selber wieder raus.","dart")
    if k.gifts>0:
        facts["gabe"]=_copy("LEUTE   /   GRIESHEIM","FREIRUNDE FÜR HORST","Du hast Horst am Dominotisch was spendiert. Der Fahrer aus Griesheim lehnt jede Auskunft über die Qualität der Bestechung ab.","Schreib rein: Bei mir wird nicht geschmiert. Nur das Brötchen.","cup")
    if k.rounds>0:
        var w:=str(k.wins)+(" Sieg" if k.wins==1 else " Siege")
        var matches:=str(k.rounds)+(" Partie" if k.rounds==1 else " Partien")
        var total:=_points(k.score)
        var headline: String=["HORST MACHT DICHT","KEINER GÖNNT DEM ANDERN WAS","HORST AUSGESPIELT!"][k.last_result+1]
        facts["spielbericht/%d"%k.rounds]=_copy("LETZTER STEIN   /   SPORT",headline,"Deine Bilanz gegen Horst: %s in %s, %s auf dem Aushang. Der Verband tagt am Stehtisch."%[w,matches,total],"Der Verband bin ich. Ich geh jetzt in Revision.","domino")
    if k.solved>0:
        facts["rätsel/%d"%k.solved]=_copy("DIE RÄTSELECKE","ENDSTATION GENIE?","Horsts offene Partien haben es in sich. So viele hast du schon geknackt: %d von 10. Der Rest wartet im Blechkasten."%k.solved,"Ich hab die im Depot ausgetüftelt. Wenn einer fragt: in der Pause.","domino")
    if k.alias_name!="":
        facts["ruf/"+k.alias_name]=_copy("NEU AM TISCH","HIER KOMMT "+k.alias_name.to_upper()+"!","Du hast deinen Tischnamen gewählt. Horst schreibt ihn auf den Aushang. Im Melderegister der Stadt steht weiterhin nichts davon.","Das muss ich erst mal in Schönschrift hinkriegen.","domino")
    if k.score>18:
        facts["meister"]=_copy("SONDERAUSGABE   /   TABELLE","LEYLA VOM THRON!","Mit %d Punkten stehst du auf Platz eins am Dominotisch. Leyla hat 18. Horst fordert Videobeweis. Pit hält die Zeitung hoch."%k.score,"Ich geb’s zu, du bist besser. Sag das bloß nicht der Zeitung.","domino")
    if not latest.is_empty(): facts["reportage/%d"%filed]=latest
    if not last_letter.is_empty(): facts["brief/%d"%letters]=last_letter
    return facts

func refresh(k) -> Dictionary:
    var weather=k.game.city.weather
    var hour: float=weather.hours
    var part:="NACHT" if hour<5. or hour>=22. else ("FRÜH" if hour<11. else ("MITTAGS" if hour<16. else "SPÄT"))
    var sky:="Regen" if weather.rain>.44 else ("Niesel" if weather.rain>.015 else "Trocken")
    var facts:=_facts(k)
    var fresh: Array=[]
    for id in facts:
        if not printed.has(id): fresh.append(id)
    var elapsed: float=k.game.elapsed
    # Reading the same rack twice must not shuffle the news or bill again.
    if not current.is_empty() and fresh.is_empty() and printed.size()==facts.size() and elapsed-cutoff<180. and edition==part+sky:
        return current
    serial+=1
    edition=part+sky
    cutoff=elapsed
    var filler: Array=SMALL[(serial-1)%SMALL.size()]
    var pick:=_copy("LOKALES   /   GLOSSE",filler[0],filler[1],filler[2],"tram" if serial%2 else "domino")
    var lead: Dictionary=pick if fresh.is_empty() else facts[fresh.back()]
    var second: Dictionary=facts[fresh[-2]] if fresh.size()>1 else pick
    if fresh.is_empty():
        second=_copy("KAISERPASSAGE","DIE STADT SPIELT","Am Nordende sucht Horst Gegner für den letzten Stein. Am Fenster rollen Kronkorken. Wer lieber arbeitet, meldet sich bei Pit.","Ich mach Pause. Seit Jahren.","domino")
    # Keep every corroborated item in the issue, including ones below the fold.
    var inside: Array=[lead,second]
    printed.clear()
    for id in facts:
        if facts[id] not in inside: inside.append(facts[id])
        printed[id]=true
    var mins:=posmod(int(hour*60.),1440)
    current={"nr":serial,"clock":"%02d:%02d"%[mins/60,mins%60],"part":part,"sky":sky,
        "pages":inside,"owned":false,"letter":false}
    return current

func buy() -> void:
    if current.owned: return
    current.owned=true
    archive.push_front(current)
    if archive.size()>8: archive.pop_back()

func letter(sheet: Dictionary,answer: int) -> void:
    if sheet.letter: return
    sheet.letter=true
    letters+=1
    var old: Dictionary=sheet.pages[0]
    var comment: String=["Stimmt. Und ich war noch bescheiden.","So groß stand das nicht auf meinem Deckel.","Druckt lieber mal, was Horst im Schilde führt!"][answer]
    var reply: String=["Na gut. Bescheiden steht da ja jetzt.","Ich hab einen größeren Deckel, falls du den brauchst.","Der Presse sag ich nix mehr. Dir schon."][answer]
    last_letter=_copy("LESERBRIEF   /   DEINE ANTWORT","POST ANS ECHO","Zu »%s« (Nr. %d) schreibst du: „%s“ Pit hat die Antwort zwischen die Kassenbons geheftet."%[old.head,sheet.nr,comment],reply,"tram")

func file(angle: int) -> void:
    if not at_scene or beat<0: return
    var data: Array=BEATS[beat]
    latest=_copy("DEINE KOLUMNE   /   "+str(data[1]).to_upper(),data[3+angle],data[5+angle],"Dass du so schreiben kannst! Ich heb mir den Ausschnitt auf.","sky" if beat!=0 else "tram")
    filed+=1
    at_scene=false
    beat=-1
    target=Vector3.INF
