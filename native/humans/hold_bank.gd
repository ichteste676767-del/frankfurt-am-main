extends RefCounted

## Shared read-only stream. Distances are in metres, headings about +Y.
## Only the shortlist is quantized. The second pass scores the exact request
## and the full current sample, including the phase of each foot.
const Packed = preload("res://packed.gd")
const PATH := "res://content/hold/hold.bank"

var header: Dictionary
var q: PackedVector4Array
var root: PackedVector4Array
var support: PackedVector4Array
var motion: PackedVector4Array
var ahead: PackedVector4Array
var heading: PackedVector2Array
var feet: PackedVector4Array
var pose: PackedVector4Array
var velocity: PackedVector4Array
var index: PackedInt32Array
var speeds: PackedFloat32Array
var turns: PackedFloat32Array
var offsets: PackedInt32Array
var divisions: PackedInt32Array
var count: int
var hz: float
var width: int

func _init() -> void:
    var stream := Packed.new(PATH)
    header = stream.header
    assert(header.version == 1)
    q = stream.next()
    root = stream.next()
    support = stream.next()
    motion = stream.next()
    ahead = stream.next()
    heading = stream.next()
    feet = stream.next()
    pose = stream.next()
    velocity = stream.next()
    index = stream.next()
    speeds = PackedFloat32Array(header.grid.speeds)
    turns = PackedFloat32Array(header.grid.turns)
    offsets = PackedInt32Array(header.grid.offsets)
    divisions = PackedInt32Array(header.grid.divisions)
    count = int(header.grid.count)
    hz = float(header.hz)
    width = header.bones.size()
    assert(stream.done() and width == 22 and hz == 60.0)
    assert(q.size() == header.count*width and motion.size() == header.count)

static func _nearest(values: PackedFloat32Array, x: float) -> int:
    var i := values.bsearch(x)
    if i == 0:
        return 0
    if i == values.size() or values[i]-x > x-values[i-1]:
        return i-1
    return i

func _cell(direction: Vector2, yaw: float, mode: int) -> int:
    var s := _nearest(speeds, direction.length())
    var d := posmod(roundi(atan2(direction.x,direction.y)*divisions[s]/TAU),divisions[s])
    var t := _nearest(turns, yaw)
    return (offsets[s]+(d*turns.size()+t)*3+mode)*count

func take(frame: int) -> String:
    if frame >= 0:
        for clip in header.takes:
            if frame < int(clip.start + clip.count):
                return clip.name
    return ""

func choose(current: int, v: Vector2, wish: Vector2, yaw: float, variation: int, last_start: int) -> int:
    var speed := v.length()
    var goal := wish.length()
    var mode := 1 if goal-speed > .46 else 2 if speed-goal > .38 else 0
    var intent := wish if mode == 1 else v if mode == 2 else v.lerp(wish,.62)
    var launching := current < 0 and speed < .7 and mode == 1
    if launching:
        intent = intent.limit_length(4.05)
    if mode == 0:
        # Long sprints sit close to the recording's speed limit. Resolve
        # the remaining difference with cadence instead of seeking the
        # very fastest few frames anew at each footfall.
        v = v.limit_length(5.48)
        wish = wish.limit_length(5.48)
        # A small jog cadence adjustment keeps a short-legged actor within
        # the recorded jog range before entering the sprint take.
        var stride := 1.-.045*smoothstep(2.4,3.2,speed)*(1.-smoothstep(3.43,4.12,speed))
        v *= stride
        wish *= stride
        intent *= stride
        speed = v.length()
    var first := _cell(intent,yaw,mode)
    # Integrate the proposed turn around +Y at 200 and 550 ms. Opposite
    # directions at speed may represent a pivot, not a backwards sprint.
    var a := v.lerp(wish,.43).rotated(-yaw*.10)
    var b := v.lerp(wish,.78).rotated(-yaw*.275)
    if launching:
        a = v.lerp(wish,.24)
        b = v.lerp(wish,.54)
    elif goal < .21 and mode == 2:
        # The controller brakes at 19.8 m/s². Do not query another full
        # stride when the character has only half a step left to travel.
        a = v*clampf(speed*.129,.19,.61)
        b = v*clampf(speed*.047,.07,.27)
    var target := Vector4(a.x,a.y,b.x,b.y)
    var target_heading := Vector2(yaw*.20,yaw*.55)
    var pivot := smoothstep(.27,1.34,absf(yaw))*(1.-smoothstep(.15,.55,speed))
    var previous := maxi(0,current)
    var last_feet := feet[previous]
    var last_pose := pose[previous]
    var last_velocity := velocity[previous]
    var last_contact := support[previous]
    var best := INF
    var choice := -1
    # Count the current continuation first, even when it isn't in the cell.
    # This reduces unnecessary edits through the middle of a matching step.
    for i in range(-1,count):
        var f := current if i < 0 else index[first+i]
        if f < 0:
            continue
        if i >= 0 and current >= 0 and absi(f-current) < 14:
            continue
        var now := motion[f]
        if now.w < 12.0:
            continue
        # Small cadence differences are cheaper than a mid-step switch.
        var timing := clampf(speed/now.z,.89,1.17) if mode == 0 and now.z>.42 else 1.
        var delta := ahead[f]*timing-target
        var angle := heading[f]*timing-target_heading
        var cost := 1.15*(Vector2(now.x,now.y)*timing).distance_squared_to(v)+5.*(timing-1.)*(timing-1.)
        cost += 1.75*(delta.x*delta.x+delta.y*delta.y)+1.4*(delta.z*delta.z+delta.w*delta.w)
        cost += 3.6*angle.x*angle.x+1.23*angle.y*angle.y
        if mode != 0:
            cost *= .46
        if mode == 2 and goal < .21:
            var landing := feet[f+mini(10,int(now.w))]
            var reach := maxf(.0,maxf(landing.y,landing.w)-.28)
            cost += 14.*reach*reach
        if cost >= best:
            continue
        if pivot>.001:
            # Distinguish a real pivot from a head / torso turn over two
            # planted feet. An actual weight transfer must follow the turn.
            var planted := 0.
            for j in range(0,21,5):
                var contact := support[f+mini(j,int(now.w))]
                planted += minf(contact.x,contact.y)
            cost += pivot*planted*.045
        if i >= 0:
            if current >= 0:
                # Avoid hard-looping one identical stride in a sustained sprint.
                if absi(f-last_start)<16 and speed>3.9:
                    cost += .115
                var stance := support[f]-last_contact
                cost += .193+.062*minf(4.,speed)
                cost += 2.45*feet[f].distance_squared_to(last_feet)
                cost += 1.12*pose[f].distance_squared_to(last_pose)
                cost += .018*velocity[f].distance_squared_to(last_velocity)
                cost += .16*(stance.x*stance.x+stance.y*stance.y)
                var overlap := mini(6,int(motion[current].w))
                cost += 2.67*feet[f+overlap].distance_squared_to(feet[current+overlap])
                cost += .77*pose[f+overlap].distance_squared_to(pose[current+overlap])
                # Penalize opposite upper body twists that can otherwise
                # match nearly identical airborne leg positions.
                var dot := q[f*width+3].dot(q[previous*width+3])
                cost += 1.31*maxf(0.,1.-dot*dot)
            else:
                # A first step should be attainable from the existing stance.
                var start := feet[f]
                cost += (.94 if launching else .45)*(start.y*start.y+start.w*start.w)
                if launching:
                    cost += (2.-support[f].x-support[f].y)*.21
            if variation != 0:
                cost += float((f*739+variation*311)%1021)*.000039
        if cost < best:
            best = cost
            choice = f
    return choice
