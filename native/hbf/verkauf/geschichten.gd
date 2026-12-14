extends RefCounted
## The chalk boards in Empfang are the price authority. No fares or ticket
## entitlements are issued by this desk.
const PEOPLE:=["Sibel","Eddi","Frau Kern","Willi"]
const SHOPS:=["Backstube Kranz","Lesestoff","Reisezentrum","Zum Goldenen Bembel"]
const SHORT:=["Backstube","Kiosk","Auskunft","Ausschank"]
const GAME_NAMES:=["Sag Stopp!","Buchstabensalat","Platz für sechs","Mäxchen"]
const SERVICE:=["Aus der Backstube","Heutige Ausgabe","Wo muss ich hin?","Essen und Trinken"]
const ASK:=["Warum die Kirsche?","Was schreibst du da?","Wohin möchten Sie?","Wer ist auf dem Foto?"]
const HEAL:=[[14,19,32,18,12],[0,0,0,0],[0,0,0,0],[12,12,30,40,11]]
const GOODS:=[
    [["Laugenbrezel",160,"Die dunklen kriegen immer die Leute, die es eilig haben. Knacken lauter."],
    ["Butterweck",230,"Einen Finger dick Butter. Meine Oma hätte gesagt, das ist noch zu wenig."],
    ["Frankfurter Kranz",380,"Die Kirsche hebst du dir bis zum Schluss auf. Versprochen?"],
    ["Stückchen",220,"Heute mit Pudding. Ich hab die Ecke mit dem meisten Guss für dich."],
    ["Kaffee groß",280,"Vorsicht, der Deckel sitzt nur, wenn es zweimal klickt."]],

    [["Taunus-Echo",180,"Vier kleine Geschichten aus der Halle. Du kennst die Leute vielleicht schon."],
    ["Ansichtskarte",120,"Der Main ist auf dem Bild zu blau. Aber das bleibt unser Geheimnis."],
    ["Stadtgedicht",90,"Meine Frau sagt, ich soll’s laut lesen. Das trau ich mich noch nicht."],
    ["Schwarzes Brett",0,"Die Zettel sind von heute. Hier schreibt jeder, wie ihm der Schnabel gewachsen ist."]],

    [["Mainstern · Gleis 12",0,"Links von Ihnen liegt die Rampe. Geradeaus hoch, dann rechts an die Bahnsteigkante. Der Mainstern kommt aus Hamburg. Hier endet die Fahrt."],
    ["Ausgang zur Stadt",0,"Nach rechts zurück, an der Backstube vorbei. Durch eine der drei Glastüren, dann liegt der Vorplatz vor Ihnen."],
    ["Essen & Trinken",0,"Hinter Ihrem Rücken schenkt Willi aus. Oder nach rechts zu Sibel. Ich würde das Stück Kranz nehmen."],
    ["Verloren im Bahnhof",0,"Schauen Sie erst bei den Bänken hinter Ihnen. Da liegt seit Stunden ein gestreifter Schal. Den hebt keiner auf."]],

    [["Stöffche · 0,3 l",290,"Rautenmuster am Glas. Damit dir auch mit fettigen Fingern nix ausrutscht."],
    ["Sauergespritzte",290,"Erst das Stöffche, dann ein Spritzer Wasser. Hörste, wie das zischt?"],
    ["Handkäs mit Musik",550,"Essig, Öl, Zwiebeln. Ich lass dir das Fenster auf."],
    ["Grie Soß mit Ei",980,"Kresse, Kerbel, Borretsch, Pimpinelle, Petersilie, Schnittlauch, Sauerampfer. Sieben. Ich zähl nach."],
    ["Bethmännche",120,"Drei halbe Mandeln. Eine für dich, eine für mich. Und die dritte?"]]
]
const WELCOME:=[
    ["Gude! Dein Zug oder mein Kaffee, wer ist zuerst fertig?","Ich hab gerade die Bleche gedreht. Riechst du das?","Noch wach? Bei mir fängt der Tag gleich wieder an."],
    ["Morgen! Die Welt ist schon gedruckt. Sogar mit Tippfehlern.","Nur schauen? Sehr gut, dann kannst du mal Korrektur lesen.","Letzte Ausgabe! Morgen wickel ich Blumen drin ein."],
    ["Guten Morgen. Sie sind heute mein erster Fall ohne Koffer.","Reisezentrum, Kern. Einmal durchatmen. Wir finden das Gleis.","Ich hab noch Zeit. Um die Uhrzeit will sonst jeder nur nach Hause."],
    ["Zum Frühstück? Ei, du bist ja einer. Handkäs geht immer.","Setz den Koffer ab. Die Füß’ laufen dir schon nicht weg.","Du hast Glück. Ich hab die Würfel noch nicht eingepackt."]]
