extends RefCounted
## Charges in cents. Metering follows the best approach to the destination,
## bounded by the quoted road distance. Waiting, wheelspin, reverse and
## making circles cannot inflate the price. Optional wishes only affect tips.
const Book=preload("res://taxi/funkbuch.gd")
const BASE:=410
const MAX_STOP:=14.
const SIGNAL_RANGE:=100.
var id: int
var estimate: float
var metres:=.0
var seconds:=.0
var stop:=.0
var fare:=0
var quote:=0
var bonus:=0
var tip:=0
var stars:=0
var comfort:=1.
var alarm:=.0
var relief:=.0
var honks:=0
var last_horn:=-10.
var wish_done:=false
var wish_failed:=false
var wish: int
var time_limit:=0
var drop:=INF
var reaction:=""
var _best:=INF
var bet:=preload("res://taxi/wette.gd").new()
var _radio:=.0
var pause:=.0
var _rough:=.0
var _recovery:=.0
var _prior:=Vector3.INF
var _initial:=.0
var _braking:=.0
var _brake_rearm:=true

static func price(distance: float) -> int:
    return BASE+10*floori(distance*.032)

func begin(order: int,here: Vector3,distance: float) -> void:
    id=order
    _prior=here
    _initial=here.distance_to(Book.point(id))
    _best=_initial
    estimate=clampf(distance,_initial,_initial*2.35)
    quote=price(estimate)
    fare=BASE
    time_limit=ceili(distance/10.2+15.)
    wish=Book.FARES[id].wish

func horn(distance: float) -> void:
    if wish!=Book.SIGNAL or wish_done or distance>SIGNAL_RANGE or seconds-last_horn<.43: return
    if seconds-last_horn>3.5: honks=0
    honks+=1
    last_horn=seconds
    if honks>=2: _satisfied("Der zweite war genau richtig!")

func _satisfied(line: String) -> void:
    wish_done=true
    relief=2.6
    reaction=line

func track(dt: float,here: Vector3,speed: float,acceleration: float,impact: float,slide: float,boost: bool,station: String) -> void:
    var gap:=here.distance_to(Book.point(id))
    seconds+=dt
    metres+=minf(here.distance_to(_prior),dt*(absf(speed)+3.5))
    _prior=here
    _best=minf(_best,gap)
    var progress:=clampf(1.-_best/_initial,.0,1.)
    fare=price(minf(metres,estimate*(.18+.82*progress)))
    alarm=maxf(.0,alarm-dt)
    relief=maxf(.0,relief-dt)
    _rough=maxf(.0,_rough-dt)
    _recovery+=dt
    var drift:=absf(slide)>.21 and speed>7.
    if speed>8. and acceleration< -10.:
        _braking+=dt
    else:
        _braking=maxf(.0,_braking-dt*1.6)
        if _braking<=.001: _brake_rearm=true
    var brake:=_braking>.39 and _brake_rearm
    if brake: _brake_rearm=false
    if _rough<=.0 and (impact>3.4 or drift or brake):
        var loss:=clampf(.17+impact*.021,.24,.50) if impact>3.4 else (.117 if drift else .076)
        comfort=maxf(.0,comfort-loss)
        alarm=2.4
        relief=.0
        reaction="Alles okay da vorne?" if impact>3.4 else ("Sachte in die Kurve!" if drift else "Uff, die Bremse greift.")
        _rough=1.6 if drift else 1.13
        _recovery=.0
        if wish==Book.GENTLE: wish_failed=true
    elif _recovery>5. and speed>3. and speed<16. and not boost:
        comfort=minf(1.,comfort+dt*.004)
    bet.track(dt,speed,acceleration,gap)
    drop=gap
    if gap<=MAX_STOP and absf(speed)<.38:
        stop+=dt
    else: stop=.0
    if wish_done or wish_failed: return
    match wish:
        Book.SIGNAL:
            if seconds-last_horn>3.5: honks=0
        Book.MUSIC,Book.PEACE:
            var on:=station==("Radio aus" if wish==Book.PEACE else Book.station(id))
            _radio=_radio+dt if on else .0
            if _radio>=(5. if wish==Book.PEACE else 3.):
                _satisfied("So ist es gut. Danke." if wish==Book.PEACE else "Genau der Sender! Dreh ruhig auf.")
        Book.CLOCK:
            if seconds>time_limit: wish_failed=true
        Book.GLIDE:
            if boost: wish_failed=true
        Book.STOP:
            pause=pause+dt if gap>=15. and gap<=60. and absf(speed)<.38 else .0
            if pause>=3.: _satisfied("Für diesen Blick lohnt es sich.")

func ready() -> bool:
    return stop>=1.12 and metres>=minf(65.,_initial*.49)

func wish_label() -> String:
    if wish_failed: return "Extra verpasst · Fahrpreis bleibt"
    if wish_done: return "Wunsch erfüllt · +3 €"
    match wish:
        Book.CLOCK: return "Noch %d s · pünktlich ankommen"%ceili(time_limit-seconds)
        Book.STOP:
            if drop>=15. and drop<=60.: return "Aussicht · hier noch %d s halten"%ceili(3.-pause)
        Book.SIGNAL:
            if drop<=SIGNAL_RANGE:
                return "E · noch einmal kurz!" if honks>0 else "E · jetzt zweimal kurz hupen"
        Book.PEACE,Book.MUSIC:
            if _radio>.0: return "So lassen · noch %d s"%ceili((5. if wish==Book.PEACE else 3.)-_radio)
    return Book.instruction(id)

func finish(answer: int,streak: int) -> void:
    if wish in [Book.GENTLE,Book.CLOCK,Book.GLIDE]: wish_done=not wish_failed
    elif wish==Book.PRECISION: wish_done=drop<=6.
    fare=mini(quote,price(metres))
    stars=clampi(1+roundi(comfort*3.)+int(wish_done),1,5)
    tip=roundi(fare*.19*comfort*comfort*.1)*10 if comfort>=.45 else 0
    if answer>0: tip+=100
    if wish_done: tip+=300
    if bet.state==bet.WON: tip+=200
    bonus=690 if stars>=4 and (streak+1)%3==0 else 0

func total() -> int:
    return fare+bonus+tip
