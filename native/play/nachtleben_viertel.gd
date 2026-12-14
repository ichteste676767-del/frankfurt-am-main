extends RefCounted
## Feste Gesichter, normale Passanten. Die Menge behält Wegfindung, Kollision,
## Gesten, Regen, Nah-/Ferndarstellung und den Abbau beim Gebietswechsel.
const Person=preload("res://street/leben_person.gd")
const Crowd=preload("res://street/leben.gd")
const Camp=preload("res://play/nachtleben_lager.gd")
const Stories=preload("res://play/nachtleben_szene.gd")
const CAMP:=Stories.Kind.CAMP
const SHIFT:=Stories.Kind.SHIFT
const LIGHT:=Stories.Kind.LIGHT
const KIOSK:=Stories.Kind.KIOSK
const FLIRT:=Stories.Kind.FLIRT
# In Metern vor den vermessenen Fassaden. Letzte Spalte: Platz für einen Gast.
const PLACES:=[
    ["Mira",34,"buero",SHIFT,Vector2(-525.53,-160.48),.41,true],
    ["Wolle",54,"brille",CAMP,Vector2(-539.22,-154.81),.41,false],
    ["Nico",32,"leder",LIGHT,Vector2(-519.88,-163.2),.41,false],
    ["Vali",37,"pulli",SHIFT,Vector2(-584.46,-130.47),2.01,false],
    ["Elli",41,"tuch",SHIFT,Vector2(-651.64,-102.56),2.52,true],
    ["Dieter",63,"rentner",CAMP,Vector2(-669.,-63.),-2.61,false],
    ["Sina",31,"gruen",SHIFT,Vector2(-699.,-46.),-2.61,false],
    ["Matze",29,"hoodie",LIGHT,Vector2(-721.,-13.),-.43,false],
    ["Doro",39,"buero",SHIFT,Vector2(-806.,15.),-2.88,true],
    ["Karin",66,"oma",CAMP,Vector2(-837.,125.),2.28,false],
    ["Sascha",38,"fan",LIGHT,Vector2(-824.,114.),-.85,false],
    ["Olli",49,"bau",CAMP,Vector2(-750.,-190.),.5,false],
    ["Rico",35,"leder",LIGHT,Vector2(-689.,72.),-2.75,false],
    ["Hakan",44,"bau",KIOSK,Vector2(-510.66,-167.42),.41,false],
    ["Livia",29,"studentin",FLIRT,Vector2(-533.,-157.42),.41,false],
    ["Rana",33,"jogger",FLIRT,Vector2(-662.651,-86.166),.52,false],
    ["Nela",36,"pulli",FLIRT,Vector2(-838.299,100.34),-2.56,false]
]
const TOP:=[Vector3(.51,.55,.44),Vector3(1.48,.21,.38),Vector3(1.29,.34,.16),Vector3(.32,.68,.77)]
const IDLE:=[["sit","sit2"],["hands_hips","text","arms_crossed","phone","think"],["stand","think","arms_crossed"],["stand","think","arms_crossed"],["hands_hips","dance","text","dance2"]]
const SIGNS:=["FÜR EIN BETT\nDANKE","HAB HUNGER\nKEIN BIER","KEIN ZUHAUSE\nDANKE","1 € HILFT\nDANKE"]
const CALLS:=[
    ["Ei, pass auf den Becher auf. Das ist mein Abendessen.","Die Bahnhofsmission macht auch irgendwann zu.","Am Gleis ziehste dir den Arsch ab. Hier geht’s."],
    ["Suchst du ’n Zimmer oder bloß die S-Bahn?","Schätzche, ich steh hier beruflich.","Nicht ausm Auto glotzen. Steig aus und frag mich."],
    ["Haste ma Feuer? Dauert auch nur ’ne Sekunde.","Ey, du da! Hast du mal kurz zwei Hände frei?","Warte mal, ich glaub, du hast was verloren."],
    ["Frischer Kaffee! Die Maschine läuft länger als die S-Bahn.","Ei, ein Fünfer aufs nächste Kennzeichen?","Pfand neben die Kiste, bitte. Ich hab frisch gewischt."]
]

