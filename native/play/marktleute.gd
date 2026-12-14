extends Node
## Residents of the Kaiserpassage. Each works at a surveyed point. The public
## gallery and its moving crowd stay under the street director's control.
const Human=preload("res://humans/human.gd")
const Resident=preload("res://play/marktleute_person.gd")
const Workwear=preload("res://play/marktleute_tracht.gd")

# Name, scan, age, upper and lower garment pigment, task, tempo.
const CAST:={
    "grill_seller":["Hasan","tourist",53,"f9d1a2","575152","grill",1.17],
    "obst_seller":["Rosi","oma",65,"eeb17b","4c645d","obst",.84],
    "friseur_seller":["Toni","leder",38,"69adb8","6b788f","friseur",1.14],
    "mode_seller":["Margit","pulli",42,"fb6c56","53667a","mode",.94],
    "salon_seller":["Susi","studentin",28,"9a99f6","643c71","salon",1.09],
    "vinyl_seller":["Malik","hoodie",31,"e9753c","715f57","vinyl",.91],
    "nacht_seller":["Vera","buero",39,"7d3759","503751","nacht",.88],
    "kiosk_seller":["Pit","fan",36,"ffdcb3","607794","kiosk",1.04],
    "nacht_flirt":["Selin","gruen",32,"b86aa9","92708c","flirt",.95],
    "kiosk_local":["Horst","brille",54,"8bd4c8","807368","local",.86],
    "cafe_seller":["Derya","tuch",41,"ffe8ae","5f4942","cafe",.915]
}
const DISPLAY:={
    "grill":"grill_abholen","obst":"obst_waage","friseur":"friseur_chair",
    "mode":"mode_mirror","salon":"salon_bembel","vinyl":"vinyl_listen",
    "kiosk":"kiosk_local","nacht":"nacht_browse","local":"kiosk_seller",
    "cafe":"cafe_cake"
}
var game
var venue
var visible_actors: Array[Human]=[]
var _residents: Dictionary={}
var _ray:=PhysicsRayQueryParameters3D.new()
var _previous_site:=""
var _cash:=0
var _light:=preload("res://play/marktleute_licht.gd").new()

func setup(app) -> void:
    game=app
    venue=game.city.sectors.kaiser
    _cash=game.cash
    if game is Object and game.has_signal("departing"):
        game.departing.connect(_leave)
    _ray.collision_mask=1
    add_child(_light)
    _light.setup()
    var pattern:=Workwear.new()
    for id: String in CAST:
        if not venue.spots.has(id):
            continue
        var h:=Resident.new()
        _residents[id]=h
        add_child(h)
        h.place(id,CAST[id],venue.spots[id],CAST.keys().find(id))
        pattern.sew(h,h.role)
        _light.apply_to(h)
        var entrance: String=id.get_slice("_",0)+"_door"
        if venue.spots.has(entrance):
            h.door=venue.spots[entrance].point+Vector3.UP*1.52
        var display: String=DISPLAY.get(h.role,"")
        if venue.spots.has(display):
            h.display=venue.spots[display].point+Vector3.UP*(1.53 if h.role in ["kiosk","local"] else 1.18)

func actor(id: String) -> Human:
    return _residents.get(id)

func _leave() -> void:
    _previous_site=""
    for h: Resident in visible_actors:
        h.sleep()
    visible_actors.clear()
    _light.show_contacts()

func address(id: String,seconds: float) -> void:
    var h: Resident=_residents.get(id)
    if h and is_finite(seconds) and seconds>.0:
        h.address(seconds)

func _can_see(h: Resident,eyes: Vector3) -> bool:
    _ray.from=h.eyes_world()
    _ray.to=eyes
    return venue.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()

func _window(h: Resident) -> void:
    # A passerby can attract a look without being booked as a conversation
    # partner. Retain the predicted position only, never the streamed actor.
    h.pass_time=1.18+h.beat*.87
    h.passer=Vector3.INF
    if not venue.pedestrians or not h.door.is_finite() or h.role in ["flirt","local"]:
        return
    for p in venue.pedestrians.nearby(h.door-Vector3.UP*1.52,4.6):
        if p.down or p.velocity.length_squared()<.04:
            continue
        var eyes: Vector3=p.avatar.eyes_world()
        if _can_see(h,eyes):
            h.passer=eyes
            h.passing=p.velocity
            break

