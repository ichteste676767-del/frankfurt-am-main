extends RefCounted

## Player-only layer. Preserve fixed grips and contact work. A separate
## phone pose can still take either hand and release to the current step.
const Hand=preload("res://humans/handspiel_hand.gd")
const FREE:=["stand","stroll","walk","quickwalk","jog","run2","run"]
const WINDOW:=.145
var _actor:WeakRef
var _left:Hand
var _right:Hand
var _gain:=1.
var _age:=INF
var _fixed:=false

func _init(actor) -> void:
    _actor=weakref(actor)
    _left=Hand.new(actor,true)
    _right=Hand.new(actor,false)

func clear() -> void:
    if _gain<=.0 and not is_finite(_age): return
    _gain=.0
    _age=INF
    _fixed=false
    _left.clear()
    _right.clear()

func _reserved(h) -> bool:
    return not h or h.lock_pose or h.impact_pose or h.left_loaded or h.carrying>.001 or h.finish_step>.0 or (
        "stage_prop" in h and (h.climbing or h.water_blend>.001 or h.jump_weight>.001 or (h.stage_prop and h.stage_prop.selected>=0)))

func release(h,dt:float) -> void:
    if not is_finite(_age): return
    # Never carry a correction into a fixed grip or a contact pose.
    if _reserved(h) or h.clip not in ["wave","nod","talk","talk2","laugh","shrug"]:
        clear()
        return
    var window:=minf(WINDOW,h._fade_duration)
    var first:=_age<=.0
    _age+=dt
    if _age>=window or h.clock-h._fade_start>=h._fade_duration:
        clear()
        return
    var amount:=1.-smoothstep(.0,window,_age)
    _left.release(h.matrices,amount,first,dt)
    _right.release(h.matrices,amount,first,dt)

func apply(pose:Array[Transform3D],dt:float,speed:float,spin:float,exertion:float,free:bool) -> void:
    if not free and not is_finite(_age): return
    var h=_actor.get_ref()
    if _reserved(h) or h.clip not in FREE:
        clear()
        return
    if _age>.0 and is_finite(_age): _gain*=1.-smoothstep(.0,WINDOW,_age)
    _age=.0
    # The controller changes its torso balance on the camera-lock tick.
    # Keep the swing through that sample, then fade on the new heading.
    if free or _fixed:
        _gain=move_toward(_gain,1. if free else .0,dt/WINDOW)
    _fixed=not free
    if _gain<=.0:
        clear()
        return
    var weight:=smoothstep(.0,1.,_gain)
    var take:=smoothstep(.0,1.,h.hold.weight) if h.hold else .0
    _left.apply(pose,dt,speed,spin,exertion,weight,take)
    _right.apply(pose,dt,speed,spin,exertion,weight,take)
