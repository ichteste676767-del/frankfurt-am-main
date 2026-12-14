extends RefCounted
## Prices in cents. Market produce is sold in weighed portions or by the
## piece. The short descriptions double as the seller's tasting notes.
const HOUSES:={"grill":"Közbogen","obst":"Rosi am Main","cafe":"Café Goldammer"}
const CARDS:={
    "grill":[
        ["Vom Spieß","grie","doener","dueruem","falafel"],
        ["Vom Rost & Getränke","adana","koefte","ayran","cay"]],
    "obst":[
        ["Saftbar  ·  0,3 l","main","orange","apfel","granat"],
        ["Vom Baum","elstar","birne","pflaume","granny"],
        ["Frisch geschnitten","melone","saftorange","granatapfel","zitrone"],
        ["Stückware","ananas","mango","grapefruit","avocado"],
        ["Gemüsekorb","tomate","moehre","zucchini","aubergine"]],
    "cafe":[
        ["Konditorei","kranz","kaese","streusel","mandel"],
        ["Kaffeehaus","kaffee","espresso","cappuccino","kakao"]]
}
const DRINKS:={"grill":["","ayran","cay"],"obst":["","main","orange","apfel","granat"],"cafe":["","kaffee","espresso","cappuccino","kakao"]}
const CUTS:=[250,500,750]
# name, board price, recipe, hint, first bite
const MENU:={
    "grie":["„Grie Soß“ Döner",850,"spit","Sieben Kräuter aus Oberrad. Rosi liefert sie über den Gang.","Kühle Kräuter, heißes Brot. Der Sauerampfer kommt zuletzt."],
    "doener":["Döner",800,"spit","Sesamfladen, Rotkraut, Tomate und Joghurt.","Der Sesam knackt. Unten im Brot sammelt sich der Bratensaft."],
    "dueruem":["Dürüm",900,"spit","Dünner Yufka, kurz auf dem Rost. Mit Salat und Knoblauch.","Erst die Röstaromen, dann der Knoblauch."],
    "falafel":["Falafel",700,"heat","Kichererbsen und Petersilie, dazu Sesamsoße.","Unter der krossen Hülle ist die Falafel noch ganz weich."],
    "adana":["Adana-Teller",1500,"heat","Lamm vom Spieß mit Reis, gegrillter Tomate und Peperoni.","Rauch und Paprika. Die Schärfe zieht langsam an."],
    "koefte":["Köfte im Brot",800,"heat","Vom Holzkohlengrill, mit Zwiebeln und Sumach.","Saftige Köfte, säuerlicher Sumach und süße Zwiebeln."],
    "ayran":["Ayran  ·  0,25 l",250,"cold","Eiskalt und leicht gesalzen. Gut zu scharfen Köfte.","Der Schaum bleibt an der Oberlippe hängen."],
    "cay":["Çay im Glas",150,"sugar","Schwarzer Tee im Tulpenglas. Oben am Rand anfassen!","Heiß, kräftig, fast ein bisschen rauchig."],
    "main":["Mainmorgen",450,"cold","Apfel, Möhre und ein Stück Ingwer. Frisch gepresst.","Erst Apfel und Möhre. Dann kitzelt der Ingwer."],
    "orange":["Orange",400,"cold","Direkt aus der Presse, mit Fruchtfleisch.","Die Säure weckt dich bis in die Zehenspitzen."],
    "apfel":["Apfel",350,"cold","Naturtrüb, aus Äpfeln von der Streuobstwiese.","Schmeckt wie der erste Biss in einen Elstar."],
    "granat":["Granatapfel",500,"cold","Nur die Kerne. Die weiße Haut macht den Saft bitter.","Herb und tiefrot. Die Lippen haben jetzt Farbe."],
    "elstar":["Elstar",290,"kg","Rotbackig, süß und säuerlich. Rosi schneidet ihn auf.","Die Schale knackt hörbar."],
    "birne":["Birnen",340,"kg","Am Stiel schon weich. Heute sind sie genau richtig.","Ein Tropfen Birnensaft läuft über den Daumen."],
    "pflaume":["Pflaumen",490,"kg","Entsteint und halbiert, mit dunkelblauer Haut.","Die Haut ist sauer, das Fleisch schmeckt fast wie Mus."],
    "granny":["Granny Smith",320,"kg","Leuchtend grün und besonders fest.","So sauer, dass sich kurz alles zusammenzieht."],
    "melone":["Wassermelone",190,"kg","Aus der Kühlung. Rosi schneidet dicke Dreiecke.","Eiskalt bis an die Zähne. Ein Kern ist noch drin."],
    "saftorange":["Saftorangen",280,"kg","In Spalten, mit der Schale zum Festhalten.","Ein Spritzer landet auf der Serviette."],
    "granatapfel":["Granatäpfel",480,"kg","Rosi löst die Kerne direkt über der Schale.","Die roten Kerne platzen zwischen den Zähnen."],
    "zitrone":["Zitronen",390,"kg","In Scheiben. Traust du dich an eine ganze?","Für einen Moment geht nur ein Auge wieder auf."],
    "ananas":["Ananas",350,"piece","Eine ganze Frucht. Die erste Scheibe gibt’s hier.","Süß bis zum Strunk. Die Zunge kribbelt."],
    "mango":["Mango",280,"piece","Reif bis zum Stein, in Würfel geschnitten.","So weich, dass die Würfel fast zerfallen."],
    "grapefruit":["Grapefruit",120,"piece","Rosa Fruchtfleisch, von Hand filetiert.","Ein bitterer Nachgeschmack bleibt am Gaumen."],
    "avocado":["Avocado",190,"piece","Halbiert. Rosi hat noch grobes Salz da.","Schmilzt auf der Zunge wie Butter."],
    "tomate":["Tomaten",420,"kg","Aus der Steige ins Schälchen. Mit einer Prise Salz.","Süß, saftig, ein Hauch von Salz."],
    "moehre":["Möhren",190,"kg","Frisch geschält und in Stifte geschnitten.","So knackig, dass Rosi es hinter der Kasse hört."],
    "zucchini":["Zucchini",290,"kg","Als feine Streifen mit einem Spritzer Zitrone.","Kühl und mild. Die Zitrone bleibt."],
    "aubergine":["Auberginen",380,"kg","Zum Mitnehmen. Eine gegrillte Scheibe von nebenan als Kostprobe.","Hasans Grill hat auf der Scheibe dunkle Streifen hinterlassen."],
    "kranz":["Frankfurter Kranz",500,"cake","Buttercreme, Krokant, Sauerkirsche. Das Hausrezept von 1957.","Der Krokant knirscht noch, da schmilzt die Buttercreme schon."],
    "kaese":["Käsekuchen",400,"cake","Mit Quark und einem Hauch Zitronenabrieb.","Locker in der Mitte, am Rand schmeckt’s nach Karamell."],
    "streusel":["Apfelstreusel",400,"cake","Hessische Äpfel unter einer dicken Schicht Butterstreusel.","Warmer Apfel, Zimt und Streusel bis auf den letzten Krümel."],
    "mandel":["Bethmännchen",200,"cake","Drei Mandeln für die drei Söhne. Frankfurter Marzipangebäck.","Goldbraune Mandeln, zartes Marzipan und Rosenwasser."],
    "kaffee":["Kaffee",300,"sugar","Frisch aufgebrüht. Die Bohnen kommen aus der Hausröstung.","Ein kräftiger Schluck, mit einem Hauch Haselnuss."],
    "espresso":["Espresso",200,"sugar","Kurz aus der roten Hebelmaschine. Unterm Schaum fast schwarz.","Ein kleiner Schluck. Die Bitternote bleibt lange."],
    "cappuccino":["Cappuccino",400,"dust","Doppelter Milchschaum auf der dunklen Röstung.","Der erste Schluck ist fast nur Milchschaum."],
    "kakao":["Schokolade",400,"dust","Dunkle Schokolade, in heißer Milch geschmolzen.","Samtig und dunkel. Ein Schokorand bleibt an der Tasse."]
}
const OPTIONS:={
    "spit":["Kalb","Hähnchen","Kalb · scharf","Hähnchen · scharf"],
    "heat":["Mild","Scharf","Extra scharf"],"cold":["Pur","Mit Minze"],
    "sugar":["Ohne Zucker","1 Stück Zucker","2 Stück Zucker"],
    "dust":["Pur","Mit Kakao","Mit Zimt"],"cake":["Pur","Mit Sahne"],
    "kg":["250 g","500 g","750 g"],"piece":["1 Stück","2 Stück","3 Stück"]
}