const RAIN:=["Bleib unter dem Dach. Ich mach dir die Hände warm.","Halt die Zeitung über den Kopf. Seite drei färbt ab.","Nasser Schirm? Stellen Sie ihn so lange neben sich.","Wenn’s draußen schon schüttet, schenk ich wenigstens ein."]
const AGAIN:=["Moment, lass mich raten. Wie vorhin?","Noch da? Ich dachte, du wärst schon am Meer.","Sie schon wieder! Jetzt kenne ich Ihr Gesicht besser als den Fahrplan.","Da biste ja. Dein Platz ist noch warm."]
const CLOSING:=["Bis zum nächsten Blech!","Mach mir keine Schlagzeilen!","Gute Reise!","Mach’s gut. Und trink noch ein Wasser!"]
const LINES:=[
    ["Mein Vater hat jeden Sonntag eine Kirsche auf die Torte gesetzt. Eine für sechs Leute. Wie teilt man die gerecht?",
        ["Sechs Kirschen drauf.","Verlosen!","Dem Bäcker geben."],
        ["Mein Vater hätte den Kopf geschüttelt und heimlich die siebte gegessen.","Ich schneid sechs Zettel. Aber wer zieht, darf nicht gucken.","Hat ihm nie einer angeboten. Nicht ein einziges Mal."],
        ["Ich hab gestern sechs Kirschen draufgesetzt. Papa hat sie alle abgezählt und gelacht.","Die Kirsche ging gestern an die Spülerin. Heute bleiben alle bis zum Schluss.","Papa hat sich gestern die Kirsche hinter’s Ohr geklemmt. Er ist zweiundsiebzig."]],
    ["Ich schreib seit dreißig Jahren jeden Abend eine Zeile über den Bahnhof. Ich brauch einen Titel.",
        ["Letzte Ausgabe","Menschen im Falz","Morgen, gleiche Uhrzeit"],
        ["Ja. Als wär jeden Abend ein bisschen Schluss mit der Welt.","Da, wo man zweimal lesen muss. Wegen der Knicke.","Das sag ich meiner Frau. Fast jeden Abend, fast pünktlich."],
        ["Die erste »Letzte Ausgabe« war gestern nach zehn Minuten vergriffen.","»Menschen im Falz« kommt gut an. Jetzt darf ich nur die Zeitung nicht mehr glätten.","»Morgen, gleiche Uhrzeit« hat meine Frau gelesen. Jetzt soll ich endlich pünktlich sein."]],
    ["Ich war seit siebzehn Jahren nicht mehr mit dem Zug weg. Wenn Sie einen freien Tag hätten, was würden Sie machen?",
        ["Nach Hamburg ans Wasser.","An die Mosel fahren.","Ohne Plan los."],
        ["Mein Bruder wohnt am Hafen. Vielleicht sollte ich einfach mal klingeln.","Ein Weinberg im Morgennebel. Ja. Den nehm ich.","Das wird schwer. Ich hab sogar die Mittagspausen bis März geplant."],
        ["Ich hab meinen Bruder angerufen. Der hat sich gefreut. Ich auch.","Der freie Tag ist genehmigt. Wanderschuhe stehen schon im Flur.","Gestern bin ich ohne Plan bis nach Hanau gekommen. Für mich ist das weit."]],
    ["Meine Schwester und ich beim ersten Ausschank. Seit drei Jahren reden wir nur noch über die Kasse. Was sag ich ihr?",
        ["Komm, wir würfeln.","Du fehlst mir.","Weißt du noch?"],
        ["Die hat mich früher schon beschummelt. Ein Naturtalent.","Das probier ich erst mal ganz leise. Du fehlst mir.","Dann erzählt sie wieder von dem Bembel, den ich hab fallen lassen."],
        ["Gegen meine Schwester hab ich gestern sechs Runden verloren. War der beste Abend seit Jahren.","Sie hat mich gestern umarmt. Und mir dann die Kasse erklärt. Wie früher.","Wir haben gestern den zerbrochenen Krug geklebt. Ein Stück fehlt immer noch."]]
]
# Each worker can send something to any of the other three. A different
# Hamiltonian cycle is drawn each day, with the player choosing where to start.
const GIFTS:=[
    ["","Tüte mit Satzzeichen","Kaffee mit Deckel","Salzbrezel"],
    ["Backseite der Zeitung","","Bleistift mit Radierer","Ein altes Foto"],
    ["Fahrplan von 1974","Korrigierter Abzug","","Zwei freie Abende"],
    ["Drei Mandeln","Vers für morgen","Apfel vom Lohrberg",""]]
