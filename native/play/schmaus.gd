extends "res://play/stand.gd"
## One till, one explicit total, one debit. The customer can inspect the
## plate, change the recipe and pair a drink before placing an order.
const Card=preload("res://play/schmaus_karte.gd")
const Counter=preload("res://play/schmaus_szene.gd")
const Print=preload("res://play/schmaus_tafel.gd")
const Sound=preload("res://play/schmaus_ton.gd")
const STATIONS:={
    "grill_customer":["Bei Hasan bestellen",1.58],
    "grill_salat":["Döner belegen lassen",1.18],
    "grill_abholen":["Bei Közbogen bestellen",1.26],
    "grill_ayran":["Ayran oder Çay bestellen",1.16],
    "obst_customer":["Bei Rosi bestellen",1.51],
    "obst_presse":["Frischen Saft bestellen",1.22],
    "obst_waage":["Obst abwiegen lassen",1.15],
    "obst_melone":["Wassermelone auswählen",1.07],
    "obst_orange":["Orangen auswählen",1.07],
    "cafe_customer":["Im Café Goldammer bestellen",1.61],
    "cafe_cake":["Kuchen aussuchen",1.42],
    "cafe_pickup":["Kaffee bestellen",1.42]}
const DEFAULTS:={
    "grill_salat":Vector2i(0,1),"grill_ayran":Vector2i(1,2),
    "obst_waage":Vector2i(1,0),"obst_melone":Vector2i(2,0),"obst_orange":Vector2i(2,1),
    "cafe_pickup":Vector2i(1,0)}