static func price(id: String,option: int) -> int:
    if id.is_empty():
        return 0
    var item: Array=MENU[id]
    match item[2]:
        "kg": return roundi(float(item[1])*CUTS[option]/1000.)
        "piece": return item[1]*(option+1)
    return item[1]

static func beverage(id: String) -> bool:
    return MENU[id][2] in ["cold","sugar","dust"]

static func recovery(id: String,opt:=0) -> int:
    match MENU[id][2]:
        "spit","heat": return 35
        "cake": return 18
        "kg","piece": return 12+opt*8
    return 8

# A short exchange over the counter. Repeat customers and cross-counter
# pairings get different answers. No branch changes the posted price.
static func advice(id: String,opt: int,side: String,visited: Dictionary) -> String:
    if id=="grie" and visited.has("obst"):
        return "Rosi hat dich rübergeschickt? Von ihr sind die Kräuter."
    if id in ["main","apfel"] and visited.get("grill")=="grie":
        return "Noch Kräuter auf der Zunge? Dann nimm den Apfel pur."
    if id=="kranz" and visited.has("grill"):
        return "Nach dem herzhaften Teil fehlen noch Krokant und Kaffee."
    if id=="streusel" and visited.has("obst"):
        return "Im Streusel stecken die Äpfel von Rosi. Hast du sie erkannt?"
    if visited.values().has(id):
        return "Noch einmal das Gleiche? Ich hab dich schon erkannt."
    var kind: String=MENU[id][2]
    match kind:
        "spit","heat":
            if side=="ayran": return "Gut gewählt. Wenn’s brennt, hilft der kalte Ayran."
            if side=="cay": return "Den Çay lass ich noch ziehen, bis du mit dem Essen fertig bist."
            if opt>=2 or (kind=="heat" and opt==1): return "Da kommt Pul Biber drauf. Lieber einen Ayran dazu?"
            if id=="falafel": return "Ich mach die frisch. Noch warm schmeckt man die Petersilie."
            if id=="grie": return "Grie Soß mit Kalb, das ist unser Frankfurt im Fladenbrot."
            if id=="dueruem": return "Den Yufka röste ich kurz an. Dann hält die Rolle."
            return "Der Rand vom Spieß ist gerade kross. Davon schneid ich dir was ab."
        "cake":
            if side=="espresso": return "Passt gut. Die Süße verträgt einen kräftigen Espresso."
            if side=="kakao": return "Schokolade dazu? Dann sparen wir uns den Zucker obendrauf."
            if opt>0: return "Die Sahne schlage ich ganz frisch und ohne Zucker."
            if id=="mandel": return "Drei halbe Mandeln, nie vier. Schau mal genau hin."
            if id=="kranz": return "Die Kirsche ist der Rubin auf unserer kleinen Krone."
            return "Ein Stück vom Rand? Da ist der Boden schön mürbe."
        "cold":
            if id=="ayran": return "Wenn du’s frisch magst, leg ich noch Minze oben drauf."
            if opt>0: return "Riech mal. Die Minze kommt mit der ersten Lieferung aus Oberrad."
            if id=="main": return "Den Ingwer merkst du erst beim zweiten Schlucken."
            return "Wir pressen erst, wenn du bestellst. Der Schaum gehört dazu."
        "kg","piece":
            if side!="": return "Ich stell dir den Saft gleich mit aufs Tablett."
            if kind=="kg": return "Nur die Ware kommt auf die Waage. Das Schälchen rechne ich raus."
            return "Ich schneide dir ein Stück ab. Den Rest packe ich dir ein."
        "sugar":
            if id=="cay": return "Vorsicht, der ist heiß. Das Glas immer ganz oben anfassen."
            if opt>0: return "Den Zucker leg ich dir auf den Rand. So mag’s mein Vater auch."
            return "Erst mal pur probieren. Dann schmeckst du die Röstung."
    return "Etwas Zimt darauf? Der passt zur Milch und riecht nach Advent."