const QUESTIONS:=[
    ["","Für den, der aus Kommas und Punkten seinen Lebensunterhalt macht. Heute sind sie aus Schokolade.","Für die Frau, die ihren Kaffee dreimal kalt werden lässt, weil immer jemand nach Gleis zwölf fragt.","Für den mit den Würfeln. Sag ihm, die geht aufs Haus."],
    ["Auf der Rückseite steht ein Rezept. Die mit den Kirschen wollte es unbedingt.","","Für die Frau, die nie einen Anschluss verpasst. Sie radiert nur ungern.","Da, der allererste Ausschank. Das hängst du dem Wirt neben die Zapfhähne."],
    ["Die Bäckerin sucht das Jahr, in dem ihr Vater hier angefangen hat. Den hab ich noch im Schrank gefunden.","Für den Mann mit der Zeitung. Er schreibt immer wieder »Gleis dreizehn«.","","Zwei Abende hab ich ihm rausgesucht. Da kann seine Schwester beim Ausschank mithelfen."],
    ["Für die Frau mit den warmen Händen. Damit macht sie die besten Bethmännchen.","Der muss noch mit in die Spätausgabe. Sag ihm, es reimt sich auf Bembel.","Für die, die immer nur Pläne hat und nie Mittagspause. Frisch gepflückt.",""]]
const THANKS:=["Für mich? Komm her, du kriegst die schönste Brezel vom Blech.","Ich druck deinen Namen klein unten rechts. Da guckt jeder hin.","Das ist aber nett. Dafür geh ich heute sogar pünktlich in die Pause.","Das muss ich meiner Schwester zeigen. Danke fürs Rüberbringen!"]
const PAPER:=["Die Kirsche auf dem Kranz","Zwei Zeilen zum Feierabend","Die Frau mit dem Fahrplan","Geschwister im Ausschank"]
const LEADS:=["Sibel packt kurz vor Feierabend noch eine Tüte für den Mann, der jeden Tag die leeren Bleche holt.","Am Zeitungstisch stapeln sich die Hefte. Im obersten steht ein Gedicht, mit Bleistift, direkt neben dem Wetter.","Frau Kern hat schon vielen Leuten die Welt gezeigt. Selbst hat sie davon meistens bloß die Fahrzeiten gesehen.","Wenn im Bembel die letzte Flasche klirrt, zählt Willi die Gläser für zwei. Auch wenn er allein ist."]
const POEMS:=["Die Halle hat ein Dach aus Glas. Darunter wird kein Abschied nass.","Ein Koffer bleibt noch an der Tür. Der ganze Zug wartet mit mir.","Auf Gleis zwölf rollt der Norden ein. Ein Möwenschrei verirrt sich an den Main.","Ein letzter Zug, ein leeres Blatt. Wie viele Anfänge die Stadt doch hat."]
const NOTES:=["»Verschenke Sauerteig. Er heißt Herbert und muss morgens gefüttert werden.«  — Sibel","»Suche den Schluss von diesem Satz. Zuletzt gesehen am«  — Eddi","»Bitte kein Kleingeld mehr für Auskünfte. Ein freundliches Nicken reicht.«  — Kern","»Wer gegen mich gewinnt, spült nicht. Wer verliert, auch nicht.«  — Willi"]
const CARDS:=["Grüße aus der Stadt, in der man sogar beim Warten Leute kennenlernt.","Hier riecht es nach Kaffee und warmem Eisen. Du würdest ewig bleiben.","Wir treffen uns unter der Uhr. Wie früher. Ich bring die Zeitung mit.","Bin gut angekommen. Und aus Versehen ein bisschen geblieben."]
