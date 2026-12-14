extends Node3D
const Human=preload("res://humans/human.gd")
const Crowd=preload("res://street/leben.gd")
const GOODS:={
    "kranz":[["Laugenbrezel",130],["Kaffee",250],["Körnerbrötchen",95],["Frankfurter Kranz",490],["Cappuccino",340],["Römerlaib",490]],
    "mainkauf":[["Apfelschorle",240],["Tafelwasser",180],["Belegtes Brötchen",390],["Apfel",80],["Bauernbrot",490],["Blütenhonig",650]]
}
const HOSTS={"kranz":["gruen","Mara"],"mainkauf":["pulli","Deniz"]}
const SMALLTALK=[
    ["Und du meinst, die Bahn kriegen wir noch?","Wenn du deinen Kaffee langsam mal austrinkst."],
    ["Willst du noch ein Stück?","Ich hab hinten schon zwei eingepackt."],
    ["Warst du am Wochenende am Main?","Ja. Mit dem Rad bis nach Höchst."],
    ["Das hier ist mein Lieblingsplatz.","Solange die Sonne noch um die Ecke kommt."],
    ["Was machen wir heute Abend?","Erst mal über den Steg, dann schauen wir weiter."],
    ["Die kommen gleich von der Zeil rüber.","Ich hol noch zwei Stühle."],
    ["Ist das die ganze Zeit dein Handy?","Nee, meins liegt zu Hause auf dem Tisch."],
    ["Was war denn jetzt mit der Wohnung?","Wir gucken uns die morgen an."],
    ["Das war doch hier früher ein Buchladen.","Auf der anderen Seite. Gleich am Eck."],
    ["Du hast noch Puderzucker auf der Nase.","Na, jetzt sagst du das."],
    ["Bis wann musst du wieder im Büro sein?","Viertel nach. Eine Runde schaffen wir noch."]
]
signal purchase(shop: String,item: String,price: int)
signal drawer(open: bool)
var game
var hosts: Array=[]
var visible_actors: Array=[]
var guests: Array=[]
var chairs: Array=[]
var nearby:={}
var active:={}
var order: Array=[]
var index:=0
var history: Array=[]
var _time:=.0
var _seated:={}
var _chair_clock:=.0
var _exiting:=false
var _seat_motion:=preload("res://play/sitzgang.gd").new()
var _last_chat:=-100.
var _shortage:=.0
var _shop_time:=.0
var _shop_origin:=Transform3D.IDENTITY
var _shop_fov:=53.
var _cursor:=-1
var _prompt:=""
var _last_position:=Vector3.INF
var _cooldown:=.0
var _prior:={}

func setup(game_node) -> void:
    game=game_node
    var street=game.city.sectors.get("laden")
    if street:
        for place in street.services:
            var h:=Human.new()
            add_child(h)
            var key: String=HOSTS[place.id][0]
            h.setup(key,3,1.079 if place.id=="kranz" else 3.45)
            h.position=place.clerk
            h.rotation.y=atan2(place.facing.x,place.facing.z)
            h.variation(Vector3(.812,.903,.964) if place.id=="kranz" else Vector3(.322,.531,.57),Vector3(.58,.65,.76))
            h.play("stand",.0,.875)
            place["human"]=h
            place["cooldown"]=.0
            place["talk"]=.0
            place["name"]=HOSTS[place.id][1]
            hosts.append(place)
    var market=game.city.sectors.get("markt")
    if market:
        add_places(market.data.seats,market.data.social)
    var station=game.city.sectors.get("platz")
    if station:
        add_places(station.data.seats,station.data.social)
    if game.city.sectors.has("strasse"):
        var street_seats: Array=JSON.parse_string(FileAccess.get_file_as_string("res://content/strasse/sitze.json"))
        add_places(street_seats,[])
    game.departing.connect(leave)