class StreetPlace:
    var title: String
    var age: int
    var model: String
    var kind: int
    var at: Vector2
    var base: Vector2
    var yaw: float
    var pair: bool
    var lead: Person
    var client: Person
    var camp: Camp
    var pose:=""
    var cooldown:=.0
    var idle:=.0
    var voice:=.0
    var called:=-100.
    var scene:=.0
    var reply:=false
    var quiet_until:=.0
    var donation:=false
    var hot:=false
    var robbed:=0
    var talked:=false
    var refused:=false
    var regular:=false
    var index: int
    var bed:=0
    func _init(row: Array,id: int) -> void:
        title=row[0]
        age=row[1]
        model=row[2]
        kind=row[3]
        at=row[4]
        base=at
        yaw=row[5]
        pair=row[6]
        index=id
        bed=maxi(0,[1,5,9,11].find(id))

var game
var streets: Array[StreetPlace]=[]
var focus: StreetPlace
var story:=Stories.new()
var kiez:=preload("res://play/nachtleben_kiez.gd").new()
var _scan:=.0
var _voices:=.0
var _caption:=""
var _rng:=RandomNumberGenerator.new()
var _in_area:=false

func setup(app) -> void:
    game=app
    if app.manual:
        _rng.seed=1969
    else:
        _rng.randomize()
    for i in PLACES.size():
        streets.append(StreetPlace.new(PLACES[i],i))
    story.setup(app,_rng)
    kiez.setup(app)
    game.departing.connect(leave)

static func available(p) -> bool:
    return is_instance_valid(p) and not p.is_queued_for_deletion() and not p.eliminated and not p.down and p.flee_time<=.0

func _owned(c: StreetPlace) -> bool:
    return available(c.lead) and c.lead._event_time>30. and c.lead._event==c.pose

func _client(c: StreetPlace) -> bool:
    return available(c.client) and c.client._event_time>30. and c.client._event in ["angry","talk2","arms_crossed"]

func leave() -> void:
    clear_call()
    story.stop()
    story.kiosk.put_away()
    kiez.leave()
    focus=null
    _scan=.0
    _in_area=false
    for c in streets:
        _drop(c)

func _drop(c: StreetPlace) -> void:
    if c==story.current:
        story.stop()
    if c==focus:
        focus=null
    if is_instance_valid(c.camp):
        c.camp.queue_free()
    c.camp=null
    # Never take an actor away from an outside reaction, a fall or a chase.
    if _client(c):
        game.leben._remove(c.client)
    if _owned(c):
        game.leben._remove(c.lead)
    c.lead=null
    c.client=null
    c.scene=.0

func _cast(c: StreetPlace,at: Vector2,model: String,yaw: float) -> Person:
    var crowd: Crowd=game.leben
    var actor:=crowd._resident(at,model)
    if actor._bag:
        actor._bag.queue_free()
        actor._bag=null
    actor.facing=Vector2(sin(yaw),cos(yaw))
    actor.rotation.y=yaw
    if c.kind==FLIRT:
        var hue: Vector3={"Livia":Vector3(1.48,.13,.42),"Rana":Vector3(.28,1.04,1.16),"Nela":Vector3(1.32,.56,.14)}[c.title]
        actor.dress(hue,Vector3(.24,.18,.27))
    else:
        actor.dress(TOP[c.kind] if model==c.model else Vector3(.56,.64,.78),Vector3(.37,.35,.42))
    actor.detail(actor.quality,true,actor.distance<10.5)
    return actor

func _spot(c: StreetPlace) -> Vector2:
    # A walker may already be standing at the surveyed location. Shift along
    # the same frontage without placing a second body inside the first one.
    var crowd: Crowd=game.leben
    var right:=Vector2(cos(c.yaw),-sin(c.yaw))
    for step: float in [.0,1.15,-1.15,2.25,-2.25]:
        var at:=c.base+right*step
        var cell:=crowd.ways.cell(at)
        if (cell&63)<7 or (cell&192)!=0 or not crowd.ways.clear(c.base,at,5,false):
            continue
        if at.distance_to(crowd._centre)<.86 or not crowd._space(at,null,.82):
            continue
        if c.kind==CAMP and not crowd.ways.clear(at,at+Vector2(-1.5,-.4).rotated(-c.yaw),4,false):
            continue
        return at
    return Vector2.INF

