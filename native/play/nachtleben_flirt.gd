extends RefCounted
## Die drei haben selbst Feierabend. Ein Tanz, ein Korb oder eine Verabredung.
## Beide Figuren bleiben am tatsächlichen Ort und benutzen eigene Aufnahmen.
signal invite(who,first_name: String)
const PEOPLE:={
    "Livia": {
        "call":"Hey, du mit dem geilen Grinsen! Komm mal her.",
        "hello":"Ich hab dich zweimal angeguckt. Beim dritten Mal mach ich mich zum Affen.",
        "quip":"Du hast mitgezählt?",
        "answer":"Dreimal. Ich wollte wissen, wie lange du brauchst.",
        "direct":"Noch nicht. Aber wenn du dich so bewegst, wie du guckst …",
        "cue":"Hörst du den Bass durch die Tür? Jetzt lass mal die Hüfte los!",
        "bold":true,"clip":"dance2","speed":1.04,
        "win":"Scheiße, du bist heiß. Komm mit rein, bevor ich dich hier schon abknutsche.",
        "bar":"Da ist ja der Hüftschwung, den ich bestellt hab. Komm her."
    },
    "Rana": {
        "call":"Du, ich hab gerade mein Date versetzt. Bleib mal kurz hier.",
        "hello":"Mein Blind Date nennt sich Alpha. Ich sitz lieber mit dir am Bordstein.",
        "quip":"Ich bin eher Beta.",
        "answer":"Halt die Klappe, jetzt find ich dich auch noch süß.",
        "direct":"Langsam, Tiger. Einen Tanz kriegste. Dann guck ich mal.",
        "cue":"Komm, langsam. Ich will dir dabei noch in die Augen gucken.",
        "bold":false,"clip":"dance","speed":.81,
        "win":"Ich will dich küssen. Aber vorher will ich wissen, wie du heißt. Rouge?",
        "bar":"Ich hab ihm abgesagt. Jetzt hast du meine volle Aufmerksamkeit."
    },
    "Nela": {
        "call":"Die letzte Bahn ist durch. Komm, wir machen noch ’ne dumme Idee.",
        "hello":"Um sechs geht mein Zug. Und gerade überleg ich, den auch zu verpassen.",
        "quip":"Soll ich dich wach halten?",
        "answer":"Du könntest mich schon mal aus dem Takt bringen.",
        "direct":"Hab ich Bahnhof gesagt oder Stundenhotel? Das war’s.",
        "cue":"Nicht so brav. Zeig mir den Move, den du morgen abstreitest!",
        "bold":true,"clip":"dance","speed":1.14,
        "win":"Die nächste Bahn fährt auch ohne mich. Im Rouge ist’s wärmer.",
        "bar":"Ich hab das Ticket umgebucht. Hoffentlich warst du die zwölf Euro wert."
    }
}
var _moving:=false
var _stamp:=.0
var _clip:=""
var _teased:=false
var _step:=0
var _matched:=false

func open(scene) -> void:
    var c=scene.current
    var style: Dictionary=PEOPLE[c.title]
    _teased=false
    _step=0
    if c.refused:
        scene._end("Ich hab dir schon gesagt, dass es nicht passt.","arms_crossed")
    elif c.regular:
        scene._end("Ah, mein Tanzpartner! Ich bin heute mit den Mädels hier.","wave")
    elif scene.has_bad_reputation:
        scene._end("Ich hab mitgekriegt, was du hier abziehst. Lass mal.","angry")
    else:
        scene._say(scene.MEET,style.hello,["Tanz mit mir.",style.quip,"Ich will mit dir ins Bett."],"hands_hips")
        c.lead.avatar.smile=.57

