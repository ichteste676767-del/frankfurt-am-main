extends RefCounted
## A rush envelope and a breakable bag. Order and riding style matter,
## deadlines are tips only. A handoff is paid once, including on abort.
const WRITE_TIME:=2.15
const MAX_PASS:=7.25
const MIN_PASS:=1.8
const MAX_REACH:=4.35
const CALL:=30.
var pending:=[true,true]
var amounts:=[0,0]
var passed:=[false,false]
var priority:=0
var time:=.0
var limit:=.0
var intact:=1.
var running:=false
var on_time:=false
var distance:=.0
var first:=-1
var letter:=false
var can_write:=false
var writing:=.0
var credit:=0
var stamped:=0
var armed:=-1
var call_time:=.0
var message:=""
var feedback:=.0
var hold:=.0
var _last_air:=.0
var _last_shock:=.0
var _last_travel:=.0
var _safe:=.0

func _init(length:float,already:float) -> void:
    limit=ceilf(10.+length/5.45)
    _last_travel=already

func tell(words:String,how_long:=2.) -> void:
    message=words
    feedback=how_long

func _jolt(amount:float,reason:String) -> void:
    if not pending[1] or intact<=.0 or _safe>.0: return
    _safe=.86
    intact=maxf(.0,intact-amount)
    tell("%s   ·   Paket %d %%"%[reason,roundi(intact*100.)])

func ride(dt:float,motion,riding:bool) -> void:
    _safe=maxf(.0,_safe-dt)
    feedback=maxf(.0,feedback-dt)
    call_time=maxf(.0,call_time-dt)
    if call_time<=.0: armed=-1
    if running:
        time+=dt
        if pending[0] and time>=limit and time-dt<limit:
            tell("Eilbonus weg · Porto bleibt",3.1)
    if not riding:
        armed=-1
        hold=.0
        _last_travel=.0
        _last_air=.0
        return
    var moved:float=motion.travel-_last_travel
    _last_travel=motion.travel
    distance+=clampf(moved,.0,dt*20.)
    running=running or distance>.55
    if motion.airborne<.02 and _last_air>.33:
        _jolt(.34,"Harte Landung")
    _last_air=motion.airborne
    var impact:float=motion.shock
    if impact>maxf(.27,_last_shock+.04):
        _jolt(clampf(impact*.73,.20,.63),"Stoß")
    _last_shock=impact

func signal_hand(i:int) -> void:
    priority=i
    armed=i
    call_time=6.5
    feedback=.0

func give(i:int,speed:float) -> int:
    if not pending[i]: return 0
    pending[i]=false
    passed[i]=speed>=MIN_PASS and speed<=MAX_PASS and armed==i
    armed=-1
    feedback=.0
    if i==0: on_time=time<=limit
    # Whole euros. Everyone receives the base fee, even after a mishap.
    var amount:=6+(4 if on_time else 0) if i==0 else 6+roundi(4.*intact)
    if passed[i]: amount+=3
    if first<0:
        first=i
        priority=1-i
        can_write=true
    else:
        can_write=false
        if letter: amount+=5
        if passed[0] and passed[1]: amount+=2
        stamped=int(on_time)+int(intact>.99)+int(letter or passed[0] and passed[1])
    amounts[i]=amount
    credit+=amount
    return amount

func write(dt:float,speed:float,range_m:float) -> bool:
    if not can_write: return false
    if range_m>6.2:
        can_write=false
        writing=.0
        return false
    if range_m>4.9 or speed>1.14:
        writing=maxf(.0,writing-dt*1.6)
        return false
    writing+=dt
    if writing<WRITE_TIME: return false
    can_write=false
    letter=true
    return true
