extends RefCounted
## Short conversations on foot. No extra input map, UI or save state.
## The second E is a response. Ordinary walk-away always ends the scene.
const Guest=preload("res://hbf/pendler/gast.gd")
const SMALL=[
    ["Zur Kaiserstraße? Mittlere Tür, dann übers Gleis von der Tram.","Die hohen Häuser siehst du schon von hier aus."],
    ["Ich bin das erste Mal hier. Die Halle ist ja riesig!","Wenn man immer nur umsteigt, sieht man die Stadt nie."],
    ["Hörst du das? Kofferrollen auf Stein. Für mich klingt so Urlaub.","Mein Zug fährt erst in einer Stunde. Ich lauf noch zum Main."],
    ["Drei Minuten für den Anschluss. Wünsch mir Glück!","Wenn ich den verpasse, probier ich wenigstens den Kaffee."],
    ["Früher hatte ich den ganzen Fahrplan im Kopf.","Heute such ich schon fünf Minuten nach meiner Brille."],
    ["Hier riecht’s bis zum Bahnsteig nach Brezeln.","Die Backstube ist links, wenn du reinkommst. Oder war’s rechts?"],
    ["Von ganz hinten am Bahnsteig siehst du alle Bögen auf einmal.","Am liebsten mag ich das Licht kurz vor Sonnenuntergang."],
    ["Ich treff hier jemanden. Wir hätten wohl eine Uhr ausmachen sollen.","Hier hängen mindestens drei, die alle gleich aussehen."],
    ["Gleis zwölf? In der Mitte durch und immer geradeaus.","Der Mainstern hält da. Der kommt aus Hamburg."],
    ["Gude! Bist du auch auf dem Heimweg?","Nach dem ganzen Tag freu ich mich sogar auf die volle Straßenbahn."]
]
var target: Guest
var speaker: Guest
var prompt:=""
var cooldown:=.0
var remaining:=.0
var answer:=false
var helped:=false
var photo:=false

func reset() -> void:
    if is_instance_valid(speaker):
        speaker.listen=.0
    target=null
    speaker=null
    cooldown=.0
    remaining=.0
    answer=false
    prompt=""

func _eligible(p: Guest,player: Vector2) -> bool:
    if p.in_coach or p.exiting or p.hug>.0 or p.seat or p.moving_fast() or p.task in ["group","proof"]:
        return false
    if not p.task.is_empty() and p.task in ["photo","call","order","text","hello","meet"] and p!=speaker:
        return false
    if absf(p.pos.x)<3.05 or p.pos.distance_squared_to(player)>4.78:
        return false
    if p.pos.x< -73. and (player.y>1.82 and p.pos.y<1.6 or absf(player.y-p.pos.y)>1.86):
        return false
    if absf(p.pos.x+86.)<1.65 or absf(p.pos.x+99.)<1.65:
        return false
    if p.role in ["mara","jule"] and p.partner.pos.distance_squared_to(p.pos)<7.8:
        return false
    return true

func scan(host: Node,dt: float,player: Vector2,view: Vector2) -> void:
    target=null
    prompt=""
    cooldown=maxf(.0,cooldown-dt)
    remaining=maxf(.0,remaining-dt)
    if speaker and (remaining<=.0 or speaker.pos.distance_squared_to(player)>8.41):
        reset()
    var game=host.game
    if not game or not ("prompt" in game and "hud" in game and game.hud):
        return
    if player.x>=-.35 or game.prompt!="" or host.walk.velocity.length_squared()>7.6:
        return
    if "player" in game and game.player and game.player.state!="foot":
        return
    if "hbf" in game and game.hbf and "ride" in game.hbf and game.hbf.ride and game.hbf.ride.active:
        return
    var best:=.0
    for p: Guest in host.people:
        var delta:=p.pos-player
        if delta.length_squared()>4.78 or p!=speaker and speaker or not _eligible(p,player):
            continue
        var interest:=view.dot(delta.normalized())
        if interest<.53 and p!=speaker:
            continue
        var score:=interest+.72-.29*delta.length()
        if score>best:
            best=score
            target=p
    if not target or cooldown>.0:
        return
    if target==speaker and answer:
        if speaker.role=="erwin" and speaker.task=="map" and not helped:
            prompt="Den Weg zum Gleis zeigen"
        elif speaker.role=="kim":
            prompt="Nach dem besten Fotoplatz fragen"
        elif speaker.role=="mara":
            prompt="Nach dem Strauß fragen"
        else:
            prompt="Nachfragen"
    elif speaker or target.greeting>.0:
        return
    else:
        prompt=target.first_name+" ansprechen"
    game.prompt=prompt

