extends Node
## Spoken by gesture and in subtitles. The film projectionist's collection
## and the passenger's choices live for this visit to Frankfurt.
const TRACKS:=["","synth","techno","schlager","rap"]
const TITLES:=["Radio aus","Skyline FM","Main bei Nacht","Bembel FM","Mainhattan Rap"]
const FIRST:=[
    "Zum Rouge? Die Taunusstraße läuft andersrum. Ich zeig dir die Kinofassung.",
    "Zum Hauptbahnhof. Soll ich dich wecken oder guckst du mit?",
    "Von der Börse zum Rouge. Was hier Geld heißt, heißt da drüben Eintritt."
]
const STALL:=[
    "Drehpause. Ich hab noch saure Zungen im Handschuhfach.",
    "Die nächste Grünphase gehört uns. Außer der Kollege vor uns schläft ein.",
    "Früher hab ich bei so ’ner Pause schnell die zweite Rolle eingelegt.",
    "Ich schwör dir, diese Ampel kennt mein Kennzeichen.",
    "In Frankfurt ist jede rote Ampel eine Einladung zum Babbeln."
]
const DEPART:=[
    "Hier ist gut? Pass beim Aussteigen auf die Radler auf.",
    "Alles klar. Ich halt, sobald die Tür frei ist.",
    "Geht klar. Hier krieg ich dich trocken raus."
]
const TITLES_IN_TURN:=[
    ["Zwei Karten für den letzten Zug","Wiedersehen am Gleis"],
    ["Die Frau aus der Niddastraße","Gleis elf schweigt"],
    ["Der letzte Schoppen","Am Bahnsteig wird geheiratet"]
]
var ride
var saying:=""
var choices: Array=[]
var quiet:=false
var song:=0
var sessions:=0
var genre:=-1
var subtitle:=.0
var _answer:=""
var _track:=AudioStreamPlayer.new()
var _noise:=AudioStreamPlayer.new()
var _space:=AudioStreamPlayer.new()
var _sounds:={}
var _gap:=.0
var _age:=.0
var _asked:=false
var _invited:=false
var _stall:=0
var _waited:=false
var _moment:=0
var _moments: Array=[]
var _cut:=false
var _memory:=""
var _epilogue:=""
var _reply_time:=.0

func _init() -> void:
    add_child(_track)
    add_child(_noise)
    add_child(_space)

func setup(service) -> void:
    ride=service
    set_process(false)
    var mix=ride.game.klang.mix
    if mix and mix._active:
        for voice in [_track,_noise,_space]: voice.bus=mix.body
        _space.stream=mix.sounds.get("reifen")

func _process(_dt: float) -> void:
    var paused: bool=ride.game.screen!="play"
    for channel in [_track,_noise,_space]: channel.stream_paused=paused

func _fx(key: String) -> void:
    if DisplayServer.get_name()=="headless": return
    if key not in _sounds:
        var wav:=AudioStreamWAV.new()
        var data:=PackedByteArray()
        var rng:=RandomNumberGenerator.new()
        rng.seed=1742
        var n:=int((.74 if key=="window" else .28)*22050.)
        data.resize(n*2)
        var low:=.0
        for i in n:
            var t:=i/22050.
            var hiss:=rng.randf_range(-1.,1.)
            low=lerpf(low,hiss,.31)
            var thump:=sin(TAU*t*(107.-t*120.))*exp(-t*28.)
            var level:=.58*thump+.9*low*exp(-t*46.)
            if key=="window":
                var w:=t*(168.+8.*sin(t*5.7))
                level=(.092*sin(TAU*w)+.035*sin(TAU*w*4.)+.24*low)*smoothstep(.0,.09,t)
                level+=.21*thump
            elif key=="close":
                level+=.68*sin(TAU*t*67.)*exp(-t*16.)
            else: level*=.39
            var envelope:=smoothstep(.0,20.,i)*smoothstep(.0,1050.,n-i)
            data.encode_s16(i*2,roundi(clampf(level*envelope,-.97,.97)*32767.))
        wav.format=AudioStreamWAV.FORMAT_16_BITS
        wav.mix_rate=22050
        wav.data=data
        _sounds[key]=wav
    _noise.stream=_sounds[key]
    _noise.volume_db=-12. if key!="window" else -18.
    _noise.play()