func _spawn(c: StreetPlace) -> void:
    var crowd: Crowd=game.leben
    var spot:=_spot(c)
    if not spot.is_finite():
        return
    c.at=spot
    c.lead=_cast(c,c.at,c.model,c.yaw)
    preload("res://play/nachtleben_stil.gd").attach(c.lead.avatar,c.title)
    c.pose=IDLE[c.kind][0]
    c.lead.react(c.pose,3600.)
    c.lead.initial_pose()
    c.idle=_rng.randf_range(3.,7.)
    if c.kind==CAMP:
        c.camp=Camp.new()
        crowd.add_child(c.camp)
        c.camp.position=c.lead.position
        c.camp.rotation.y=c.yaw
        c.camp.arrange(SIGNS[c.bed],c.bed%2==1)
        c.camp.money.visible=c.robbed==0
        c.camp.coffee.visible=c.hot
    if c.pair and c.quiet_until<=game.elapsed:
        var beside:=c.at+Vector2(-.97,.78).rotated(-c.yaw)
        if beside.distance_to(crowd._centre)>.8 and crowd._space(beside,null,.79) and crowd.ways.clear(c.at,beside,5,false):
            var dir:=c.at-beside
            c.client=_cast(c,beside,"banker",atan2(dir.x,dir.y))
            c.client.react("talk2",3600.,c.lead.global_position)
            c.client.initial_pose()
            c.lead._towards=beside
            c.lead.facing=-dir.normalized()
            c.lead.rotation.y=atan2(-dir.x,-dir.y)
    crowd._refresh=.0

func _populate(at: Vector2) -> void:
    var hour: float=game.city.weather.hours
    var night:=hour>=18. or hour<5.
    var born:=0
    for c in streets:
        var distance:=c.at.distance_to(at)
        if distance>48. or (c.kind in [SHIFT,FLIRT] and not night and c!=story.current):
            if is_instance_valid(c.lead) or is_instance_valid(c.camp):
                _drop(c)
            continue
        if not is_instance_valid(c.lead) or c.lead.is_queued_for_deletion():
            if c==story.current or is_instance_valid(c.camp) or is_instance_valid(c.client):
                _drop(c)
            if distance<40. and distance>.87 and game.elapsed>=c.cooldown and born<2:
                _spawn(c)
                born+=1

func clear_call() -> void:
    if _caption!="" and game.hud._words==_caption:
        game.hud.caption("","",.0)
    _caption=""

func _call(c: StreetPlace,actor: Person,words: String) -> void:
    _caption=words
    game.hud.caption(c.title if actor==c.lead else "Typ im Anzug",words,3.)
    if actor==c.client:
        actor.react("talk2",3600.,c.lead.global_position)
    actor.avatar.speak=.65
    c.voice=2.3
    c.called=game.elapsed
    _voices=6.

func _idle(c: StreetPlace,dt: float,dist: float,chat: bool) -> void:
    c.voice-=dt
    c.idle-=dt
    if c.voice<=.0:
        c.lead.avatar.speak=.0
        if _client(c):
            c.client.avatar.speak=.0
            if c.client._event=="talk2":
                c.client.react("arms_crossed",3600.,c.lead.global_position)
    if c.idle<=.0:
        c.lead.avatar.smile=.0
        var choices: Array=IDLE[c.kind]
        c.pose=choices[_rng.randi_range(0,choices.size()-1)]
        if _client(c):
            c.pose="angry" if c.reply else "hands_hips"
            c.client.react("arms_crossed" if c.reply or c.voice<=.0 else "talk2",3600.,c.lead.global_position)
        c.lead.react(c.pose,3600.)
        c.idle=_rng.randf_range(4.,8.)
    var watching:=dist<3.6 and c.kind!=CAMP
    if c.kind!=CAMP:
        c.lead._towards=Vector2(game.player.global_position.x,game.player.global_position.z) if watching else (c.client.pos if _client(c) else c.at+Vector2(sin(c.yaw),cos(c.yaw)))
    if _client(c) and c.scene>0.:
        c.scene-=dt
        if not c.reply and c.scene<=14.:
            c.reply=true
            c.client.avatar.speak=.0
            if chat and dist<9. and not game.funk.busy() and game.hud._caption_left<=.0:
                _call(c,c.lead,"Ich hab Nein gesagt. Nimm die Finger weg!")
        if c.scene<=.0:
            c.client.release()
            c.client=null
            c.quiet_until=game.elapsed+140.
            if chat and dist<9. and not game.funk.busy() and game.hud._caption_left<=.0:
                _call(c,c.lead,"Na also. Geht doch. Und jetzt ab in dein Taxi.")
        return
    if _client(c):
        # The argument proceeds even when the radio owns the subtitle channel.
        if dist<8. and _clear(c.lead):
            c.scene=18.
            c.reply=false
            if chat and _voices<=.0 and game.hud._caption_left<=.0 and not game.funk.busy():
                _call(c,c.client,"Ich hab dich doch bezahlt! Jetzt stell dich nicht so an.")
        return
    if not chat or dist>7.5 or _voices>0. or game.elapsed-c.called<65. or game.funk.busy() or game.hud._caption_left>0.:
        return
    if not _clear(c.lead):
        return
    if c.kind==FLIRT:
        if c.refused or c.regular or story.has_bad_reputation:
            return
        c.pose="wave"
        c.lead.react(c.pose,3600.,game.player.global_position)
        c.lead.avatar.smile=.47
        c.idle=2.9
        _call(c,c.lead,story.flirt.PEOPLE[c.title].call)
        return
    var lines: Array=CALLS[c.kind]
    var line: String=lines[_rng.randi_range(0,lines.size()-1)]
    if c.robbed:
        line="Du hast echt die paar Kröten aus meinem Becher geklaut."
    elif c.donation:
        line="Gude! Pass auf die Leut auf, die nach Feuer fragen."
    elif c.refused:
        return
    _call(c,c.lead,line)

