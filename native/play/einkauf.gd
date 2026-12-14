extends Node
## A common input focus for the shops. The rest of the city keeps moving
## while the player tries something on, orders or plays a cabinet.
const Arcade=preload("res://play/daddel.gd")
const Stand=preload("res://play/stand.gd")
const Venue=preload("res://kaiser/kaiser.gd")
var game
var venue: Venue
var people
var vinyl
var _arcade: Arcade
var activities: Array[Stand]=[]
var current: Stand
var active: bool:
    get: return current!=null and current.active
var visible_actors: Array:
    get: return people.visible_actors if people else []
var points: Array[Dictionary]=[]
var _choice: Dictionary={}
var _filming:=false
var _ray:=PhysicsRayQueryParameters3D.new()
var _hands:=preload("res://play/handgriff.gd").new()
var _view:=preload("res://play/blickwechsel.gd").new()

func setup(app) -> void:
    game=app
    venue=game.city.sectors.kaiser
    game.departing.connect(reset)
    _ray.collision_mask=1
    people=preload("res://play/marktleute.gd").new()
    add_child(people)
    people.setup(app)
    install(preload("res://play/atelier.gd").new())
    _arcade=Arcade.new()
    _arcade.hands=_hands
    install(_arcade)
    install(preload("res://play/silberbild.gd").new())
    install(preload("res://play/samtkuss.gd").new())
    vinyl=preload("res://play/nadelsteg.gd").new()
    vinyl.hands=_hands
    install(vinyl)
    install(preload("res://play/durstfink.gd").new())
    install(preload("res://play/schmaus.gd").new())
    # First use used to synthesize every arcade sound and read the complete
    # cabinet and turntable meshes back from Metal during an input frame.
    if DisplayServer.get_name()!="headless":
        _arcade.prepare()
        _hands.prepare(venue)

func install(activity: Stand) -> void:
    add_child(activity)
    activities.append(activity)
    activity.setup(game)
    var offers:=activity.stations()
    for key in offers:
        if not venue.spots.has(key):
            continue
        var item: Array=offers[key]
        var spot: Dictionary=venue.spots[key]
        points.append({"point":spot.point,"name":key,"action":activity,
            "radius":float(item[1]),"label":item[0],"facing":Vector3(sin(spot.yaw),0,cos(spot.yaw))})

func reset(walking:=false) -> void:
    if walking:
        _view.leave(game.camera)
    else:
        _view.cancel(game.camera)
        _hands.clear()
        if _arcade: _arcade.cool(1.)
    if active:
        if current==_arcade: _arcade.disconnecting=walking
        current.finish()
    if walking:
        _view.restored(game.camera)
    _restore_film()
    current=null
    _choice={}

# A second owner needs the actual walking pose and lens. A shop may
# already be closed while its final return animation is still running.
func release_camera() -> void:
    if not active:
        _view.cancel(game.camera)

func _restore_film() -> void:
    if _filming:
        game.hide_hud=true
        _filming=false

func _available() -> bool:
    return game.player.state=="foot" and not game.club.in_club and not game.lens_scope.engaged and game.screen=="play"

func _near() -> Dictionary:
    if not _available():
        return {}
    var p: Vector3=game.player.global_position
    if not venue.inside(p):
        return {}
    var chair: Dictionary=game.service.nearby
    if chair.has("access") and p.distance_squared_to(chair.access)<=chair.reach*chair.reach:
        return {}
    var view: Vector3=_view.facing(game.camera)
    var best: Dictionary={}
    var score:=INF
    # A thin shop wall or a shop window must not count as a way to the
    # cashier, even where an attraction sits right up against its pane.
    for offer in points:
        var offset: Vector3=offer.point-p
        var distance:=offset.length_squared()
        if distance>offer.radius*offer.radius:
            continue
        var cost:=sqrt(distance)-.31*view.dot(offer.facing)-.18*offset.dot(view)
        if cost>=score:
            continue
        if distance>.08:
            _ray.from=p+Vector3.UP*1.127
            _ray.to=offer.point+Vector3.UP*1.127
            if not venue.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
                continue
        score=cost
        best=offer
    return best

func use() -> bool:
    if active:
        key(KEY_E)
        return true
    _choice=_near()
    if _choice.is_empty():
        return false
    game.streit.stow()
    var next: Stand=_choice.action
    var id: String=_choice.name
    _view.open(game.camera,id)
    if next!=vinyl and not next is Arcade:
        _hands.clear()
    next.begin(id)
    if next.active:
        # E may open a menu while filming. Never leave a transaction
        # running behind an invisible menu, or lose the prior H setting.
        if game.hide_hud:
            _filming=true
            game.hide_hud=false
        current=next
        game.prompt=""
        game.hud._caption_left=.0
        if people and id.ends_with("_customer"):
            people.address(id.trim_suffix("_customer")+"_seller",3.4)
    return true

func key(k: Key) -> void:
    if k==KEY_ESCAPE or k==KEY_P:
        reset(true)
    elif active:
        current.key(k)
        if not active:
            _restore_film()

func drive(dt: float,move: Vector2) -> void:
    if not active or not current.drive(dt,move):
        game.player.advance(dt,Vector3.ZERO,false,false,false,false)
        game.camera.follow(dt)
    else:
        _view.enter(game.camera,dt,current)

func tick(dt: float,move: Vector2) -> void:
    if people:
        people.tick(dt)
    if _arcade: _arcade.cool(dt)
    if vinyl:
        vinyl.display_window(dt)
    if active:
        game.prompt=""
        current.step(dt,move)
        if _hands.site!="":
            _hands.step(game.player,dt,move,active,vinyl)
        if not active:
            _restore_film()
        _view.enter(game.camera,dt,current,true)
        return
    _restore_film()
    current=null
    if _hands.site!="":
        _hands.step(game.player,dt,Vector2.ZERO,false,vinyl)
    _view.back(game.camera,dt)
    _choice=_near()
    if not _choice.is_empty():
        game.prompt=_choice.label

func draw(display) -> void:
    if active:
        current.draw(display)
        _view.align()