const ACCEPT:=[KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
var shop:=""
var page:=0
var row:=0
var option:=0
var side:=""
var pad:=false
var time:=.0
var paid:=false
var clock:=.0
var sip:=false
var second:=false
var shortage:=.0
var amount:=0
var gained:=0
var scene: Counter
var visited: Dictionary={}
var seller:=""
var item: String:
    get: return Card.CARDS[shop][page][1+row]
var total: int:
    get: return Card.price(item,option)+Card.price(side,0)
var recovery: int:
    get: return Card.recovery(item,option)+(0 if side.is_empty() else Card.recovery(side))
var done: bool:
    get: return paid and clock>=Counter.LENGTH
var paired: bool:
    get: return not side.is_empty() and not sip
var _sound:=Sound.new()
var _actor
var _from:=Vector3.ZERO
var _round:=false

func stations() -> Dictionary:
    return STATIONS

func _controller() -> bool:
    for device in Input.get_connected_joypads():
        for button in [JOY_BUTTON_A,JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_RIGHT_STICK]:
            if Input.is_joy_button_pressed(device,button):
                return true
    return false

func _address(seconds: float) -> void:
    if game.kaiser.people:
        game.kaiser.people.address(shop+"_seller",seconds)

func begin(at: String) -> void:
    if active or not STATIONS.has(at) or not venue.spots.has(at) or game.player.state!="foot":
        return
    shop=at.get_slice("_",0)
    if not venue.spots.has(shop+"_customer"):
        return
    super.begin(at)
    var entry: Vector2i=DEFAULTS.get(at,Vector2i.ZERO)
    page=entry.x
    row=entry.y
    option=0
    side=""
    _from=game.player.global_position
    _actor=game.player.avatar
    pad=_controller()
    paid=false
    time=.0
    clock=.0
    sip=false
    second=false
    _round=false
    shortage=.0
    scene=Counter.new()
    add_child(scene)
    seller=""
    if game.kaiser.people:
        var host=game.kaiser.people.actor(shop+"_seller")
        if host:
            seller=host.first
    if not at.ends_with("_customer"):
        _address(2.6)

func _valid() -> bool:
    return is_instance_valid(_actor) and _actor==game.player.avatar and game.player.state=="foot" and _from.distance_squared_to(game.player.global_position)<1.

func menu_fraction(size: Vector2) -> float:
    return Print.fraction(size)

func _cue(which: int) -> void:
    if scene.taken:
        _sound.play(self,game,scene.global_position,which,time)

func _refresh() -> void:
    shortage=.0
    if scene.taken:
        scene.setting.offer(item,option,side)
        _cue(Sound.PAPER)
        if scene.wide:
            _address(2.1)

func _pick(p: int,i: int) -> void:
    p=wrapi(p,0,Card.CARDS[shop].size())
    if p==page and row==i:
        return
    page=p
    row=i
    option=0
    if Card.beverage(item):
        side=""
    _refresh()

func _order() -> void:
    if paid:
        return
    if game.cash<total:
        shortage=2.66
        _cue(Sound.SHORT)
        return
    paid=true
    sip=Card.beverage(item)
    second=false
    clock=.0
    shortage=.0
    amount=total
    scene.wide=false
    var name_: String=Card.MENU[item][0]
    if not side.is_empty():
        name_+=" + "+Card.MENU[side][0]
    game.earn(-amount,name_)
    # Settle everything in the same step. Esc, a warp or an avatar swap
    # during the first bite cannot lose the purchase or apply it twice.
    var before: int=game.ordnung.health
    game.ordnung.health=mini(100,before+recovery)
    gained=game.ordnung.health-before
    game.player.stamina=1.
    _round=not visited.has(shop) and visited.size()==2
    visited[shop]=item
    _address(2.45)
    _cue(Sound.CASH)

func _receipt(k: Key) -> void:
    if not done:
        return
    if k in ACCEPT:
        if paired:
            sip=true
            second=false
            clock=.0
        else:
            finish()
    elif k==KEY_F and not second:
        # A second taste belongs to the portion already on the counter.
        # It never goes through the till or grants another health bonus.
        second=true
        clock=.0
    elif k==KEY_Q:
        paid=false
        sip=false
        second=false
        side=""
        clock=.0
        _refresh()
        _address(1.7)

func key(k: Key) -> void:
    if not active:
        return
    pad=_controller()
    if not _valid() or k in [KEY_ESCAPE,KEY_P]:
        finish()
    elif paid:
        _receipt(k)
    elif k in ACCEPT:
        _order()
    elif k>=KEY_1 and k<=KEY_4:
        _pick(page,k-KEY_1)
    elif k==KEY_Q:
        _pick(page+1,0)
    elif k in [KEY_UP,KEY_DOWN]:
        var i:=row+(-1 if k==KEY_UP else 1)
        _pick(page+(-1 if i<0 else (1 if i>3 else 0)),wrapi(i,0,4))
    elif k in [KEY_LEFT,KEY_RIGHT]:
        var options: Array=Card.OPTIONS[Card.MENU[item][2]]
        option=wrapi(option+(-1 if k==KEY_LEFT else 1),0,options.size())
        _refresh()
    elif k==KEY_F and not Card.beverage(item):
        var drinks: Array=Card.DRINKS[shop]
        side=drinks[(drinks.find(side)+1)%drinks.size()]
        _refresh()
    elif k==KEY_C:
        scene.wide=not scene.wide
        if scene.wide:
            _address(2.5)

func drive(dt: float,move: Vector2) -> bool:
    if not active:
        return false
    if not _valid():
        finish()
        return false
    if not scene.taken:
        scene.take(self)
    time+=dt
    shortage=maxf(.0,shortage-dt)
    if paid:
        var old:=clock
        clock+=dt
        if old<Counter.CONTACT and clock>=Counter.CONTACT:
            if not sip:
                scene.setting.taste(second)
            _cue(Sound.SIP if sip else (Sound.CRUNCH if shop!="cafe" and item!="adana" else Sound.BITE))
        if old<2.32 and clock>=2.32:
            _cue(Sound.CHINA if sip or not scene.setting.hand_food else Sound.PAPER)
    scene.frame(dt,move,self)
    return true

func draw(display) -> void:
    if active and scene.taken:
        Print.draw(display,self)

func finish() -> void:
    if not active:
        return
    _sound.stop()
    scene.restore(game.player)
    scene=null
    _actor=null
    paid=false
    super.finish()
