extends RefCounted
## Die ersten vier Sätze wechseln sich ab. Wer den dritten gehört hat,
## kann ein Detail aufgreifen. Die beiden reagieren auch aufeinander.
## Antwort: Wortlaut, erster Sprecher, Geste, Replik, Gegenrede, Trennung.
## Ortsvariante: Naviziel (9 Rouge, 12 Hauptbahnhof), Satz, Wortlaut.
const SCENES:=[
    {
        "clips":["angry","text","talk2","text"],
        "local":[9,0,"Lösch das Video. Man sieht mein Gesicht vorm Rouge."],
        "talk":[
            "Mach das verdammte Video weg. Man sieht mein Gesicht.",
            "Sind doch nur die Leute aus der Schicht in der Gruppe.",
            "Der Chef ist seit Montag auch drin.",
            "Scheiße. Er schreibt gerade."
        ],
        "ask":"Würdest du so ’n Video von mir in die Gruppe stellen?",
        "answers":[
            ["Lösch den Mist.",0,"nod","Danke. Und zwar bei allen, du Genie.","Da steht nur noch ‚Für mich löschen‘.",false],
            ["Ich will’s sehen.",0,"angry","Klar. Setz dich dazu. Eintritt fünf Euro.","Lass gut sein. Ich mach’s weg.",true],
            ["Was schreibt der Chef?",1,"text","‚Wer filmt da? Ich brauch den Rest vom Lied.‘","Der singt doch selbst im Hintergrund!",false]
        ]
    },
    {
        "clips":["angry","shrug","talk2","laugh"],
        "local":[12,3,"Dann setzen wir uns da am Kaisersack an den Tisch."],
        "talk":[
            "Du hast den Ring versetzt? Den von meiner Oma?",
            "Zwei Mieten, drei Mahnungen. Was hättste denn gemacht?",
            "Oma hat den damals beim Pokern gewonnen.",
            "Dann weißte ja, wie wir ihn zurückkriegen."
        ],
        "ask":"Sag du mal. Ring behalten oder Miete zahlen?",
        "answers":[
            ["Miete zuerst.",1,"shrug","Siehste. Von ’nem Ring wird die Bude nicht warm.","Den Pfandschein krieg trotzdem ich.",false],
            ["Frag vorher, verdammt.",0,"angry","Genau. Den Schlüssel kannste mir gleich dalassen.","Hier. Den Briefkasten machste ab jetzt selber.",true],
            ["Oma soll spielen.",0,"laugh","Die räumt dir den halben Kaisersack ab.","Dann ruf sie an. Ich trau mich nicht.",false]
        ]
    },
    {
        "clips":["arms_crossed","angry","shrug","phone"],
        "local":[9,0,"Du hast mich hier vorm Rouge geküsst. Vor meiner Frau."],
        "talk":[
            "Du hast mich in der Taunusstraße geküsst. Vor meiner Frau.",
            "Du hast gesagt, ihr seid durch!",
            "Wir sind durch. Sie weiß es bloß noch nicht.",
            "Ach, fick dich. Ich ruf sie selber an."
        ],
        "ask":"Ist das für dich schon ’ne Trennung, wenn nur einer davon weiß?",
        "answers":[
            ["Sag’s ihr. Jetzt.",0,"phone","Ja, Schatz? Nee, ich bin noch im Büro …","Gib das Scheißtelefon her!",true],
            ["Da gehören zwei dazu.",1,"angry","Drei, du Rechengenie.","Lass uns wenigstens hier weggehen.",false],
            ["Weiß deine Frau Bescheid?",0,"shrug","Also, so ganz genau …","Sie hat mir grad geschrieben. Sie will was trinken gehen.",true]
        ]
    },
    {
        "clips":["talk2","hands_hips","shrug","laugh"],
        "local":[9,1,"Der im Rouge mit der roten Krawatte. Ab in die Kasse."],
        "talk":[
            "Wer zum Teufel gibt vierzig Euro Trinkgeld?",
            "Der Typ mit der roten Krawatte. Geht alles in die Kasse.",
            "Der hat mir die Scheine in die Socke gesteckt.",
            "Für den Griff hätt ich ihm die Finger in den Äppler getunkt."
        ],
        "ask":"Vierzig Euro Trinkgeld. Teilen wir das mit der Küche?",
        "answers":[
            ["Alle kriegen was.",1,"nod","Auch die Spülküche. Die macht den Laden hier dicht.","Okay. Aber dem mit der Krawatte bringst du das Bier.",false],
            ["Steck’s ein.",0,"laugh","Danke, Betriebsrat. Ich mach Feierabend.","Toll. Und ich zähl wieder allein die Kasse.",true],
            ["Schuhe aus. Nachzählen.",0,"laugh","Ei, in der andern Socke steckt noch ’n Zehner!","Den krieg ich. Du schuldest mir seit Mai Wechselgeld.",false]
        ]
    },
    {
        "clips":["arms_crossed","think","talk2","nod"],
        "local":[12,2,"Jeden Sonntag ’ne Sprachnachricht. Immer hier vom Bahnhof."],
        "talk":[
            "Drei Monate Funkstille. Und jetzt ‚Gude, was geht?‘",
            "Ich war in der Klinik. Tut mir leid.",
            "Ich hab dir jeden Sonntag ’ne Sprachnachricht geschickt.",
            "Ich weiß. Die vom letzten Sonntag hör ich jeden Tag."
        ],
        "ask":"Wie fängt man nach drei Monaten wieder an?",
        "answers":[
            ["Kaffee am Bahnhof?",1,"nod","Da, wo der Kaffee nach Aschenbecher schmeckt?","Wie früher. Komm.",false],
            ["Lasst euch Zeit.",0,"think","Ich geh jetzt mal ’ne Runde um den Block.","Ich bleib noch kurz hier.",true],
            ["Was war am Sonntag?",0,"laugh","Meine Katze hat ins Handy geschnarcht.","Vier Minuten zwölf. Die beste Nachricht überhaupt.",false]
        ]
    },
    {
        "clips":["hands_hips","shrug","talk2","think"],
        "local":[12,0,"Sechs Leute für ein Taxi. Wir stehen doch direkt am Taxistand!"],
        "talk":[
            "Sechs Leute, ein Taxi. Wie hast du dir das vorgestellt?",
            "Zwei sind doch schon in der S-Bahn.",
            "Ja, aber die Braut sitzt mit denen im Zug nach Hanau.",
            "Scheiße. Wer von euch war denn dann gerade auf meinem Rücken?"
        ],
        "ask":"Die halbe Hochzeit ist weg. Und jetzt?",
        "answers":[
            ["Ruft die Braut an.",1,"phone","Besetzt. Ach, guck. Sie ruft mich an.","Dann geh halt dran, du Vollpfosten!",false],
            ["Ab an den Taxistand.",0,"wave","Ich wart am Hauptbahnhof. Such du den Rest.","Ich such erst mal meinen linken Schuh.",true],
            ["Dann ab nach Hanau.",1,"laugh","Zurück nach Hanau? Da sind wir doch losgefahren!","Ei, dann wissen die wenigstens, wo sie pennen.",false]
        ]
    },
    {
        "clips":["angry","shrug","talk2","laugh"],
        "local":[12,0,"Gegenüber vom Bahnhof, steht da. Die Sau vermietet mein Zimmer!"],
        "talk":[
            "Diese Sau vermietet mein Zimmer für die Messe.",
            "Du hast doch noch den Schlüssel. Geh rein.",
            "Hab ich. Da lag einer im Bett. Mit meiner Wärmflasche.",
            "Haste wenigstens geklopft?"
        ],
        "ask":"Was machste, wenn plötzlich ein Fremder in deinem Bett liegt?",
        "answers":[
            ["Vermieter anrufen.",0,"phone","‚Herzlich willkommen im Herzen Frankfurts …‘","Der hat sogar ’ne verdammte Hotline.",false],
            ["Bei Freunden pennen.",1,"shrug","Du kannst auf meine Couch. Wenn der Hund dich lässt.","Dann nehm ich den Boden. Komm.",false],
            ["Wärmflasche zurückholen.",0,"angry","Stimmt. Meine Mutter hat den Bezug gestrickt.","Geh schon mal hoch. Ich hol uns was zu trinken.",true]
        ]
    },
    {
        "clips":["hands_hips","talk2","shrug","think"],
        "local":[9,0,"Drei Stunden hier vorm Rouge. Jetzt bin ich zu schick?"],
        "talk":[
            "Drei Stunden am Einlass und dann bin ich zu schick?",
            "Du hast dem Türsteher deine Visitenkarte gegeben.",
            "Hinten drauf stand meine private Nummer.",
            "Der hat die Karte gerade seinem Kollegen gezeigt."
        ],
        "ask":"Was ist so schlimm dran, dem Türsteher die Nummer zu geben?",
        "answers":[
            ["Auf der Arbeit? Lass es.",0,"shrug","Ja, okay. War ’ne Scheißidee.","Komm, wir gehen noch ’ne Wurst essen.",false],
            ["Frag ihn nach Feierabend.",1,"angry","Ich steh hier keine drei Stunden mehr rum.","Dann hau doch ab. Ich wart hier.",true],
            ["Welche Nummer genau?",0,"text","Moment. Ach du Scheiße. Das war die vom Büro.","Montag früh freut sich der Empfang.",false]
        ]
    },
    {
        "clips":["talk2","text","talk2","laugh"],
        "local":[12,0,"Frühschicht vorbei. Ich komm hier ausm Bahnhof. Rad weg."],
        "talk":[
            "Stell dir vor, du kommst aus der Nachtschicht. Rad weg.",
            "Und jetzt steht es für vierzig Euro im Netz?",
            "Am Sattel klebt noch mein beschissenes Eintracht-Pflaster.",
            "Das klebt doch hier auf jedem zweiten Arsch."
        ],
        "ask":"Das im Inserat ist mein Rad. Wie beweis ich das?",
        "answers":[
            ["Hast du ein altes Foto?",0,"text","Hier. Ich, das Rad und mein Ex. Alle drei noch heil.","Zeig mal. Deins war ja blau.",false],
            ["Kauf’s zurück.",0,"angry","Ich zahl doch nicht für mein eigenes Rad. Ich lauf.","Ich komm mit. Warte doch mal!",false],
            ["Zeig das Pflaster.",1,"think","Auf dem Foto steht ‚Kickers Offenbach‘.","Okay. Ich geh mal ein paar Meter weiter.",true]
        ]
    },
    {
        "clips":["talk2","shrug","hands_hips","laugh"],
        "local":[12,0,"Die drehen hier vorm Bahnhof ‚Frankfurt ganz unten‘. Mit mir."],
        "talk":[
            "Die wollen mich für ’ne Doku. ‚Frankfurt ganz unten‘.",
            "Die haben mich vorhin auch gefragt. Kriegste Geld?",
            "Zwei belegte Brötchen. Für zwölf Stunden Dreh.",
            "Das ist ja weniger als bei uns im Kiosk."
        ],
        "ask":"Fürs Fernsehen einen auf kaputt machen. Würdste das machen?",
        "answers":[
            ["Was ist deine Geschichte?",0,"talk2","Ich hab drei Läden und Bandscheibe. Reicht das?","Bandscheibe ham die schon. Zweimal.",false],
            ["Scheiß auf die Kamera.",1,"nod","Genau. Such dir wen anders für dein Scheißelend!","Du, die Kamera da gehört der Sparkasse.",false],
            ["Was ist auf den Brötchen?",0,"shrug","Eins mit Ei, eins mit Ei ohne Eigelb.","Ich bin raus. Ich hol mir ’ne Rindswurst.",true]
        ]
    }
]