func _clear(actor: Person) -> bool:
    var eye: Vector3=game.player.global_position+Vector3.UP*1.52
    var ray:=PhysicsRayQueryParameters3D.create(eye,actor.global_position+Vector3.UP*1.27,1)
    return game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _can() -> bool:
    return game.screen=="play" and game.player.state=="foot" and not game.fahren.active and not game.club.in_club \
        and not game.lens_scope.engaged and not game.sprueche.active and not game.hide_hud \
        and not is_instance_valid(game.encounter.speaking) and game.ordnung.level()==0

func _target(c: StreetPlace) -> float:
    var delta: Vector3=c.lead.global_position-game.player.global_position
    var d:=delta.length()
    if d>3.5 or absf(delta.y)>.86:
        return INF
    var ahead:=Vector3(sin(game.camera.yaw),.0,cos(game.camera.yaw))
    var facing:=ahead.dot(delta.normalized())
    if facing<.51 or not _clear(c.lead):
        return INF
    return d+(1.-facing)*2.5

func tick(dt: float,poker: bool) -> void:
    if game.screen!="play":
        return
    var p: Vector3=game.player.global_position
    var at:=Vector2(p.x,p.z)
    if at.x< -954. or at.x> -342. or at.y< -310. or at.y>260. or absf(p.y)>8.:
        if _in_area:
            leave()
        return
    _in_area=true
    _scan-=dt
    _voices-=dt
    if _scan<=.0:
        _scan=.26
        _populate(at)
    var free:=not poker and _can()
    story.kiosk.drink(dt)
    story.tick(dt,free)
    focus=null
    var best:=INF
    for c in streets:
        if not is_instance_valid(c.lead):
            continue
        if not _owned(c):
            c.cooldown=maxf(c.cooldown,game.elapsed+95.)
            _drop(c)
            continue
        if c==story.current:
            continue
        _idle(c,dt,c.at.distance_to(at),free and not story.active and not kiez.active)
        if free and not story.active and not kiez.joined:
            var rank:=_target(c)
            if rank<best:
                best=rank
                focus=c
    kiez.tick(dt,free and not story.active,focus!=null)
    if (story.active or kiez.joined) and is_instance_valid(game.encounter.near):
        game.encounter.near=null
        if game.prompt in ["Grüßen","Nach dem Weg fragen"]:
            game.prompt=""

func key(k: Key) -> bool:
    if story.active:
        return story.key(k,_can())
    if kiez.key(k,_can()):
        return true
    if k!=KEY_7 or not focus or not _can() or not _owned(focus) or not is_finite(_target(focus)):
        return false
    clear_call()
    story.open(focus,_client(focus))
    focus=null
    return true

func draw(d) -> bool:
    if story.active:
        story.draw(d)
        return true
    if kiez.draw(d):
        return true
    if not focus or not _owned(focus):
        return false
    var title:=focus.title+" ansprechen"
    if focus.kind==KIOSK:
        title="Hakan am Kiosk"
    if _client(focus):
        title="Dazwischengehen"
    var at:=Vector2((d.size.x-d.width(title,16,true)-34.)*.5,d.size.y*.672).round()
    d.draw_rect(Rect2(at-Vector2(12.,24.),Vector2(d.width(title,16,true)+58.,36.)),d.INK)
    d._key("7",at,d.AMBER)
    d.words(title,at+Vector2(34.,.0),16,d.LIGHT,true)
    return true