func add_places(seats: Array,groups: Array) -> void:
    var occupied: PackedVector2Array=[]
    for group in groups:
        for actor in group.people:
            occupied.append(Vector2(actor.x,actor.z))
    for s in seats:
        var taken:=false
        for offset in occupied:
            if offset.distance_squared_to(Vector2(s.x,s.z))<.55*.55:
                taken=true
                break
        if taken:
            continue
        chairs.append({"type":"seat","point":Vector3(s.x,s.get("y",.002),s.z),"yaw":s.yaw,"seat":s.seat,"bench":s.type=="bank"})
    for g in groups:
        var pair: Array=[]
        for p in g.people:
            var h:=Human.new()
            add_child(h)
            var id: String=Crowd.SEATED.get(p.name,p.name)
            var j:=guests.size()*2+pair.size()
            h.setup(id,3,fposmod(.41+j*1.738,6.21))
            h.position=Vector3(p.x,p.get("y",.003),p.z)
            h.rotation.y=p.yaw
            var hue:=Vector3(.872,.812,.774) if j%2==0 else Vector3(.676,.734,.88)
            h.variation(hue*(.98+.29*sin(j*2.7)),Vector3(.771,.857,.937))
            var clip:="sit2" if (j*7)%5<2 else "sit"
            if p.mode=="vendor":
                clip="stand"
            elif p.mode=="chat":
                clip="listen" if j%2==1 else "arms_crossed"
            h.play(clip,.0,.837+.107*cos(.994*j),true)
            h.elapsed=fposmod(j*23.49,h.duration())
            pair.append(h)
        guests.append({"actors":pair,"point":Vector3(g.x,.0,g.z),"index":guests.size(),"last":-1,"topic":g.get("topic","cafe")})

func leave() -> void:
    if active:
        _restore_camera()
    if _seated:
        game.player.collider.disabled=false
        game.player.avatar.position=Vector3.ZERO
        game.player.avatar.look_yaw=.0
        game.player.state="foot"
        _seated={}
    _exiting=false
    _chair_clock=.0
    nearby={}
    active={}
    _last_position=Vector3.INF
    _cooldown=.0
    _prior={}

func _gaze(h: Human,target: Vector3,amount:=1.) -> void:
    var dp:=target-h.global_position
    var along:=atan2(dp.x,dp.z)
    var bearing:=wrapf(along-h.rotation.y,-PI,PI)
    h.look_yaw=clampf(bearing,-.75,.75)*amount
    h.look_pitch=clampf(-atan2(dp.y-h.height+.16,maxf(.7,Vector2(dp.x,dp.z).length())),-.25,.25)*amount

func _people(dt: float,p: Vector3,eye: Vector3) -> void:
    var focus: Vector3=p+Vector3.UP*(game.player.avatar.height-.137)
    for group in guests:
        var sq: float=eye.distance_squared_to(group.point)
        if sq>51.*51.:
            for h in group.actors:
                h.set_detail(3)
            continue
        var cycle:=fposmod(_time+group.index*19.045,18.43+group.index*.61)
        var speaking:=0 if cycle<2.8 else (1 if cycle>3.32 and cycle<6.35 else -1)
        for i in group.actors.size():
            var h: Human=group.actors[i]
            var d:=eye.distance_squared_to(h.global_position)
            h.set_detail(0 if d<66. else (1 if d<180. else 2))
            var watch:=p.distance_squared_to(h.global_position)<4.58 and sin(_time*1.68+group.index+i)>.36
            if watch:
                _gaze(h,focus,.76)
                h.look_pitch-=.136
            else:
                h.look_pitch=.043+.024*cos(_time*1.6+i)+(.038*sin(cycle*6.) if speaking!=i else .014*cos(cycle*4.))
                h.look_yaw=.085*sin(_time*.97+group.index+i*.8)+.072*cos(1.71*cycle)
            h.speak=.76 if speaking==i and not watch else .0
            h.smile=.1+.114*cos(.86*cycle+i)
            h.advance(dt)
            visible_actors.append(h)
        var near: float=p.distance_squared_to(group.point)
        if speaking!=group.last and speaking>=0 and near<2.93*2.93 and not _seated and game.screen=="play" and not game.funk.busy():
            if _time-_last_chat>18. and speaking==0:
                _last_chat=_time
                _cursor=group.index
                game.hud.caption("",SMALLTALK[group.index%SMALLTALK.size()][0],2.96)
            elif speaking==1 and _cursor==group.index and _time-_last_chat<4.2:
                _cursor=-1
                game.hud.caption("",SMALLTALK[group.index%SMALLTALK.size()][1],3.24)
        group.last=speaking