func begin() -> void:
    _age=.0
    _gap=.0
    _moment=0
    _asked=false
    _invited=false
    _cut=false
    _reply_time=.0
    _waited=false
    genre=-1
    quiet=false
    song=0
    _answer=""
    saying=""
    choices.clear()
    _moments=_landmarks()
    set_process(true)
    _fx("door")
    if _space.stream and DisplayServer.get_name()!="headless":
        _space.volume_db=-70.
        _space.play()

func seated() -> void:
    _fx("close")
    if ride.requested:
        request(true)
    elif _epilogue!="":
        _say(_epilogue)
        _epilogue=""
    elif _memory!="":
        _say("Du wieder! „%s“ braucht ’ne Fortsetzung."%_memory)
    elif sessions>0:
        _say("Gude! Schön, dass du wieder da bist. Die Siebzehn hast du für dich.")
    else:
        _say(FIRST[ride.origin])
    sessions+=1

func _landmarks() -> Array:
    var wet: bool=ride.game.city.weather.rain>.11
    var late: bool=ride.game.city.weather.daylight<.27
    if ride.origin==ride.CLUB:
        return [
            [58.,"Die Taunusstraße. Da war mein erstes Kino. Zwei Säle, ein Vorführer. Ich."],
            [164.,"Wenn rechts die Leuchtschrift kommt, les ich die Namen immer rückwärts." if late else "Bei Tageslicht sieht man hier erst, wer gestern alles Zettel geklebt hat."],
            [287.,"Damals hat keiner aufs Handy geguckt. Das Licht ging aus. Und alle wurden still."],
            [402.,"Da ist der Bahnhof. Hinter jeder dieser Scheiben fängt ein Film an."]
        ]
    if ride.origin==ride.EXCHANGE:
        return [
            [55.,"Hier vorm Parkett hab ich mal ’nen Mann im Bärenkostüm eingeladen. Ohne Kopf."],
            [184.,"Die kleinen Filmrollen hier vorne? Die hat meine Tochter aus alten Knöpfen gemacht."],
            [316.,"Frankfurt bei Regen ist doppelt so groß. Guck mal runter auf den Asphalt." if wet else "An solchen Abenden hat mir immer das Licht im Vorführraum gefehlt."],
            [482.,"Früher musste ich die nächste Rolle einfädeln, bevor der weiße Punkt kam."],
            [594.,"Wenn der weiße Punkt kam, hieß es Augen auf, Nuri! Gleich wechselt die Rolle."],
            [726.,"Gleich kommt die Taunusstraße. Hier spielt jeder sein eigenes Stück."],
            [854.,"Im Rouge lass ich mir immer den Platz neben dem Techniker frei. Alte Gewohnheit."]
        ]
    return [
        [95.,"Hier am Bahnhof hatte ich meine erste Schicht. Neun Stunden. Zwei Fahrgäste."],
        [216.,"Ich hab beim Wenden immer den Dom gesucht. Heute such ich meine Lesebrille."],
        [363.,"Neben uns die Gleise. Wenn’s gut läuft, fahren wir ein Stück mit der Sechzehn."],
        [506.,"Karlstraße. Als mein Kino zugemacht hat, hab ich hier den Taxischein gefeiert."],
        [661.,"Seinerzeit hatte ich eine Kollegin, die konnte jeden Abspann auswendig."],
        [782.,"Mainzer Landstraße. Die haben wir im alten Kino mit ’nem Blech und Kies vertont."],
        [945.,"Hier rechts in die Weserstraße. Mach ruhig das Fenster auf. Das ist der Originalton."],
        [1096.,"Niddastraße. Einmal hat hier jemand aus dem dritten Stock ein Klavier verkauft."],
        [1214.,"Wollte wissen, ob ich’s im Kombi mitnehm. Hab gesagt, aber nur die schwarzen Tasten."],
        [1347.,"Das Licht in den Bäumen kriegt man mit keinem Scheinwerfer so hin." if late else "Links die Anlage. Die schönste Leinwand ist immer noch der Himmel über Frankfurt."],
        [1472.,"Ab hier Taunusstraße. Der letzte Schnitt gehört dir."]
    ]