func _words(p: Guest,second: bool,wet: bool,day: bool) -> String:
    match p.role:
        "erwin":
            if p.task=="map" and not helped:
                if second:
                    helped=true
                    preload("res://hbf/pendler/fahrplan.gd").guide_couple(p,p.partner)
                    p.stay=minf(p.stay,3.42)
                    p.partner.stay=p.stay
                    return "Immer geradeaus? Ruth, pack die Karte ein. Da hängt ja die Zwölf!"
                return "Entschuldigung, wir suchen Gleis zwölf. Die Karte hört am Eingang auf."
            return "Da drüben ist es schon. Vielen Dank!" if helped else "Die Ruth kennt jeden Wanderweg. Hier drin sind wir beide verloren."
        "ruth":
            return "Da ist er eben ein bisschen altmodisch." if second else "Mein Erwin fragt nie nach dem Weg. Auch wenn die Karte von 1978 ist."
        "mara":
            if second:
                return "Sonnenblumen. Die hat sie früher immer auf dem Balkon gezogen."
            return "Meine Schwester kommt aus Hamburg. Acht Monate hab ich sie nicht gesehen." if p.task=="flowers" else "Wir wollten uns nur kurz sehen. Jetzt bleibt sie das ganze Wochenende!"
        "jule":
            return "Damals sind wir bis zum Eisernen Steg um die Wette gerannt." if second else "Zum ersten Mal seit dem Frühjahr wieder in Frankfurt. Sogar das Hallendach hab ich vermisst."
        "kim":
            if second:
                photo=true
                return "Hinter dem Prellbock, ein Stück nach rechts. Dann hast du die ganze Zugspitze drauf."
            return "Ich fotografier hier seit Jahren. Aber der Mainstern fehlt mir noch." if not photo else "Den Bogen vom Hallendach würd ich oben mit aufs Bild nehmen."
        "luis":
            return "In der Backstube. Und diesmal hab ich endlich dran gedacht, den Deckel festzudrücken." if second else "Viermal die Woche derselbe Zug. Und jedes Mal ist der Kaffee noch zu heiß."
        "amir":
            return "Auf der anderen Seite vom Main. Meine erste eigene Nummer." if second else "Die Gitarre ist gestimmt. Nur meine Knie zittern noch ein bisschen."
        "mai":
            return "Jetzt spielt er auf seiner ersten richtigen Bühne." if second else "Amir und ich haben hier vorm Bahnhof angefangen. Ein Hut und zwei Akkorde."
    if wet and not second and p.pos.x> -14.:
        return "Ist der Schauer schon durch? Ich hab meinen Schirm in der Bahn liegen lassen."
    if not day and p.spoke==0 and p.pos.x< -74. and not second:
        return "Die Fenster vom Zug spiegeln jetzt die ganze Halle. Schau mal von der Seite."
    var slot:=int((p.uid+p.spoke*3)%SMALL.size())
    return SMALL[slot][int(second)]

func use(host: Node) -> bool:
    if not target or prompt=="" or not host.game or host.game.prompt!=prompt:
        return false
    var p:=target
    if not _eligible(p,host.walk.player):
        return false
    var second:=speaker==p and answer
    speaker=p
    var line:=_words(p,second,host.wet>.21,host.sun>.52)
    var length:=clampf(1.48+line.length()*.041,3.27,5.86)
    host.game.hud.caption(p.first_name,line,length)
    answer=not second
    remaining=length+(.92 if answer else .0)
    p.listen=remaining
    p.greeting=remaining+2.6
    cooldown=1.13
    if second:
        p.spoke+=1
    prompt=""
    return true
