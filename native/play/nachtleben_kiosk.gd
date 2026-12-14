extends RefCounted
## The chalk line is the shop's centreline extended across Taunusstraße.
## Watch moving traffic only. No simulated winners and no parked-car bets.
const STAKE:=500
const WAIT:=19.
var game
var takeout:=false
var cup: PaperCup

# The bar already knows how to solve elbow, fingers and wrist against the
# mouth of each playable avatar. Keep the same grip and change the vessel.
class PaperCup extends "res://club/bar.gd":
    func _ready() -> void:
        for part in [[.031,.04,.114,.0,"f1e7d8"],[.033,.039,.061,-.004,"b26537"],[.043,.04,.012,.057,"292420"]]:
            var shell:=CylinderMesh.new()
            shell.bottom_radius=part[0]
            shell.top_radius=part[1]
            shell.height=part[2]
            shell.radial_segments=18
            _piece(shell,Color(part[4]),.81,part[3])
        hide()
        sip=.0

func put_away() -> void:
    if is_instance_valid(cup):
        cup.hide()
        cup.queue_free()
    cup=null

func drink(dt: float) -> void:
    if not is_instance_valid(cup):
        return
    if game.player.state!="foot" or game.player.social_lock<=.0:
        put_away()
        return
    cup.advance(dt,game.player.avatar)
    if cup.sip<.0:
        put_away()

var _sign: Dictionary={}
var _point:=Vector3.ZERO
var _axis:=Vector2.RIGHT
var _next:=.0
var _pick:=-1
var remaining:=.0
var last:=""

func coffee(two: bool) -> bool:
    var price:=450 if two else 250
    if is_instance_valid(cup) or game.player.social_lock>.0:
        return false
    if two and takeout:
        game.hud.notice("Einen Kaffee hast du noch zum Mitnehmen.",2.)
        return false
    if game.cash<price:
        game.hud.notice("Dafür reicht dein Bargeld nicht.",1.8)
        return false
    if two:
        takeout=true
    game.earn(-price,"Zwei Kaffee  ·  Einer zum Weitergeben" if two else "Kiosk  ·  Kaffee")
    game.player.stamina=1.
    game.player.play_event("drink",2.3)
    cup=PaperCup.new()
    game.player.add_child(cup)
    game.funk.sound("wechsel")
    return true

func bet(at: Vector3,yaw: float,parity: int) -> bool:
    if game.cash<STAKE or _pick>=0:
        game.hud.notice("Bring erst mal ’nen Fünfer mit.",1.8)
        return false
    _point=at
    _axis=Vector2(cos(yaw),-sin(yaw))
    _pick=parity
    _sign.clear()
    _next=.0
    remaining=WAIT
    last=""
    game.earn(-STAKE,"Gerade" if parity==0 else "Ungerade")
    # Seed with current positions so a car already past the shop cannot win.
    _crossing()
    return true

func _crossing() -> String:
    var plate:=""
    var earliest:=INF
    var next:={}
    for car in game.verkehr.nearby(_point,15.):
        if not car.route or car.controlled or absf(car.position.y-_point.y)>1.5:
            continue
        var shift: Vector3=car.position-_point
        var lane:=Vector2(shift.x,shift.z)
        var lateral:=_axis.cross(lane)
        if lateral<2.5 or lateral>12.:
            continue
        var along:=_axis.dot(lane)
        next[car.id]=along
        var previous: float=_sign.get(car.id,along)
        if (previous<.0)==(along<.0) or absf(car.speed)<.4 or absf(previous-along)>5.:
            continue
        var part:=absf(previous/(along-previous))
        if part<earliest and car.registration.right(1).is_valid_int():
            earliest=part
            plate=car.registration
    _sign=next
    return plate

func refund() -> void:
    if _pick<0:
        return
    _pick=-1
    _sign.clear()
    game.earn(STAKE,"Wette aufgehoben  ·  Einsatz zurück")

func tick(dt: float) -> String:
    if _pick<0:
        return ""
    remaining-=dt
    _next-=dt
    if _next>.0:
        return ""
    _next=.09
    last=_crossing()
    if last=="":
        if remaining<=.0:
            refund()
            return "Keiner fährt. Da haste deinen Fünfer wieder."
        return ""
    var odd:=last.right(1).to_int()%2
    var won:=odd==_pick
    _pick=-1
    _sign.clear()
    if won:
        game.earn(2*STAKE,"Zehner aus der Kasse")
    var label:=last+"  ·  "+("ungerade" if odd else "gerade")
    game.hud.notice(label+("  ·  +5 €" if won else "  ·  −5 €"),3.2)
    return "Guck, %s. Du hast’s. Mach mich bloß nicht arm."%last if won else "%s. Pech gehabt, der Fünfer bleibt hier."%last
