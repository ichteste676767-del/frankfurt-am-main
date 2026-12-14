extends RefCounted
## Speech rides the same subtitle channel as the rest of the quarter.
## Keep moving during every line. A new scene drops unplayed old lines.
var _queue: Array=[]
var _spoken: Dictionary={}
var _delay:=.0
var _ours:=""
var _words:=""

func cut(hud) -> void:
    if hud._speaker==_ours and hud._words==_words and _ours!="":
        hud._caption_left=.0
    _queue.clear()
    _delay=.0
    _ours=""
    _words=""

func line(who: String,what: String,how:="talk") -> void:
    _queue.append([who,what,how])

func once(cue: String) -> bool:
    if _spoken.has(cue): return false
    _spoken[cue]=true
    return true

func hello(replay: bool) -> void:
    if not once("arrival"): return
    line("Hedi","Achtung, Gleis zwölf. Die Ehe von Hedi und Egon endet hier.","wave")
    if replay:
        line("Hedi","Ja, schon wieder wir. Andere lassen ihre Fotos nachmachen.","laugh")

func start(replay: bool) -> void:
    if replay:
        line("Hedi","Noch mal von vorn. Aber diesmal will ich was anderes hören.","nod")
    else:
        line("Hedi","Dreißig Jahre hab ich hier die Züge ausgerufen. Die Ansage hat mir noch gefehlt.","laugh")
    line("Hedi","Wir laufen den Hochzeitszug rückwärts. Egon wartet beim Fotokasten.")
    line("Hedi","Hüpf mal! Die Dosen am Koffer spielen an jeder Ecke ’nen andern Ton.","talk2")

func road(d: float,path,sprinting: bool,drizzle: bool,played: bool) -> void:
    if not _queue.is_empty() or _delay>.0: return
    if d>path.arcade+9. and once("shops"):
        line("Hedi","Da vorne. Der mit den Blumen. Wir tun jetzt so, als wär das ’ne Überraschung.","think")
    elif d>265. and d<path.arcade and once("suit"):
        line("Hedi","Die Richterin fragt, ob wir zerrüttet sind. Ich sag, nee. Aufgebraucht.","listen")
        line("Hedi","Wie so ’ne Streifenkarte.","nod")
    elif d>207. and d<264. and once("street"):
        if sprinting:
            line("Hedi","Was rennste so? Der hat achtundzwanzig Jahre auf mich gewartet!","laugh")
        elif drizzle:
            line("Hedi","Es schifft. Wie damals. Wenigstens die Frisur will noch mit mir alt werden.")
        elif played:
            line("Hedi","Hörst du’s nachklingen? Die leeren Dosen hab ich von damals aufgehoben.")
        else:
            line("Hedi","Damals fuhr der Koffer noch Mercedes. Ich hab hinten die Dosen festgebunden.")
    elif d>path.bell-30. and d<199. and once("tram"):
        line("Hedi","Er fuhr die Sechzehn. Bin immer bis Offenbach Stadtgrenze mit, bloß um ihn zu sehen.")
        line("Hedi","Gewohnt hab ich in der Münchener Straße.","laugh")
    elif d>54. and d<99. and once("door"):
        line("Hedi","Die letzten drei Töne merk ich mir. Daraus machen wir unseren Walzer.","nod")

func reunion() -> void:
    line("Egon","Gude, Frau Blum. Die sind für dich.","nod")
    line("Hedi","Frau Seidel, bitte. Seit heut um halb elf.","talk2")
    line("Egon","Dann sind die für die Frau Seidel. Hoffentlich mag die auch Sonnenblumen.","laugh")
    line("Hedi","Ich will hier tanzen. Wo unser erstes Foto hing.","think")
    line("Egon","Im Gleis 13 warten alle. Wir haben sogar den Scheidungssekt schon kalt!","wave")

func cheers() -> void:
    line("Egon","Ins Gleis 13! Wir haben da noch was gut.","wave")
    line("Hedi","Du hast da noch was offen, Egon. Ein kleiner Unterschied.","laugh")

func pub() -> void:
    if once("bar"):
        line("Armin","Ei, die Blums! Soll ich eure Deckel schon mal trennen?","wave")
        line("Hedi","Hättste damit vor zwanzig Jahren angefangen!","laugh")

func opening(loud: bool) -> void:
    if loud:
        line("Armin","Ruhe im Speisewagen! Die beiden haben was zu feiern.","wave")
    else:
        line("Egon","Die vier Bilder von damals. Hast du die noch?","think")
        line("Hedi","Drei. Das vierte hattest du in deiner Dienstmütze.","nod")

func secret() -> void:
    line("Egon","Was klappert denn da noch in den Dosen?","think")
    line("Hedi","Unsere Ringe. Hör mal. Endlich halten die zwei den Takt.","laugh")

func last(loud: bool,leap: bool) -> void:
    if loud and leap:
        line("Armin","Wer hat denn hier mit Fahrscheinen geschmissen?","shrug")
        line("Egon","Nur Kurzstrecke, Armin. Ich zieh ja bloß zwei Häuser weiter.","laugh")
    elif loud:
        line("Egon","Wegen der Sache mit Donnerstag … Essen wir trotzdem zusammen?","think")
        line("Hedi","Klar. Um sieben. Und diesmal klingelst du.","nod")
    elif leap:
        line("Hedi","Du lachst ja auf dem Bild! Was war denn los?","laugh")
        line("Egon","Ich hab zum ersten Mal meine eigene Wohnung.","shrug")
    else:
        line("Egon","Das Bild hab ich übrigens noch. Die Mütze musste ich abgeben.","nod")
        line("Hedi","Komm. Eins noch. Für die eigene Wohnung.","laugh")

func tick(dt: float,game,hedi,egon) -> void:
    _delay=maxf(.0,_delay-dt)
    if _queue.is_empty() or _delay>.0 or game.funk.busy(): return
    # Keep a question and its reply together even when the regulars at
    # the counter have another story ready. Never cut into another voice.
    var ours: bool=game.hud._speaker==_ours and game.hud._words==_words
    if game.hud._caption_left>(.094 if ours else .0): return
    var row: Array=_queue.pop_front()
    _ours=row[0]
    _words=row[1]
    var duration:=clampf(1.23+_words.length()*.049,2.38,5.3)
    _delay=duration-.09
    game.hud.caption(_ours,_words,duration)
    var actor=hedi if _ours=="Hedi" else egon
    if _ours=="Armin":
        if game.gleis.cast and game.gleis.cast.on:
            game.gleis.cast.speak("Armin",_words,row[2],game.player.global_position)
    elif actor:
        actor.say(duration*.87,row[2])