func _say(line: String,answers: Array=[],id: String="") -> void:
    if quiet: return
    saying=line
    choices=answers
    _answer=id
    subtitle=maxf(4.3,.047*line.length()+1.29) if id.is_empty() else 13.
    _reply_time=1.+line.length()*.042
    _gap=subtitle+4.4

func talking() -> bool:
    return not quiet and _reply_time>.0

func _music(which: int) -> void:
    song=which
    _track.stop()
    if which==0 or DisplayServer.get_name()=="headless": return
    var sound: AudioStreamMP3=ride.game.funk._load("radio-"+TRACKS[which]+".mp3")
    if sound:
        sound.loop=true
        _track.stream=sound
        _track.volume_db=-18.
        _track.play()

func tune() -> void:
    _music((song+1)%TITLES.size())
    ride.game.hud.notice(TITLES[song],1.6)

func window() -> void:
    _fx("window")

func request(stop: bool) -> void:
    if stop: _say(DEPART[2 if ride.game.city.weather.rain>.1 else sessions%2])
    else: _say("Alles klar. Wir fahren durch.")

func reply(which: int) -> void:
    if which==2:
        quiet=not quiet
        _music(0)
        _answer=""
        choices=[]
        saying=""
        subtitle=.0
        _reply_time=.0
        _gap=2.
        if not quiet: _say("Wer schweigt, verrät das Ende nicht. Wo waren wir?")
        else: ride.game.hud.notice("Ruhe im Wagen · 3 zum Weiterbabbeln",1.9)
        return
    if quiet or which<0 or which>=choices.size(): return
    match _answer:
        "genre":
            genre=(which+sessions-1)%3
            _memory=TITLES_IN_TURN[genre][int(ride.origin==ride.CLUB)]
            _music([1,2,3][genre])
            var line: String=[
                "Der erste Kuss ist immer verwackelt. Der Kameramann muss ja auch gucken.",
                "Am Ende war’s der Vorführer. Der Einzige, der den ganzen Saal im Blick hatte.",
                "Dann bitte ohne Happy End. Bei uns im Kino war das Bier immer warm."
            ][genre]
            _say(line)
        "reel":
            if which==0:
                if not ride.lens.film: ride.lens.cinema()
                _say("Ton läuft. Kamera läuft. Den Rest macht Frankfurt.")
            else: _say("Am Fenster, gell? Da sitzt meine Tochter auch am liebsten.")
        "end":
            _epilogue=[
                ["Der Kuss von neulich? Die beiden sind heute wieder eingestiegen. Hand in Hand.",
                    "Du erinnerst dich an den Koffer? Drei Stationen später kam er ohne ihn zurück."],
                ["Die Lokführerin von neulich sagt, das Taxi war ihr liebstes Fluchtauto.",
                    "Wieder hinten rechts! Genau wie auf dem Foto in unserem Krimi."],
                ["Die Schwiegermutter hat angerufen. Den Schoppen will sie nächstes Mal sauer.",
                    "Das Standesamt hat sich gemeldet. Die zwei haben sich doch noch gefunden."]
            ][genre][which]
            var text: String=[
                ["Dann bleibt er am Gleis stehen und küsst sie noch mal. Abblende.","Er wirft den Koffer in den Zug. Steigt selber wieder aus."],
                ["Sie hängt den Schlüssel ans Brett. Und fährt den letzten Zug selbst.","Auf dem Foto sieht er sich selbst. Hinten rechts im Taxi."],
                ["Ein Schoppe für die Braut. Und zwei für die Schwiegermutter.","Sie kommt im Taxi. Er wartet schon im falschen Standesamt."]
            ][genre][which]
            _say(text)
        "token":
            _say("Die Filmrollen? Aus zwei Messingknöpfen. Die Jacke dazu hab ich immer noch." if which==0 else "Wenn der Abspann kam, hab ich noch mal den Saal gezählt. Einer schläft immer.")