func _clerk(dt: float,place: Dictionary,focus: Vector3) -> void:
    var h: Human=place.human
    var sq:=h.global_position.distance_squared_to(focus)
    var inside: bool=(focus-place.door).dot(place.facing)<-.2
    if sq>30.*30.:
        h.set_detail(3)
        return
    h.set_detail(0 if sq<86. else (1 if sq<177. else 2))
    var talking: bool=not active.is_empty() and active.id==place.id
    h.attention=focus if talking else Vector3.INF
    place.cooldown=maxf(.0,place.cooldown-dt)
    place.talk=maxf(.0,place.talk-dt)
    var serve: bool=inside and sq<46.
    if serve:
        if place.cooldown<=.0 and game.screen=="play" and _time>3. and not game.funk.busy():
            place.cooldown=75.
            place.talk=1.72
            h.play("nod",.27,.92,true)
            _cursor=-1
            _last_chat=_time
            game.hud.caption(place.name,"Gude! Was darf’s sein?" if place.id=="kranz" else "Hallo! Sag Bescheid, wenn du was suchst.",2.46)
        if h.done or h.clip=="arms_crossed":
            h.play("stand",.35,.845)
        _gaze(h,focus,.89)
    else:
        var t:=fposmod(_time+float(place.id.length())*5.7,22.)
        h.look_pitch=.087+.14*sin(t*.79)
        h.look_yaw=.27*sin(t*.65)+.097*cos(t*1.35)
        h.play("arms_crossed" if t>12. and t<18. else "stand",.518,.784)
    h.speak=.74 if place.talk>.0 else .0
    h.smile=.28 if talking else (.166 if serve else .067)
    h.advance(dt)
    visible_actors.append(h)

func tick(dt: float) -> void:
    _time+=dt
    _shortage=maxf(.0,_shortage-dt)
    _cooldown=maxf(0.,_cooldown-dt)
    visible_actors.clear()
    var p: Vector3=game.player.global_position
    var eye: Vector3=game.camera.global_position
    _people(dt,p,eye)
    for place in hosts:
        _clerk(dt,place,p+Vector3.UP*(game.player.avatar.height-.133))
    nearby={}
    if game.player.state=="seat":
        if not _exiting and _chair_clock>1.49:
            game.prompt="Aufstehen"
        return
    if game.player.state!="foot" or _cooldown>.0:
        return
    for place in hosts:
        if p.distance_squared_to(place.counter)<2.06*2.06 and (p-place.door).dot(place.facing)<-1.08 and (p-place.clerk).dot(place.facing)>.756:
            nearby=place
            game.prompt="Einkaufen bei "+place.title
            return
    var d:=1.249*1.249
    for chair in chairs:
        var dist:=p.distance_squared_to(chair.get("access",chair.point))
        if chair.has("reach") and dist>chair.reach*chair.reach:
            continue
        if dist<d:
            d=dist
            nearby=chair
            game.prompt="Platz nehmen"

func open(at: Dictionary) -> void:
    active=at
    order=GOODS[at.id]
    index=0
    at.talk=1.38
    _shop_time=.0
    _shop_origin=game.camera.global_transform
    _shop_fov=game.camera.fov
    game.player.velocity=Vector3.ZERO
    game.player.pace=.0
    game.player.avatar.play("stand",.24,.863)
    game._screen("shop")
    drawer.emit(true)

func _restore_camera() -> void:
    if active:
        active.human.attention=Vector3.INF
    game.camera.global_transform=_shop_origin
    game.camera.fov=_shop_fov
    game.camera.reset()
    drawer.emit(false)

func close() -> void:
    if active.is_empty():
        return
    _restore_camera()
    game.encounter.cancel()
    active={}
    _shortage=.0
    game._screen("play")

func menu_tick(dt: float) -> void:
    if active.is_empty():
        return
    _shop_time+=dt
    _shortage=maxf(.0,_shortage-dt)
    var strength:=smoothstep(.0,.48,_shop_time)
    var h: Human=active.human
    var face: Vector3=h.global_position+Vector3.UP*(h.height-.149)
    var forward: Vector3=active.facing
    var right: Vector3=Vector3.UP.cross(forward)
    var target:=face+forward*1.28+right*.192+Vector3.UP*.097
    var rotation:=Basis.looking_at((face-right*.314-Vector3.UP*.108)-target,Vector3.UP)
    game.camera.global_transform=_shop_origin.interpolate_with(Transform3D(rotation,target),strength)
    game.camera.fov=lerpf(_shop_fov,39.2,strength)
    if strength>.23:
        game.camera.set_cull_mask_value(11,false)
        game.camera.set_cull_mask_value(12,false)
    visible_actors.clear()
    _clerk(dt,active,target)
    game.encounter.focus(dt,h,true)
    game.player.avatar.locomotion(dt,Vector3.ZERO,.0,Vector3.ZERO,false)
    game.player.avatar.advance(dt)

