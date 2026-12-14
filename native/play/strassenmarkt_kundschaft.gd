extends RefCounted
## A market visit is a normal crowd stop. The pedestrian owns movement and
## personal space, can be greeted and heads back into town after shopping.
## No new graph edges, permanent reservations or frozen extras.
const Crowd=preload("res://street/leben.gd")
const Person=preload("res://street/leben_person.gd")
const Ways=preload("res://street/leben_wege.gd")
const Seller=preload("res://play/strassenmarkt_person.gd")
const TALK:=[
    [["Die mit dem roten Bäckche da!","Die oder ihre Schwester? Pass auf!"],
     ["Hast du noch was für die Grie Soß?","Sieben auf einen Streich, frisch aus Oberrad."],
     ["Ist die Birne schon weich?","Wenn du bis zum Bahnsteig wartest, ganz bestimmt."]],
    [["Einmal ohne alles, bitte.","Ohne Worscht wird’s aber arg trocken."],
     ["Sind die Fritten fertig?","Wenn du aufhörst zu fragen, ja!"],
     ["Wie scharf ist scharf?","Willst du’s wissen oder willst du’s probieren?"]]
]
var guest: Person
var stop: Ways.Stop
var first:=true
var cooldown:=.0
var count:=0
var _turn:=.0
var _reply:=.0
var _served:=false
var _captioned:=false
var _phrase:=0

func leave() -> void:
    # The crowd also owns departure and any outside reaction in progress.
    first=true
    if is_instance_valid(guest) and guest.target==stop and guest.rest>.0: return
    guest=null
    stop=null
    cooldown=.0
    _turn=.0
    _reply=.0
    _captioned=false

func visiting() -> bool:
    return is_instance_valid(guest) and not guest.is_queued_for_deletion() and guest.target==stop and guest.rest>.0 and not guest.busy and not guest.down and guest.flee_time<=.0 and not guest.partner

func _place(game,i: int,b: Node3D,h: Seller,p: Vector3,initial: bool) -> void:
    var crowd: Crowd=game.leben
    var ways:=crowd.ways
    # Prefer the far end of the hatch as seen on the approach. The main
    # pedestrian route and the player's central ordering position stay free.
    var side:=1. if p.x<.0 else -1.
    for sign_: float in [side,-side]:
        var at:=b.to_global(Vector3(sign_*1.77,.0,1.98))
        var point:=Vector2(at.x,at.z)
        if at.distance_squared_to(game.player.global_position)<1.91 or not crowd._space(point,null,1.29): continue
        if not initial and game.camera.global_position.distance_squared_to(at)<35.*35. and (crowd._in_view(point) or at.distance_squared_to(game.player.global_position)<81.): continue
        var cell:=ways.cell(point)
        if (cell&63)<7 or (cell&192)==Ways.ROAD: continue
        var k:=ways.nearest(point,10.,true,true)
        if k<0: continue
        var model:=crowd._identity(point)
        if model=="" or model==h.person_id: continue
        var target:=h.global_position
        stop=Ways.Stop.new([k,point.x,point.y,target.x,target.z,"shop","Ritas Rindsworscht" if i==1 else "Riedhof"])
        guest=crowd._resident(point,model)
        crowd.everyday.visit(guest,stop,true)
        # Hang back for a sample, then let the usual street AI take over.
        guest.rest=clampf(10.+p.length()*.38+float(guest.uid%4),12.,26.)
        guest.idle="think" if i==1 else "hands_hips"
        guest.idle_time=3.6
        guest.initial_pose()
        count+=1
        cooldown=38.
        _turn=1.42+float(guest.uid%6)*.17
        _reply=.0
        _served=false
        _captioned=false
        _phrase=guest.uid%3
        return

func _can_hear(game) -> bool:
    if game.hide_hud or game.hud._caption_left>.0 or game.funk.busy() or game.jobs.active>=0 or game.screen!="play": return false
    if game.player.state!="foot" or game.kaiser.active or game.gleis.active or game.sprueche.active or game.nachtleben.active or is_instance_valid(game.encounter.speaking): return false
    return game.camera.is_position_in_frustum(guest.avatar.eyes_world())

func tick(game,i: int,b: Node3D,h: Seller,dt: float,player: Vector3,occupied: bool) -> Vector3:
    var d2:=player.length_squared()
    cooldown=maxf(.0,cooldown-dt)
    if d2>43.*43.: return Vector3.INF
    if not visiting():
        if first and not is_instance_valid(guest): cooldown=.0
        if cooldown<=.0 and (first or not occupied) and absf(player.y)<1.9 and game.ordnung.level()==0:
            _place(game,i,b,h,player,first)
            cooldown=maxf(cooldown,2.1)
        first=false
        return Vector3.INF
    first=false
    if occupied or d2>14.*14. or game.ordnung.level()!=0 or guest.pos.distance_squared_to(stop.at)>1.09:
        _captioned=false
        return Vector3.INF
    if _served: return Vector3.INF
    _turn-=dt
    if _turn>.0: return guest.avatar.eyes_world()
    if _reply<=.0:
        _reply=4.75
        guest.idle="talk2" if i==0 else "talk"
        guest.idle_time=2.1
        _captioned=d2<8.4*8.4 and _can_hear(game)
        if _captioned:
            game.hud.caption("Am Stand",TALK[i][_phrase][0],1.96)
    var prior:=_reply
    _reply-=dt
    if prior>=2.67 and _reply<2.67:
        h.speak_for(2.04,true)
        if i==1: h.serve(_phrase)
        elif _phrase==0: h.toss(0)
        else: h.serve(1)
        guest.idle="stand"
        guest.idle_time=3.4
        if _captioned and _can_hear(game):
            game.hud.caption(String(h.name),TALK[i][_phrase][1],2.42)
    if _reply<.48:
        guest.happy=.43
        _served=true
    return guest.avatar.eyes_world()
