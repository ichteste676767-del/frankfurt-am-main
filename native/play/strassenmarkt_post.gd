extends RefCounted
## Each delivery is a two-person joke or a request that can be solved from
## the actual price signs. First alternative is correct before shuffling.
const TO_RITA:=[
    ["Vier Euro hab ich. Ich brauch was im Brötche. Für die Rindsworscht reicht’s heut net.",
        "Bratworscht","Rindsworscht","Fritten","Genau vier Euro. Lotte zählt sogar im Schlaf noch Kleingeld."],
    ["Sag der Rita, ich will was aus der Knolle. Und meine sieben Kräuter oben drauf!",
        "Fritten mit Grie Soß","Rindsworscht","Fritten pur","Ohne Lottes Kräuter wär das nur ein Häufchen Kartoffeln."],
    ["Ich brauch was Kaltes mit Sprudel. Die Äpfel dafür sind hoffentlich von uns!",
        "Apfelschorle","Orangen","Grie Soß","Die Äpfel? Von ihr. Das Wasser krieg ich allein noch hin."],
    ["Die Worscht für viere ist für meinen Bruder. Ich nehm die für fünfzig Cent mehr.",
        "Rindsworscht","Bratworscht","Fritten","Doppelt Senf dazu. Dann klaut ihr der Bruder nix."],
    ["Einmal für genau so viel wie mein Kräuterbund. Bitte nix Grünes obendrauf.",
        "Fritten pur","Fritten mit Grie Soß","Apfelschorle","Drei fünfzig. Wer hat hier eigentlich bei wem abgeschrieben?"],
    ["Rita weiß schon, was ich mein. Steht ganz dick über ihrer Klappe.",
        "Rindsworscht","Bratworscht","Grie Soß","Für sie sogar die mit den dunklen Streifen vom Rand."],
    ["Mein Neffe sucht die teuerste Portion auf der Karte. Der will groß werden.",
        "Fritten mit Grie Soß","Rindsworscht","Apfelschorle","Vier neunzig. Sag ihm, ich warte immer noch auf den Wachstumsschub."],
    ["Es geht gleich zum Gleis. Nur was zu trinken, für zwo fünfzig.",
        "Apfelschorle","Fritten pur","Bratworscht","Deckel sitzt. Für den Sprint zur Sechzehn!"]
]
const TO_LOTTE:=[
    ["Ich brauch das ganze Grünzeug für die Soß. Alle sieben auf einmal.",
        "Kräuterbund","Petersilie allein","Tomaten","Sieben Stück, kein Dill. Die Rita merkt das beim ersten Löffel."],
    ["Was kostet bei Lotte am wenigsten? Bei mir kommt’s mit Sprudel ins Glas.",
        "Äpfel","Birnen","Orangen","Zwei sechzig! Und die mit den Dellen machen die beste Schorle."],
    ["Für mein Chutney brauch ich die roten Dinger für drei zwanzig. Bloß keine Äpfel!",
        "Tomaten","Äpfel","Birnen","Sie tut so geheimnisvoll. Ich weiß sogar, wie viel Essig sie nimmt."],
    ["Bring mir das Obst, das oben schmal ist und unten einen Bauch hat. Wie mein Senftopf.",
        "Birnen","Äpfel","Orangen","Birnen für die Rita. Ihr Senftopf hat allerdings keinen Stiel."],
    ["Ich hab nur drei Euro. Gib mir das Obst, bei dem noch zehn Cent für die Spardose bleiben.",
        "Orangen","Äpfel","Birnen","Zwei neunzig. Die Schale hebt sie auf, die kommt in den Kuchen."],
    ["Für die Frühschicht die teuerste Sorte aus den vier Kisten. Weich müssen sie sein.",
        "Birnen","Tomaten","Orangen","Drei neunzig. Eine zum Gleichessen leg ich ihr noch obendrauf."],
    ["Die Kollegin hat dreieinhalb Euro für frische Grie Soß da gelassen. Was brauch ich?",
        "Kräuterbund","Tomaten","Birnen","Den Bund aus Oberrad. Die Schnittlauchspitzen gucken oben raus."],
    ["Ritas Spezialsenf, Teil eins. Erst mal was Süßes direkt links von den Tomaten.",
        "Birnen","Orangen","Äpfel","Birnensenf! Jetzt weiß ich endlich, wofür sie die alle braucht."]
]
const NAMES:=["Lotte","Rita"]
const WALK:=["Zum roten Grillwagen Richtung Innenstadt","Zum gestreiften Dach Richtung Bahnhof"]
var source:=-1
var current: Array=[]
var choices: Array=[]
var cursor:=[0,0]
var solved:=0
var box:=[[],[]]
var correct:=0
var attempts:=0

func open(i: int,rng: RandomNumberGenerator) -> void:
    if source>=0: return
    source=i
    var deck: Array=TO_RITA if i==0 else TO_LOTTE
    if box[i].is_empty():
        # Keep the first exchange easy to recognise on the signs.
        var last:=int(cursor[i])
        var first:=0 if solved==0 else (last+1+rng.randi_range(0,deck.size()-2))%deck.size()
        box[i].append(first)
        for k in deck.size():
            if k!=first: box[i].insert(rng.randi_range(1,box[i].size()),k)
    cursor[i]=box[i].pop_front()
    current=deck[cursor[i]]
    correct=rng.randi_range(0,2)
    choices=[current[2],current[3]]
    if rng.randi_range(0,1)==1: choices.reverse()
    choices.insert(correct,current[1])
    attempts=0

func solve() -> void:
    solved+=1
    source=-1
