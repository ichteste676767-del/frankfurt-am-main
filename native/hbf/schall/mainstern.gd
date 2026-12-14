extends RefCounted
## The mechanical score follows track position, wheel speed and the actual
## plug-door stroke. Sitting in a parked coach never replays the arrival.
const Bank = preload("res://hbf/schall/bank.gd")
const RAIL := 3.68
const AXLES := [4.57, 7.03, 21.31, 23.77]
const JOINTS := [-215.2, -196.9, -167.1, -158.4, -124.6, -104.8]

var _last_x := -INF
var _speed := .0
var _opening := 1.
var _impact := 0
var _vented := false
var _parked := true
var _seated := false
var _inside := .0
var _train: Bank

func _init(bank: Bank) -> void:
    _train = bank

func reset() -> void:
    _last_x = -INF
    _speed = .0
    _opening = 1.
    _impact = 0
    _vented = false
    _parked = true
    _seated = false
    _inside = .0

func arrival() -> void:
    _parked = false
    _opening = .0

# The player may already be walking down the aisle while the camera
# is still outside, or be in the hand-off from the seat to the platform.
func cover(dt: float, p: Vector3, nose: float, opening: float, riding: bool) -> float:
    var along := nose-p.x
    var distance := minf(absf(along-8.5), absf(along-21.5))
    var aisle := smoothstep(1.76, 2.75, p.z) * (1.-smoothstep(4.98, 5.38, p.z))
    aisle *= smoothstep(3., 6., along) * (1.-smoothstep(24., 26., along))
    if riding and p.z >= 2.65:
        aisle = 1.
    var aperture := opening * (1.-smoothstep(.72, 4.93, distance))
    var inside := aisle * (1.-opening*.16-.54*aperture)
    _inside = inside if not is_finite(_last_x) else lerpf(_inside, inside, 1.-exp(-dt*12.))
    return _inside

func _joints(x: float, v: float, level: float) -> void:
    if not is_finite(_last_x) or v < .38 or x <= _last_x or x-_last_x > 5.:
        return
    for joint: float in JOINTS:
        if joint < _last_x-24. or joint > x-4.:
            continue
        for offset: float in AXLES:
            if _last_x < joint+offset and x >= joint+offset:
                var side := .705 if _impact%2 == 0 else -.705
                var key := "stoss"+str(_impact%3)
                var gain := level * (.14 + .105*smoothstep(1.,9.,v))
                var pitch := .79 + .18*smoothstep(.0,10.,v) + .019*(_impact%5)
                _train.hit(key,Vector3(joint,.39,RAIL+side),gain,32.,pitch)
                _impact += 1

func _chair(p: Vector3, nose: float, riding: bool) -> void:
    # The avatar goes from the aisle to either window. Watch that real
    # lateral movement, not an input key or a guessed animation time.
    var side := absf(p.z-RAIL)
    if not riding:
        _seated = false
    elif not is_finite(_last_x):
        _seated = side > .65
    elif nose-p.x > 10.8 and nose-p.x < 17.45:
        if _seated and side < .823:
            _seated = false
            _train.hit("mantel",p+Vector3.UP*.94,.098,4.7)
        elif not _seated and side > .89:
            _seated = true
            _train.hit("polster",p+Vector3.UP*.57,.135,4.9)

func tick(p: Vector3, nose: float, speed: float, opening: float, level: float, riding: bool) -> void:
    _chair(p,nose,riding)
    var v := maxf(.0, speed)
    var moving := smoothstep(.0, .62, v)
    var pace := clampf(v/10.1,.0,1.14)
    var power := sqrt(pace)
    var bogie := Vector3(clampf(p.x,nose-144.,nose-5.8),.54,RAIL)
    var dist := p.distance_to(bogie)
    var near := (1.-smoothstep(12.,42.,dist)) / (1. + .11*maxf(.0,dist-2.7))
    var wheels := near*level*moving
    var fan := bogie+Vector3(.0, 3.12, .0)
    var door := Vector3(nose - (8.5 if p.x > nose-15. else 21.5),1.87,2.18)
    var door_range := (1.-smoothstep(12.,28.,door.distance_to(p))) / (1.+.067*p.distance_to(door))

    _train.loop("luefter", near*level*(.118-.046*_inside), .94 + .067*pace, fan)
    _train.loop("lauf", wheels*(.073+.165*_inside)*(.29+.71*power), .594+.434*pace, Vector3.INF, 13.)
    # The overhead transverse steelwork is spaced at 14.375 m. The
    # reflected rail band swells briefly beneath each passing bay.
    var dx := absf(wrapf(bogie.x+58.+7.1875,.0,14.375)-7.1875)
    var steel := 1.+.47*(1.-smoothstep(.0,2.1,dx))
    _train.loop("schiene", wheels*(.13-.065*_inside)*power*steel, .54+.485*pace, bogie, 12.)
    var charge := smoothstep(.55, 2.26, v) * (1. + .32*(1.-smoothstep(4.,8.,v)))
    _train.loop("umrichter", wheels*.148*charge, .276+.735*pace, bogie, 14.)
    var disc := (1.-smoothstep(2.74,7.63,v)) * smoothstep(.0,.32,v)
    _train.loop("bremse", near*level*disc*(.236-.061*_inside), .963+.077*pace, bogie, 20.)

    if v > .1:
        _parked = false
    _joints(nose,v,level)
    if not _parked:
        if not _vented and _speed > .41 and v <= .41:
            _train.hit("ventil",bogie+Vector3(-1.,.51,-.89),.331,31.)
            _vented = true
        if _speed > .0 and v <= .001:
            _train.hit("halt",bogie,.326,31.)
            _parked = true
    # Gate initialisation as well as both edges. A warp with doors open
    # has no edge, and a long frame can cross the entire stroke in one go.
    if is_finite(_last_x):
        if _opening <= .001 and opening > .001:
            _train.hit("riegel",door,.389,29.)
        if _opening < .96 and opening >= .96:
            _train.hit("anschlag",door,.329,25.)
    var stroke := sqrt(maxf(.0,4.*opening*(1.-opening)))
    _train.loop("schieber",level*.234*stroke*door_range,.76+.289*stroke,door,23.)
    _last_x = nose
    _speed = v
    _opening = opening
