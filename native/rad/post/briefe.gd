extends RefCounted

## Each pair lives on the same street. Position 0 is in a hurry, position
## 1 is carrying something breakable. Either can be first. The first hand
## writes its own line, the second has an answer to that particular note.
class Contact:
    var who:String
    var face:String
    var parcel:String
    var first:String
    var letter:String
    var answer:String
    var last:String
    var trouble:String

    func _init(row:Array) -> void:
        who=row[0]
        face=row[1]
        parcel=row[2]
        first=row[3]
        letter=row[4]
        answer=row[5]
        last=row[6]
        trouble=row[7]

var title:String
var intro:String
var again:String
var people:Array[Contact]=[]

func _init(id:int) -> void:
    var story:Array=BOOK[id]
    title=story[0]
    intro=story[1]
    again=story[2]
    for i in 2:
        people.append(Contact.new(story[3+i]))

const BOOK:=[
    ["Gleis zwölf","Jule zieht weg. Ihr Papa Rudi drückt sich vorm Abschied.",
    "Jule ist wieder da. Rudi hat das Begrüßen auch nicht geübt.",
    ["Jule","studentin","Fahrkarte",
    "Danke! Sag mal, steht mein Vater immer noch am Kiosk?",
    "Papa, zum Winken musst du schon herkommen.",
    "Er kommt mit? Der hat doch noch die Hausschlappen an!",
    "Er hat sich nicht getraut. Typisch Papa. Ich ruf ihn aus dem Zug an.",
    "Zug weg. Dann frühstück ich halt noch mal mit Papa."],
    ["Rudi","rentner","Schneekugel",
    "Guck, der ganze Römer in so ’nem Glas. Von meiner Tochter.",
    "Jule, heb mir den Platz am Fenster auf. Ich fahr bis Fulda mit.",
    "Sie will mich doch dabei? Halt mein Brötchen. Ich renn!",
    "Da fährt sie hin. Und hier auf dem Römerberg schneit’s im August.",
    "Da tropft’s ja raus. Jetzt hab ich den Main in der Hosentasche."]],

    ["Die Siebte","Für die erste Grüne Soße am neuen Stand fehlt genau ein Kraut.",
    "Die Schlange geht schon bis zur Moselstraße.",
    ["Esra","tuch","Pimpinelle",
    "Ei, da isse! Mit sechs Kräutern hätten sie mich hier fortgejagt.",
    "Anton, wenn’s schmeckt, schreib ich deinen Namen auf die Tafel.",
    "Seine Mutter kommt? Gib mir den Topf, ich rühr noch einmal um.",
    "Ausverkauft. Ich hab Anton den letzten Löffel aufgehoben.",
    "Jetzt gibt’s die Kartoffeln mit Salz. Morgen machen wir’s richtig."],
    ["Anton","brille","Soßenschale",
    "Die mit dem blauen Rand! Da hat die Mama immer Sonntagssoß drin gemacht.",
    "Esra, Mama kommt probieren. Sie will den Löffel ablecken.",
    "Meinen Namen? Schreib lieber Hilde. Das Rezept ist von ihr.",
    "Hab den Stand von hier riechen können. Dafür zieh ich wieder her.",
    "Ein Sprung im Rand. Na gut, dann wird’s ein Kräutertopf."]],

    ["Seite B","Im Viertel legt ein Geschwisterpaar zum ersten Mal getrennt auf.",
    "Heute haben sie zwei Plattenspieler und nur eine Steckdose.",
    ["Ivo","hoodie","Nadel",
    "Komm rein, der Saal ist voll! Ohne die Nadel müsst ich singen.",
    "Lea, leg um elf unsere B-Seite auf. Ich mach die Fenster auf.",
    "Ihr erstes Lied? Gut, ich schick meine Leute zum Tanzen raus.",
    "Die tanzen noch. Sag meiner Schwester, sie kann übernehmen.",
    "Der erste Titel war a cappella. Ich brauch jetzt ein Wasser."],
    ["Lea","leder","Testpressung",
    "Ganz frisch gepresst. Mein Bruder hat sich noch nicht mal bedankt.",
    "Ivo, der erste Titel ist für dich. Hör mal vor der Tür.",
    "Um elf? Dann hört man uns beide auf der ganzen Taunusstraße!",
    "Durch die Wand hör ich den Bass. Ich leg einfach im Takt dazu auf.",
    "Die eiert aber ordentlich. Das wird wohl ein Walzer."]],

    ["Nachtschalter","Zwei Leute machen Feierabend. Beide haben für den anderen gekocht.",
    "Die zwei haben immer noch keinen gemeinsamen freien Tag.",
    ["Bo","bau","Linsensuppe",
    "Die hat ja noch Dampf! Na, was gab’s drüben in der Küche?",
    "Min, warte an der Ampel. Ich bring zwei Löffel mit.",
    "Das ist unser Tisch! Setz dich ruhig dazu. Den Stuhl holen wir rein.",
    "Mit Worscht. Genau wie damals am ersten Abend in Frankfurt.",
    "Kalt. Auf dem Herd ist noch Platz, das krieg ich hin."],
    ["Min","buero","Reisschale",
    "Unser gutes Porzellan auf dem Rad? Du hast Nerven.",
    "Bo, der Tisch am Fenster ist frei. Heute essen wir im Sitzen.",
    "Zwei Löffel? Der zweite hängt seit drei Wochen an seinem Schlüsselbund.",
    "Zweimal Abendessen. Bleibt morgen die Küche kalt.",
    "Schade um den Deckel. Die Schale nehm ich trotzdem."]],

    ["Ein Schuh zu viel","Auf der Zeil läuft eine Braut im Turnschuh zum Standesamt.",
    "Diesmal ist es der andere Fuß.",
    ["Sibel","jogger","Linker Schuh",
    "Absatz dran, Schleife dran. Und wo steckt jetzt mein Bräutigam?",
    "Mo, nimm die Turnschuhe. Wir laufen nachher zum Main.",
    "Er trägt auch Turnschuhe? Dann schenk ich den hier meiner Schwester.",
    "Das war knapp. Danke! Heute heirat ich sogar in zwei Farben.",
    "Zu spät, die Bilder sind fertig. Der Turnschuh bleibt drauf."],
    ["Mo","banker","Ringkästchen",
    "Ich hab fünfmal nachgezählt. Es sind zum Glück noch zwei.",
    "Sibel, ich hab meine Turnschuhe an. Du darfst deine anlassen.",
    "Zum Main? Da haben wir uns das erste Mal die Füße platt getanzt.",
    "Wir sind beide zu früh. Dann laufen wir noch eine Runde um die Hauptwache.",
    "Der Deckel klemmt. Damit muss sich gleich mein Trauzeuge rumschlagen."]],

    ["Dachkonzert","Ein Straßenkonzert zieht von der Zeil auf den Balkon um.",
    "Heute gibt’s Zugaben bis die letzte S-Bahn fährt.",
    ["Ada","gruen","Saiten",
    "Prima. Ich spiel schon seit ’ner Stunde auf fünf Saiten.",
    "Ben, spiel leise. Unten schläft einer im Kinderwagen.",
    "Der Chor ist da? Dann fang ich mit dem Refrain an.",
    "Da hinten seh ich Ben im Fenster. Wir brauchen gar keinen Verstärker.",
    "Der Schlussakkord ging auch auf fünf. Zum Glück."],
    ["Ben","student","Mundharmonika",
    "Das Ding war bei jedem Straßenfest dabei. Hör mal!",
    "Ada, die halbe Biebergasse singt mit. Lass die erste Strophe weg.",
    "Psst. Dann spiel ich das Wiegenlied von meinem Opa.",
    "So viele Leute! Normalerweise spielen wir vor ’nem Hund und zwei Tauben.",
    "Das hohe C pfeift. Ich spiel heut nur die tiefen Töne."]],

    ["Zuckerguss","Am Fahrtor läuft eine Wette um die besten Bethmännchen.",
    "Die Jury hat Nachschlag verlangt.",
    ["Dora","oma","Mandeln",
    "Drei halbe Mandeln pro Stück, sonst zählt das nicht.",
    "Sami, wenn ich gewinne, darfst du das Blech allein abschlecken.",
    "Teilen? Gut. Aber die Schüssel behalt ich.",
    "Sag dem Bub, die sind so gut, die hätt ich selber backen können.",
    "Der Ofen ist schon aus. Dann rösten wir sie eben für morgen."],
    ["Sami","pulli","Bethmännchen",
    "Kein Krümel Zucker auf dem Deckel. Bin ich froh!",
    "Dora, wir teilen den Preis. Hab sowieso bei dir abgeschrieben.",
    "Den Teig fand ich schon als Bub besser als die Plätzchen.",
    "Zweiter Platz. Gegen meine Oma ist das eigentlich ’n Sieg.",
    "Sieht aus wie Streusel. Dann gibt’s Streusel auf Apfelkompott."]],

    ["Fernweh","Zwei Schwestern schicken sich aus Frankfurt gegenseitig Urlaubspost.",
    "Neue Runde. Diesmal grüßen beide aus Sachsenhausen.",
    ["Rita","tourist","Postkarten",
    "Der Römer bei Nacht. Bis der Dampfer ablegt, krieg ich die alle voll.",
    "Anke, bin gut gelandet. Wetter wie drüben bei dir. Kuss.",
    "Ein Souvenir vom Main? Das stell ich zu den Muscheln aus Rimini.",
    "Die Karte kriegt einen Stempel. Sonst glaubt mir keiner, dass ich weg war.",
    "Schiff weg. Muss ich wohl zu Fuß nach Sachsenhausen."],
    ["Anke","buero","Miniatursteg",
    "Sogar die kleinen Schlösser sind dran. Wie die das machen!",
    "Rita, bring mir ein Souvenir mit. Ich hab dir auch eins.",
    "Wetter wie hier? Dann hat sie bestimmt wieder den Schirm vergessen.",
    "Fünf Minuten über den Main. Länger halt ich’s ohne sie auch nicht aus.",
    "Geländer ab. Gut, dass Rita den Modellbaukleber noch hat."]],

    ["Halbe Halbe","Am Schaumainkai wartet ein erstes Blind Date. Beide wollen zahlen.",
    "Die beiden verabreden sich immer noch am falschen Baum.",
    ["Lutz","brille","Warme Brezeln",
    "Sie hat gesagt, ich erkenn sie am Bembel. An so ’nem Tag am Main!",
    "Nora, ich bin der mit dem Salz am Kinn.",
    "Klar roll ich die Decke aus. Seit gestern üb ich den Knoten.",
    "Jetzt weiß ich, wer sie ist. Die Einzige, die mich die ganze Zeit angrinst.",
    "Schon hart. Na gut, zum Eindunken in den Handkäs langt’s."],
    ["Nora","studentin","Bembel",
    "Vorsicht, den hat mein Bruder getöpfert. Ich hab bloß die Blümchen gemalt.",
    "Lutz, roll schon mal die Decke aus. Die mit den grünen Punkten.",
    "Salz am Kinn? Oh, dann wink ich seit fünf Minuten dem Falschen.",
    "Ich seh ihn schon. Jetzt muss ich mich nur noch trauen.",
    "Da klappert ein Henkel. Heute gießen wir mit beiden Händen ein."]],

    ["Blaupause","Unter den Platanen wird ein neuer Blick auf die Skyline gesucht.",
    "Jetzt wollen sie Frankfurt bei Gegenlicht malen.",
    ["Alma","tuch","Blaudruck",
    "Das Blatt schnell in die Sonne! Der Himmel wird gleich dunkelblau.",
    "Olli, halt für einen Moment still. Dein Schatten ist mit drauf.",
    "Den Himmel weglassen? Gut, dann wird’s eben ein Bild vom Fluss.",
    "Nur Papier, Licht und ein bisschen Wasser. Und schon gehört mir die Skyline.",
    "Zu lang im Licht. Jetzt hab ich einen sehr blauen Nachmittag."],
    ["Olli","leder","Glasplatte",
    "Noch ein Stück Glas. So langsam können wir ’ne ganze Ausstellung machen.",
    "Alma, lass den Himmel weg. Im Wasser sind die Türme schöner.",
    "Mein Schatten im Museum? Sogar mein Vater wird staunen.",
    "Komm nachher wieder, du kriegst den ersten Abzug.",
    "Ein Riss quer durchs Bild. Sieht aus wie ein Blitz über der Stadt."]],

    ["Glücksbringer","Zwei Fans streiten sich, wer den Ausgleich bringt.",
    "Wieder Rückstand. Die beiden haben dich schon gesucht.",
    ["Pia","fan","Glücksschal",
    "Der muss noch vor der Ecke hoch! Letztes Mal hat’s auch geklappt.",
    "Kurt, dreh den Becher um. Jetzt kommen wir!",
    "Linke Hand? Meinetwegen halt ich den Schal mit den Zähnen.",
    "Ich guck jetzt nicht hin. Immer wenn ich nicht hingucke, fällt eins.",
    "Ecke vorbei. Jetzt muss der Schal bis zur Nachspielzeit oben bleiben."],
    ["Kurt","rentner","Tonbecher",
    "Den hab ich seit meinem ersten Spiel. Nur zum Anfassen, trinken tu ich da nix draus.",
    "Pia, den Schal in die linke Hand! Sonst heben wir uns auf.",
    "Umgedreht! Guck, die ganze Reihe neben mir macht mit.",
    "Ich glaub, es liegt am Rad. Bleib bis zum Abpfiff da.",
    "Abgesplittert. Zum Glück ist die gute Seite noch ganz."]],

    ["Auswärts daheim","Am Stadiontor kommen zwei ehemalige Mitspieler wieder zusammen.",
    "Das Rückspiel ist für die Halbzeit angesetzt.",
    ["Toni","bau","Eintrittskarte",
    "Dreißig Jahre nicht gesehen. Ob er mich noch erkennt?",
    "Nico, ich bin’s. Der, der jeden Elfer verschossen hat.",
    "Die Sieben! Der konnte sogar mit links flanken.",
    "Ich hab ihn am Gang erkannt. Immer noch auf Zehenspitzen.",
    "Den Anpfiff hab ich verpasst. Macht nix. Ich bin wegen Nico hier."],
    ["Nico","pulli","Mannschaftsfoto",
    "Da stehen wir. Alle mit derselben Frisur, sogar der Trainer.",
    "Toni, such die Sieben. Ich hab das alte Trikot an.",
    "Jeden bis auf einen! Das war das Finale in Bornheim.",
    "Ich stell mich zu ihm. Das wird ein neues Mannschaftsfoto.",
    "Glas kaputt. Aber das Foto ist heil, gell?"]],

    ["Spätschicht","Zwei Schaufenster werden heute zum ersten Mal gemeinsam dekoriert.",
    "Heute darf die ganze Straße die Farben aussuchen.",
    ["Feli","gruen","Lichterkette",
    "Wenn die hier brennt, sieht man uns bis zur Hauptwache.",
    "Jo, mach dein Licht aus. Ich gebe das Zeichen.",
    "Drei, zwei, eins! So macht man das in der Großen Bockenheimer.",
    "Ah, da drüben geht’s auch an. Jetzt sind wir eine richtige Straße.",
    "Die Zeitschaltuhr ist durch. Ich hol die Leiter noch mal."],
    ["Jo","student","Glassterne",
    "So dünn wie Seifenblasen. Meine Hände zittern jetzt schon.",
    "Feli, zähl von drei runter. Ich steh am Schalter.",
    "Licht aus! Ich wollte sowieso nie allein im Rampenlicht stehen.",
    "Einen Stern häng ich für dich ins Fenster. Da, neben die Kasse.",
    "Ein Zacken fehlt. Der kommt ganz nach hinten."]],

    ["Kleines Besteck","Am Rathenauplatz probiert jemand zum ersten Mal Handkäs mit Musik.",
    "Sie wollen wissen, ob die Musik jedes Mal anders klingt.",
    ["Gero","jogger","Röstbrot",
    "Das Brot knistert! Krieg ich dazu eigentlich Messer und Gabel?",
    "Aylin, bitte keine Zwiebeln. Ich hab gleich noch ein Gespräch.",
    "Bloß ein Messer? Na, da spar ich beim Abwasch.",
    "Mein erster Handkäs. Ich nehm gleich noch einen.",
    "Schon weich. Dann saugt sich’s wenigstens schön voll."],
    ["Aylin","tuch","Handkäsglas",
    "Riechst du was? Nein? Dann hat der Deckel gehalten.",
    "Gero, es gibt nur ein Messer. Die Gabel ist für den Kuchen.",
    "Ohne Zwiebeln? Dann spielt die Musik heute eben ganz leise.",
    "Er hat sich einen zweiten bestellt. Ich halt schon mal die Luft an.",
    "Oha, die Marinade läuft aus. Die ganze Gasse hat was davon."]],
]