static func euros(amount: int) -> String:
    return "%d,%02d €"%[amount/100,amount%100]

func choose(i: int) -> void:
    if active.is_empty() or i<0 or i>=order.size():
        return
    var row: Array=order[i]
    var price: int=row[1]
    if game.cash<price:
        _shortage=2.2
        return
    var place:=active
    game.cash-=price
    game.jobs.changed()
    history.append({"name":row[0],"price":price,"source":place.id})
    game.player.stamina=1.
    game.ordnung.health=mini(100,game.ordnung.health+35)
    place.talk=1.91
    place.cooldown=80.
    place.human.play("nod",.167,.96,true)
    purchase.emit(place.id,row[0],price)
    close()
    game.hud.notice(row[0]+"   ·   "+euros(price)+" bezahlt   ·   "+euros(game.cash)+" übrig",3.6)
    if not game.funk.busy():
        game.hud.caption(place.name,"Danke, lass es dir schmecken!" if place.id=="kranz" else "Danke dir, schönen Tag noch!",2.31)
    _cooldown=.94

func menu_key(k: Key) -> void:
    if k==KEY_ESCAPE or k==KEY_P or k==KEY_BACKSPACE:
        close()
    elif k in [KEY_W,KEY_UP,KEY_DOWN,KEY_S]:
        index=wrapi(index+(1 if k in [KEY_DOWN,KEY_S] else -1),0,order.size())
    elif k in [KEY_E,KEY_ENTER,KEY_KP_ENTER]:
        choose(index)
    elif k>=KEY_1 and k<=KEY_9 and k-KEY_1<order.size():
        choose(k-KEY_1)

func draw(hud) -> void:
    if active.is_empty():
        return
    var x: float=hud.size.x*.041
    var w:=minf(423.,hud.size.x*.356)
    var height:=224.+order.size()*56.
    var y: float=(hud.size.y-height)*.46
    hud.draw_rect(Rect2(x,y,w,height),Color(.018,.041,.045,.93))
    x+=26.
    w-=52.
    hud.words("F R A N K F U R T     /     0 6 9",Vector2(x,y+36.),13,hud.AMBER,true)
    hud.words(active.title,Vector2(x-1.,y+83.),32,hud.LIGHT,true)
    hud.words(active.name+"    ·    Kasse 1",Vector2(x,y+110.),15,hud.GREY)
    var wallet:=euros(game.cash)
    hud.words(wallet,Vector2(x+w-hud.width(wallet,16,true),y+110.),16,hud.AQUA,true)
    y+=136.
    for j in order.size():
        var row: Array=order[j]
        hud._button(Rect2(x,y,w,51.),"buy_%d"%j,str(j+1)+"    "+row[0],euros(row[1]),j==index)
        y+=56.
    hud._button(Rect2(x,y+5.,w,45.),"play","Zurück","Esc")
    if _shortage>.0:
        hud.words("Dafür reicht dein Bargeld nicht.",Vector2(x,y+74.),14,hud.AMBER,true)

func use() -> bool:
    if game.player.state=="seat":
        if not _exiting and _chair_clock>1.49:
            _exiting=true
            _chair_clock=.0
            game.player.avatar.play("stand_up",.24,1.32,true)
        return true
    if nearby.is_empty():
        return false
    if nearby.get("type","")=="seat":
        _sit(nearby)
    else:
        open(nearby)
    return true

func _sit(chair: Dictionary) -> void:
    var player=game.player
    _seated=chair
    _chair_clock=.0
    _exiting=false
    player.collider.disabled=true
    player.velocity=Vector3.ZERO
    player.pace=.0
    player.state="seat"
    player.state_time=.0
    player.social_lock=.0
    _seat_motion.begin(player,chair)

func seating(dt: float,use_action: bool,move: bool) -> void:
    if _seated.is_empty():
        return
    if move or use_action:
        use()
    _chair_clock+=dt
    var p=game.player
    p.state_time+=dt
    if _seat_motion.drive(p,dt,_chair_clock,_exiting,game.camera.yaw):
        _seated={}
        _cooldown=.91