static func tasting(id: String,opt: int,with_food: String) -> String:
    if with_food!="":
        if id=="ayran": return "Der kalte, salzige Schaum nimmt der Soße die Schärfe."
        if id=="cay": return "Der heiße Tee spült die letzten Sesamkörner weg."
        if id=="espresso" and with_food=="kranz": return "Der Espresso löst die Buttercreme. Der Krokant knackt noch."
        if id=="apfel" and with_food=="granny": return "Der Saft schmeckt nach dem sauren Apfel besonders süß."
    match MENU[id][2]:
        "spit","heat":
            if opt>=2 or (MENU[id][2]=="heat" and opt>0):
                return "Die Chiliflocken knistern. Jetzt wäre ein kalter Ayran gut."
            if opt==1 and id=="grie": return "Zartes Hähnchen. Der Schnittlauch sticht durch die kühle Soße."
        "cake":
            if opt==1 and id=="kaese": return "Kühle Sahne und Zitrone, dann der mürbe Boden."
        "cold":
            if opt==1: return "Das erste Blatt Minze kitzelt an der Nase."
        "dust":
            if opt==2: return "Zimt und heiße Milch. Ein bisschen wie am Weihnachtsmarkt."
    return MENU[id][4]

static func finish_note(id: String,opt: int) -> String:
    match id:
        "main": return "Da ist er, der Ingwer. Erst jetzt wird’s im Hals warm."
        "granat": return "Am Glas ist ein roter Halbmond geblieben."
        "ayran": return "Jetzt schmeckst du das Salz unter dem Schaum."
        "cay": return "Beim zweiten Schluck ist der Tee gerade richtig."
        "grie": return "Jetzt kommt die Kresse durch. Hasan grinst."
        "dueruem": return "Ein Streifen Rotkraut ist im Papier gelandet."
        "adana": return "Die gegrillte Tomate ist innen noch richtig heiß."
        "mandel": return "Die letzte Mandel knackt. Auf dem Teller bleiben nur Krümel."
        "kranz": return "Ein bisschen Krokant klebt noch zwischen den Zähnen."
        "espresso": return "Auf dem Boden der Tasse bleibt ein dünner Ring Crema."
        "cappuccino": return "Unter der Milch kommt der Espresso durch."
        "kakao": return "Der Schokoladenrand ist noch warm."
        "melone": return "Saft an den Fingern. Gut, dass Rosi Servietten hat."
        "zitrone": return "Beim zweiten Bissen kneifst du beide Augen zu."
    match MENU[id][2]:
        "spit","heat": return "Jetzt zieht die Schärfe an." if opt>=2 else "Der letzte knusprige Rand ist der beste."
        "cake": return "Du sammelst die letzten Streusel mit der Gabel ein." if id=="streusel" else "Ganz am Rand ist der Boden am knusprigsten."
        "cold": return "Ein kalter Tropfen läuft außen über das Glas."
        "sugar": return "Noch ein Schluck, dann geht’s wieder raus auf die Kaiserstraße."
    return "Rosi reicht dir eine Serviette für die Finger."
