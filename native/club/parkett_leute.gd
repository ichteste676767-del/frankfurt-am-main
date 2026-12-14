extends RefCounted
## The hall regulars are fictional adults. The borrowed wardrobe keys are
## mesh IDs. No recordings, profiles, or progress follow the player home.
const CAST:=[
    {
        "name":"Mona","age":34,"model":"buero","band":"ff536c","top":Vector3(1.,.18,.34),
        "hello":"Meine Kollegin wettet, du traust dich nicht. Ich hab zehn Euro auf dich gesetzt.",
        "again":"Na endlich. Ich dachte schon, du übst heimlich vor dem Spiegel.",
        "lead":"Mein Einsatz. Lass mich dich mal drehen.",
        "dare":"Siehst du den Tisch da drüben? Wetten, die machen mit?",
        "flirt":"Sag mal, was krieg ich von den zehn Euro?",
        "invite":"Ich hätt was Besseres. Darf ich ein bisschen näher kommen?",
        "close":"So. Jetzt kann sie uns nicht mehr von den Lippen ablesen.",
        "out":"Ich hol mir jetzt meine zehn Euro ab. Bleib so frech.",
        "echo":"Keiner sagt morgen im Büro ein Wort darüber.",
        "wish":3
    },{
        "name":"Levent","age":36,"model":"leder","band":"36dfd0","top":Vector3(.32,.68,.77),
        "hello":"Ich fahr sonst nachts Taxi. Heute will ich mal hinten sitzen. Du führst.",
        "again":"Na, Stammkundschaft! Noch ’ne Runde um den Block?",
        "lead":"Jetzt zeig ich dir, wie man in der Elbestraße wendet.",
        "dare":"Die da am Tisch schlafen gleich ein. Wecken wir sie?",
        "flirt":"Fährst du immer so dicht auf?",
        "invite":"Nur wenn ich darf. Noch ein Stück näher?",
        "close":"Vergiss das Taxi. Ich lauf nachher mit dir zum Main.",
        "out":"Ich muss mal gucken, wo mein Bruder steckt. Der ist frisch geschieden.",
        "echo":"So klingt’s sonst nur, wenn die Eintracht trifft.",
        "wish":1
    },{
        "name":"Yasmin","age":31,"model":"gruen","band":"ffc459","top":Vector3(.33,.9,.70),
        "hello":"Ich hab bis eben in der Münchener gespült. Wehe, du lässt mich hier stehen.",
        "again":"Die Füße tun immer noch weh. Komm, jetzt erst recht.",
        "lead":"Verdreh mir ruhig den Kopf. Aber erst bist du dran.",
        "dare":"Kannst du auch auf den Bass hören, wenn ich dich so anguck?",
        "flirt":"Ich steh drauf, wenn du so das Kommando übernimmst.",
        "invite":"Gut. Willst du noch ein Stück näher kommen?",
        "close":"Mhm. Jetzt hab ich glatt vergessen, was ich vorhatte.",
        "out":"Ich hab meiner Schwester einen Tanz versprochen. Bis gleich, ja?",
        "echo":"Das zeig ich denen morgen in der Küche!",
        "wish":2
    },{
        "name":"Carlo","age":42,"model":"banker","band":"97adff","top":Vector3(.31,.43,.88),
        "hello":"Ist mein Hochzeitsanzug. Die Scheidung war gestern. Mach was draus.",
        "again":"Guck mal, der Anzug hält noch. Versuch’s noch mal.",
        "lead":"Das hab ich vor der Hochzeit zwölf Wochen lang geübt.",
        "dare":"Kriegst du den ganzen Laden dazu, sich zum Affen zu machen?",
        "flirt":"Ich find dich ohne Ring ziemlich attraktiv.",
        "no":"Danke. Aber heute will ich einfach nur tanzen.",
        "out":"Meine Trauzeugin wartet mit zwei Schorlen. Hat sich gelohnt.",
        "echo":"Das war jetzt schon besser als die Hochzeit.",
        "wish":3
    },{
        "name":"Doro","age":38,"model":"pulli","band":"d082ff","top":Vector3(.78,.28,.84),
        "hello":"Ich hab meine letzte S-Bahn gerade absichtlich verpasst. Dein Einsatz.",
        "again":"Deinetwegen verpass ich auch noch die erste.",
        "lead":"Ich hab in Offenbach tanzen gelernt. Halt dich fest.",
        "dare":"Wenn der Bass gleich kommt, lass uns den Saal aufwecken!",
        "flirt":"Wenn ich dich noch mal dreh, verpass ich meine auch.",
        "invite":"Wir könnten langsamer machen. Kommst du näher?",
        "close":"Ach, scheiß auf die S-Bahn.",
        "out":"Ich geh kurz Wasser trinken. Meine Knie sind ganz weich.",
        "echo":"Die hören uns bis Offenbach!",
        "wish":1
    },{
        "name":"Mats","age":33,"model":"brille","band":"b6f479","top":Vector3(.66,.83,.4),
        "hello":"Vorhin hab ich hier noch die Kabel verlegt. Jetzt gehört der Bass uns.",
        "again":"Die Brille ist wieder gerade. Lass uns weitermachen.",
        "lead":"Gib mir mal die Hand. Ich zeig dir meinen Lieblingstrick.",
        "dare":"Gleich auf die Eins. Ich will wissen, wer da hinten noch wach ist.",
        "flirt":"Du, ich glaub, du hast mich ein bisschen verrückt gemacht.",
        "invite":"Gegenseitig. Tanzen wir einen Moment ganz eng?",
        "close":"Ich spür deinen Puls. Oder ist das meiner?",
        "out":"Ich muss kurz ans Pult. Irgendwer hat am Bass gedreht.",
        "echo":"So laut hab ich die hier noch nie gehört!",
        "wish":2
    }
]
# First a whisper during the mutually chosen close dance, then the
# partner's answer, and a private reference for the next encounter.
const SECRET:={
    "Mona":["Die zehn Euro waren mir von Anfang an egal.","Mir auch. Ich hab gar nicht gewettet.","Hast du meiner Kollegin von unserer Wette erzählt?"],
    "Levent":["Wohin fährst du, wenn du allein sein willst?","Unter die Friedensbrücke. Heute wär ich da gern zu zweit.","Ich war schon fast auf dem Weg zur Brücke."],
    "Yasmin":["Ich mag, wie deine Hand zittert.","Das erzählst du niemandem. Ich bin hier die Coole.","Heute zitterst du. Abgemacht?"],
    "Doro":["Ich hab noch nie jemanden im Nachtbus geküsst.","Ich schon. Ganz hinten links sitzt man gut.","Zwei Plätze hinten links, richtig?"],
    "Mats":["Ich hab den Bass gar nicht mehr gehört.","Ich schon. Du hast mir gerade ins Mikro geflüstert. Quatsch!","Keine Sorge. Das Mikro ist diesmal wirklich aus."]
}
const REPEAT:=[
    "Jetzt kann ich’s. Du bist dran!",
    "Noch eine und ich seh dich doppelt.",
    "Lass die anderen mal Luft holen."
]
const TEASE:=[
    "Ich hab genau gesehen, wie du gemogelt hast.",
    "Du grinst schon wieder. Was hast du vor?",
    "So guckst du bestimmt alle an.",
    "Du bist ja schlimmer als ich!",
]
const MISS:=[
    "Wir zwei gegen den Rest vom Laden, hm?",
    "Einen Tick früher! Genau wenn der Ring aufblitzt.",
    "Die brauchen wohl noch ’ne Einladung."
]
const CHEER:=[
    "%s, lass mir den nächsten Tanz übrig!",
    "Vorsicht, %s. Dieser Blick macht süchtig.",
    "Na, %s? Zeig mal, was du kannst!"
]
const NAMES:=["","Drehung","Führ mich","Alle mit!","Flirten","Eng tanzen"]