func _dance(scene,style: Dictionary,clip: String,speed: float) -> void:
    var player=scene.game.player
    if not _moving and player.social_lock>.0:
        scene.game.hud.notice("Einen Moment noch.",1.1)
        return
    _moving=true
    _step+=1
    var lead=scene.current.lead
    if _step==1:
        scene._say(scene.DANCE,style.cue,["Aufdrehen","Langsam tanzen"],style.clip)
        scene._time=8.5
        scene._lock=.7
        lead.avatar.rate=style.speed
    else:
        scene._say(scene.DANCE,"",[],clip if _matched else style.clip)
        scene._time=3.45
        scene._talk=.0
        lead.avatar.rate=speed if _matched else style.speed
    lead.avatar.smile=.64 if _step==1 or _matched else .05
    _clip=clip
    player.play_event(clip,scene._time+.2,.32)
    _stamp=player.avatar._fade_start
    player.avatar.rate=speed
    player.avatar.smile=.46
    player.avatar.attention=lead.global_position+Vector3.UP*1.52

func _owns(player) -> bool:
    return player.avatar.clip==_clip and player.avatar._fade_start==_stamp

func release(player) -> void:
    if not _moving:
        return
    _moving=false
    player.avatar.attention=Vector3.INF
    player.avatar.smile=.0
    if _owns(player):
        player.social_lock=.0
        player.avatar.play("stand",.29)

func tick(scene,dt: float) -> void:
    var player=scene.game.player
    if not _moving or not _owns(player):
        scene.stop()
        return
    var lead=scene.current.lead
    var offset: Vector3=lead.global_position-player.global_position
    player.turn_to(atan2(offset.x,offset.z),dt,5.6)
    if scene._talk<=.0:
        lead.avatar.speak=.0
    if scene._time>.0:
        return
    release(player)
    if _step==1:
        scene._end("Komm, du bist noch zu nüchtern für den Scheiß.","laugh")
    elif _matched:
        var style: Dictionary=PEOPLE[scene.current.title]
        scene._say(scene.DATE,style.win,["Treffen im Rouge","Heute nicht"],"laugh")
    else:
        scene._end("Alter, wir tanzen ja auf zwei komplett verschiedenen Hochzeiten!","laugh")

func choose(scene,k: Key) -> void:
    var c=scene.current
    var style: Dictionary=PEOPLE[c.title]
    if scene.state==scene.DATE:
        if k==KEY_2:
            scene._end("Dann war das unser Song. Mach’s gut.","wave")
            return
        var actor=c.lead
        c.regular=true
        c.cooldown=scene.game.elapsed+360.
        scene.stop()
        invite.emit(actor,c.title)
        _off_to_bar(scene.game,actor)
        c.lead=null
        return
    if scene.state==scene.DANCE:
        if _step!=1 or not _owns(scene.game.player):
            return
        var fast:=k==KEY_1
        _matched=fast==style.bold
        _dance(scene,style,"dance2" if fast else "dance",1.17 if fast else .82)
        return
    if k==KEY_2 and not _teased:
        _teased=true
        scene._say(scene.MEET,style.answer,["Tanz mit mir.","Nur ein Spruch."],"laugh")
    elif k==KEY_2:
        scene._end("Schade. Der war echt gut.", "wave")
    elif k==KEY_3:
        if c.title=="Nela":
            c.refused=true
            scene._end(style.direct,"angry")
        else:
            _teased=true
            scene._say(scene.MEET,style.direct,["Tanz mit mir.","Nur ein Spruch."],"shrug")
    else:
        _dance(scene,style,"dance2" if style.clip=="dance" else "dance",style.speed)

func _off_to_bar(game,actor) -> void:
    # Die Straßen-KI übernimmt ihren Weg. Ist bereits alles belegt, findet
    # sie wie alle anderen einen eigenen freien Stopp statt stehenzubleiben.
    actor.release()
    actor.next_meet=36.
    actor.set_walk("confident",1.04)
    var best:=INF
    var dest
    for place in game.leben.ways.stops:
        if place.title!="Cabaret Rouge" or place.owner!=0:
            continue
        var distance: float=place.at.distance_squared_to(Vector2(-528.07,-157.11))
        if distance<best and place.at.distance_squared_to(actor.pos)>2.25:
            best=distance
            dest=place
    if not dest:
        return
    var route: PackedVector2Array=game.leben.ways.route(actor.pos,dest,.0)
    if route.is_empty():
        return
    dest.owner=actor.uid
    actor.target=dest
    actor.route=route
    actor.cursor=0
    actor.progress=actor.pos
    actor.goal=dest.title