func _music(h: Resident) -> void:
    # Follow the needle, including changes of record or pitch. Do not
    # drive the shop from music playing only in the player's headphones.
    h.record_time=-1.
    if not "vinyl" in game.kaiser:
        return
    var shop=game.kaiser.vinyl
    h.release_cover=null
    if shop and shop.active and shop.site in ["vinyl_customer","vinyl_seller"]:
        # _select already acquired the jacket for the listening booth.
        # Present only the visible browse choice. Keep blind tests blind.
        if shop.panel==shop.BROWSE:
            h.release_cover=shop.crate.jacket(shop.selection)
        elif shop.panel==shop.QUIZ:
            h.item.show_record(null)
    if not shop or not shop.audio.playing or shop.route not in [shop.ROOM,shop.MONITOR]:
        return
    var index: int=shop.audio.selected
    if index<0 or index>=shop.crate.releases.size():
        return
    var bps: float=shop.crate.releases[index].bpm/60.
    h.record_time=shop.audio.position()*bps
    h.record_rate=bps*(1.+shop.pitch*.04 if shop.route==shop.MONITOR else 1.)

func tick(dt: float) -> void:
    var p: Vector3=game.player.global_position
    var camera: Vector3=game.camera.global_position
    var local: Vector3=venue.to_local(p)
    # The entire roster costs one transform when elsewhere in Frankfurt.
    if absf(local.x)>21. or local.z>5. or local.z< -103. or absf(local.y)>6.:
        if not visible_actors.is_empty():
            _leave()
        return
    var eyes: Vector3=game.player.avatar.eyes_world()
    var commotion: bool=game.streit._action!=game.streit.FREE or game.streit.aiming
    var inside: bool=venue.inside(p)
    var site: String=game.kaiser.current.site if game.kaiser.active else ""
    # A payment may also close the menu before the next simulation step.
    # Only the till which held focus can thank the payer.
    if game.cash<_cash and (_previous_site.ends_with("_customer") or _previous_site.ends_with("_seller")):
        var seller: Resident=_residents.get(_previous_site.get_slice("_",0)+"_seller")
        if seller and seller.global_position.distance_squared_to(p)<19.:
            seller.thank()
    _cash=game.cash
    _previous_site=site
    visible_actors.clear()
    for id: String in _residents:
        var h: Resident=_residents[id]
        var offset:=p-h.global_position
        var dist:=offset.length_squared()
        var view:=h.global_position.distance_squared_to(camera)
        var range2:=minf(dist,view)
        if range2>24.*24.:
            if h.visible:
                h.sleep()
            continue
        var close:=range2<(84. if h._quality==0 else 69.)
        var detail:=0 if close else 2
        var changed:=detail!=h._quality
        if changed:
            h.set_detail(detail)
        visible_actors.append(h)
        if h.block.collision_layer==0 and dist>.38:
            h.block.collision_layer=4
        # A silhouette across the next shop is enough at 10 fps. Always
        # evaluate the first frame after a warp and an explicit address.
        h.delta+=dt
        if not changed and h.delta<h.interval and not h.cued:
            _light.contact(h)
            continue
        h.interval=.0 if range2<35. else (.032 if close else .096)
        h.sight-=h.delta
        var watched:=inside and dist<95. and offset.dot(h.global_basis.z)> -.32
        if not watched:
            h.sees=false
        elif changed or h.sight<=.0 or h.cued:
            h.sees=_can_see(h,eyes)
            h.sight=.103+.048*h.beat
        var direct:=h.customer==site or id==site
        h.pass_time-=h.delta
        if h.pass_time<=.0 and close and not direct and h.conversation<=.0 and not (h.sees and dist<17.):
            _window(h)
        if h.role=="vinyl":
            _music(h)
        h.act(h.delta,eyes,dist,game.player.pace,direct,inside and commotion and dist<105.)
        h.delta=.0
        _light.contact(h)
    _light.show_contacts()
