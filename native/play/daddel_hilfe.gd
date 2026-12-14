extends RefCounted
## Rules cards are also the cabinet's local pause. Esc still releases the
## player immediately, including while a card is up.
const Ink=preload("res://play/daddel_bild.gd")
const TEXT:={
    "salon_cabinet":[
        "Kurz lenken wechselt eine Spur, halten führt weiter.",
        "Gelbes Tor mit Taxi-Zeichen nehmen, dann durchs blaue Ziel.",
        "Pro Fahrt gibt es zwei Chancen zum Ein- und Aussteigen.",
        "Drei Sterne laden Turbo. Er schützt und sammelt auf allen Spuren.",
        "Fahrgäste geben Extrapunkte für erfüllte Wünsche.",
        "2 Fahrten   /   6 Fahrten   /   Susis 88.410 schlagen"],
    "salon_bembel":[
        "Fang die Äpfel mit der Öffnung deines Bembels.",
        "Je länger die Serie, desto mehr Punkte gibt’s.",
        "Ein Butzen im Krug kostet ein Herz. Es gibt drei.",
        "Das Beben vergrößert den Fangbereich für einen Moment.",
        "Butzen in Reichweite schleudert es vors Schaufenster.",
        "9 Äpfel   /   24 Äpfel   /   36 Äpfel"],
    "salon_lichtstau":[
        "Dreh die Leitungen, bis jede Station Strom hat.",
        "Das Feld mit dem Blitz ist die Quelle und auch drehbar.",
        "Ein farbiger Punkt am Leitungsende heißt, es fehlt der Anschluss.",
        "Hilfe dreht ein Feld richtig und kostet vier Züge.",
        "Jeder Zug über dem Richtwert kostet 160 Punkte.",
        "3 Netze   /   höchstens 3 Hilfen   /   39.000 ohne Hilfe"],
    "salon_flipper":[
        "Starte im hellen Bereich.",
        "Links und rechts schlagen.",
        "Alle Puffer anzünden",
        "bringt 7 Sekunden ×3.",
        "Ein Stoß rettet die Kugel.",
        "Schutz beim ersten Aus",
        "für etwa vier Sekunden.",
        "1 / 5 / 12 Schläge",
        "Für drei Sterne auch",
        "zwei Puffer-Serien."],
    "salon_orakel":[
        "Die Herzen nähern sich.",
        "Drück genau beim Treffen.",
        "Der nächste Puls ist schneller.",
        "Jeder Treffer zählt bis 100.",
        "Der Bon zeigt deine Summe.",
        "110 / 201 / 259 Punkte"]}

static func paint(b: Ink,site: String,title: String,c: Color,small: bool,oracle: bool,playing: bool) -> void:
    var w:=384 if small else 500 if oracle else 960
    var h:=630 if oracle else 720
    var contents: Array=TEXT["salon_flipper" if small else site]
    var mid:=w*.5
    b.box(0,0,w,h,Color(Ink.INK,.937))
    b.box(15,16,w-30,4,c)
    b.text("PAUSE" if playing else "SPIELREGELN",mid,65,21,c,w-44,0,b.mono)
    b.title(title.to_upper(),mid,133,48,Ink.PAPER,w-48)
    b.box(22,157,w-44,1,c)
    var y:=206.
    var step:=39. if small else 52. if oracle else 60.
    var count:=7 if small else 5
    for i in count:
        b.text(contents[i],mid,y,22 if small else 27,Ink.PAPER,w-44)
        y+=step
    b.star(mid,y-3,16,c)
    for i in range(count,contents.size()):
        y+=step
        b.text(contents[i],mid,y,22 if small else 26,c,w-39)
    b.text("Üben ist gratis. Nur Markenrunden zählen für Preise." if not small and not oracle else "Preise nur mit Marke",mid,h-47,21,Ink.DIM,w-38)