func _choose_genre() -> void:
    var options:=["Liebesfilm","Krimi","Komödie"]
    var pick: int=(sessions-1)%3
    _say("Ich war mal Filmvorführer. Was für einen Film drehen wir zwei heute?",
        [options[pick],options[(pick+1)%3]],"genre")

func tick(dt: float) -> void:
    _age+=dt
    subtitle=maxf(.0,subtitle-dt)
    _gap=maxf(.0,_gap-dt)
    _reply_time=maxf(.0,_reply_time-dt)
    if subtitle<=.0:
        choices=[]
        saying=""
        _answer=""
    if _track.playing:
        var volume: float=-20.8 if talking() or not ride.lens.inside() else -14.9
        _track.volume_db=lerpf(_track.volume_db,volume,1.-exp(-dt*5.4))
    if _space.playing:
        var speed: float=ride.car.speed
        _space.pitch_scale=.72+speed*.036
        _space.volume_db=linear_to_db(.0001+smoothstep(.4,10.,speed)*(.022+.145*ride.glass))
    if quiet or ride.requested: return
    var car=ride.car
    var dist: float=car.travel
    if car.stalled<.4: _waited=false
    if _gap>.0: return
    if not _asked and _age>6.:
        _asked=true
        _choose_genre()
    elif not _invited and _age>21. and dist<ride.length-110.:
        _invited=true
        _say("Bei mir gibt’s den Stadtfilm zum Fahrpreis dazu. Soll ich ihn anwerfen?",["Film ab","Selber gucken"],"reel")
    elif genre>=0 and not _cut and dist>ride.length*.62 and dist<ride.length-72.:
        _cut=true
        var options: Array=[["Sie küssen sich","Er haut ab"],["Sie entkommt","Er findet ein Foto"],["Die Hochzeit","Falsche Adresse"]][genre]
        _say("„%s“. Fehlt nur noch das Ende."%_memory,options,"end")
    elif not _waited and car.stalled>5.:
        _waited=true
        if _stall==0: _say("Wenn wir schon stehen, frag ruhig.",["Was schaukelt da?","Kino vermisst?"],"token")
        else: _say(STALL[(_stall-1)%STALL.size()])
        _stall+=1
    elif _moment<_moments.size() and dist>=_moments[_moment][0]:
        while _moment+1<_moments.size() and dist>=_moments[_moment+1][0]:
            _moment+=1
        if dist<_moments[_moment][0]+116.: _say(_moments[_moment][1])
        _moment+=1

func goodbye(early: bool,lost: bool) -> void:
    _fx("door")
    _music(0)
    _space.stop()
    if lost: _say("Hier geht’s nicht weiter. Stecken wir die acht Euro wieder ein.")
    elif early: _say("So, bitteschön. Gude!")
    elif genre>=0: _say("Und Schnitt! „%s“. Gude!"%_memory)
    elif ride.origin==ride.CLUB: _say("Gute Reise. Vergiss bloß die Tasche nicht.")
    else: _say("Das rote Licht. Grüß mir die Leute im Rouge.")

func end() -> void:
    set_process(false)
    _track.stop()
    _track.stream=null
    song=0
    _space.stop()
    _noise.stop()
    _reply_time=.0
    _answer=""
    choices=[]
    saying=""
    subtitle=.0
