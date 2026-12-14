extends "res://play/stand.gd"
## Samtkuss, Kaiserpassage. Vera's stock and Selin's invitation are two
## independent interactions. The player walks between the stations.
const Evening=preload("res://play/samtkuss_nische.gd")
const Store=preload("res://play/samtkuss_laden.gd")
const Rig=preload("res://play/samtkuss_blick.gd")
const Print=preload("res://play/samtkuss_druck.gd")
const Sound=preload("res://play/samtkuss_ton.gd")
const Actor=preload("res://humans/human.gd")
const STATIONS:={
    "nacht_customer":["Bei Vera einkaufen  ·  Samtkuss 18+",1.68],
    "nacht_browse":["Toys und Hefte ansehen  ·  18+",3.32],
    "nacht_turn":["Wunschkarte schreiben  ·  18+",2.29],
    "nacht_date":["Selin ansprechen  ·  18+",1.89]
}
const OK:=[KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
const MOVE:=[KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN]
var _dates: Dictionary={}
var _orders: Dictionary={}
var _actor: Actor
var _origin:=Vector3.ZERO
var _speaker:=""
var _speech_delay:=.0
var _cue:=""
var _sound: Sound
var partner: Actor
var book: Evening
var store: Store
var rig: Rig
var date:=false
var writing:=false
var browse:=false
var pad:=false
var pick:=0
var time:=.0
var product: int:
    get: return store.product
var paid: bool:
    get: return store.paid
var studying: bool:
    get: return store.studying

func stations() -> Dictionary:
    return STATIONS

func begin(at: String) -> void:
    if active or not STATIONS.has(at) or not venue.spots.has(at) or not venue.spots.has("nacht_door") or game.player.state!="foot":
        return
    var id: String=game.player.subject
    _actor=game.player.avatar
    _origin=game.player.global_position
    writing=at=="nacht_turn"
    date=at=="nacht_date" or writing
    browse=at=="nacht_browse"
    _speaker="nacht_flirt" if date else "nacht_seller"
    partner=game.kaiser.people.actor(_speaker) if game.kaiser.people and not writing else null
    if date and not writing:
        if not is_instance_valid(partner) or partner.fear>.27:
            game.hud.notice("Selin möchte jetzt für sich sein." if is_instance_valid(partner) else "Die Nische ist gerade leer.",2.2)
            partner=null
            _actor=null
            return
    super.begin(at)
    if not _dates.has(id):
        _dates[id]=Evening.new()
        _orders[id]=Store.new()
    book=_dates[id]
    store=_orders[id]
    rig=Rig.new()
    if not _sound:
        _sound=Sound.new()
        add_child(_sound)
        _sound.setup(game)
    _speech_delay=.0
    _cue=""
    time=.0
    pick=0
    pad=not Input.get_connected_joypads().is_empty()
    if date:
        if writing: book.write()
        else: book.open(id,game.elapsed)
        _arrive()
    else:
        store.open()

func _valid() -> bool:
    if date and not writing and (not is_instance_valid(partner) or partner.fear>.27):
        return false
    return is_instance_valid(_actor) and _actor==game.player.avatar and game.player.state=="foot" and _origin.distance_squared_to(game.player.global_position)<1.

func _address(seconds: float) -> void:
    if not browse and game.kaiser.people:
        game.kaiser.people.address(_speaker,seconds)

func _arrive(delay:=.0) -> void:
    if book.node=="leave":
        finish()
        return
    _cue=book.node
    # Intimate choices have no automatic YES on a second tap of E/A.
    pick=-1 if book.node in ["ask","offer","door"] else 0
    _speech_delay=.0
    if book.speaker and not book.private_visit:
        if delay>.0:
            _speech_delay=delay
        else:
            _address(2.6)
    match book.node:
        "card","deck","number","write","written","note": _sound.play("paper")
        "light","look": _sound.play("switch")
        "kiss","silence": _sound.play("pulse")
        "cut": _sound.street("sitz",.089,.78)
        "later": _sound.street("tasse",.077,.98)
        "end":
            if book.foley==0: _sound.play("tram")
            elif book.foley>0: _sound.street(["","tasse","glocke"][book.foley],.13)

func _advance(index: int) -> void:
    if index<0 or index>=book.options.size(): return
    var line: String=book.options[index]
    var speak:=book.node in ["hello","card","reply","ask","offer","door","second","chat","sound"]
    if speak: rig.respond(line)
    book.choose(index,game.elapsed)
    _arrive(clampf(.039*line.length(),.37,.94) if speak else .0)

func _date_key(k: Key) -> void:
    if k==KEY_C and not writing:
        rig.view=(rig.view+1)%5
        return
    if book.node=="silence":
        if k in [KEY_LEFT,KEY_UP,KEY_1]: book.react(0)
        elif k in [KEY_RIGHT,KEY_DOWN,KEY_2]: book.react(1)
        elif k in OK: _advance(0)
        return
    var count:=book.options.size()
    if count==0: return
    if k in MOVE:
        var direction:=1 if k in [KEY_RIGHT,KEY_DOWN] else -1
        pick=wrapi(pick+direction if pick>=0 else (0 if direction>0 else count-1),0,count)
        if book.node=="light": _sound.play("switch",1.+.09*pick)
    elif k>=KEY_1 and k<KEY_1+count:
        _advance(k-KEY_1)
    elif k in OK:
        if pick<0:
            pick=0
        else:
            _advance(pick)

func _sample() -> void:
    _sound.stop()
    if product==3:
        _sound.play("motor"+str(store.page))
    elif product==2:
        if store.page==2: _sound.play("tram")
        else: _sound.street(["glocke","tasse"][store.page],.119)
    else:
        _sound.play("paper",1.+.043*store.page)

func _shop_key(k: Key) -> void:
    var direction:=1 if k in [KEY_RIGHT,KEY_DOWN] else -1
    if store.wrapping:
        if k in MOVE:
            store.pick=wrapi(store.pick+direction,0,3)
        elif k in OK or (k>=KEY_1 and k<=KEY_3):
            var index:=store.pick if k in OK else k-KEY_1
            if store.accept(index,game):
                _sound.street("kasse",.175)
                _address(2.19)
        return
    if k==KEY_Q:
        store.inspect()
        if studying: _sample()
        else: _sound.stop()
        return
    if studying:
        if store.own and product==2:
            store.item.answer(k,_sound)
        elif store.own and product==3:
            store.item.edit(k,_sound)
        elif store.own and k in OK:
            store.attach()
            _sound.play("paper")
        elif k in OK or k in MOVE:
            store.turn(store.page+(1 if k in OK else direction))
            _sample()
        return
    if k in MOVE or (k>=KEY_1 and k<=KEY_5):
        store.select(product+direction if k in MOVE else k-KEY_1)
        _address(2.39)
        return
    if k not in OK: return
    if paid:
        store.unwrap(_sound)
        if product in [0,1,4]: _sample()
    elif browse:
        store.reserve()
        _sound.play("paper")
    else:
        store.request(game.cash)
        _address(1.54)

func key(k: Key) -> void:
    if not active: return
    if not _valid() or k in [KEY_ESCAPE,KEY_P]:
        finish()
    elif date:
        _date_key(k)
    else:
        _shop_key(k)

func drive(dt: float,move: Vector2) -> bool:
    if not active: return false
    if not _valid():
        finish()
        return false
    # Defer the cut until the triggering Player.advance call has finished.
    rig.drive(dt,move,self)
    return true

func step(dt: float,_move: Vector2) -> void:
    if not active: return
    if not _valid():
        finish()
        return
    time+=dt
    if date:
        if _speech_delay>.0:
            _speech_delay=maxf(.0,_speech_delay-dt)
            if _speech_delay<=.0: _address(2.6)
        var before:=book.age
        book.step(dt,game.elapsed)
        if book.node!=_cue:
            _arrive()
        elif book.node in ["silence","kiss"]:
            if floori(before/.89)<floori(book.age/.89): _sound.play("pulse",1.01)
        elif book.node=="cut" and before<1.12 and book.age>=1.12:
            _sound.play("tram",.87)
    elif studying:
        store.sample_time+=dt
        if store.own and product==3: store.item.step(dt,_sound)

func draw(display) -> void:
    if active and rig.staged:
        Print.draw(display,self)

func finish() -> void:
    if not active: return
    if date: book.close(game.elapsed)
    else: store.reset()
    _sound.stop()
    rig.restore(game.player)
    rig=null
    partner=null
    _actor=null
    super.finish()
