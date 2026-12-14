extends "res://humans/human.gd"

# The same skeleton transitions between walking, treading water, swimming
# breaststroke, and stepping onto a landing. The waterline stays at neck
# level as the torso tips forward. All chains keep their measured lengths.
var water_blend := .0
var swimming_power := .0
var stroke := .0
var climbing := false
var ascent := .0
var root_level := .0
var jump_weight := .0
var _arms := []
var _legs := []
var stage_prop

func _indices() -> void:
    for side in ["Left","Right"]:
        var fingers: Array[int] = []
        for j in model.bones.size():
            if model.bones[j].begins_with(side+"Finger"):
                fingers.append(j)
        _arms.append([slots[side+"Arm"],slots[side+"ForeArm"],slots[side+"Hand"],fingers])
        _legs.append([slots[side+"UpLeg"],slots[side+"Leg"],slots[side+"Foot"],[slots[side+"ToeBase"]]])

func adjust_pose(_pose: Array[Transform3D]) -> void:
    if jump_weight > .0:
        # The captured jump already contains a vertical trajectory. Remove
        # only that component; CharacterBody3D supplies the ballistic path.
        var excess := maxf(.0,matrices[0].origin.y-.521*height)*jump_weight
        for j in matrices.size():
            matrices[j].origin.y -= excess
    if water_blend <= .0001 and not climbing:
        if stage_prop and stage_prop.selected>=0:
            if _arms.is_empty():
                _indices()
            stage_prop.apply(self)
        return
    if _arms.is_empty():
        _indices()
    var base := matrices.duplicate()
    if climbing:
        _climb()
    else:
        _swim()
    var blend := water_blend
    if climbing:
        blend = smoothstep(.0,.115,ascent)*(1.-smoothstep(.705,.884,ascent))
    if blend<.99999:
        for j in matrices.size():
            matrices[j] = base[j].interpolate_with(matrices[j],blend)

func _swim() -> void:
    var p := fposmod(stroke,1.)
    var speed := swimming_power
    var drive := smoothstep(.42,.82,p)*(1.-smoothstep(.83,1.,p))
    var relax := .5-.5*cos(TAU*p)
    var roll := sin(TAU*p+.13)*(.077-.056*speed)
    var pitch := lerpf(.18,1.008,speed)+.086*sin(p*TAU+1.6)*speed
    var orient := Basis.from_euler(Vector3(pitch,0.,roll))
    var k := height/1.82
    var target := Vector3(0.,1.217+.028*cos(p*TAU-.86)+.021*drive,0.)
    var pivot := matrices[0].origin
    var origin := target-orient*(matrices[5].origin-pivot)
    origin.z = -.1*speed
    var full := Transform3D(orient,origin-orient*pivot)
    for j in matrices.size():
        matrices[j] = full*matrices[j]
    # Keep the face clear of the surface as the trunk flattens.
    matrices[4].basis = Basis(Vector3.RIGHT,-pitch*.46)*matrices[4].basis
    matrices[5].basis = Basis(Vector3.RIGHT,-pitch*.97+.043*sin(p*TAU))*matrices[5].basis
    for side in 2:
        var sign_x := 1. if side==0 else -1.
        var root: Vector3 = matrices[_arms[side][0]].origin
        var hip: Vector3 = matrices[_legs[side][0]].origin
        var reach := smoothstep(.0,.32,p)*(1.-smoothstep(.56,.96,p))
        var back := smoothstep(.13,.5,p)*(1.-smoothstep(.54,.89,p))
        var sweep := Vector3(sign_x*(-.091+.497*reach),-.08-.212*back,.54-.637*back)
        var treading := Vector3(sign_x*(.389+.058*sin(p*TAU)),-.199-.056*cos(p*TAU),.179+.184*sin(p*TAU+.42))
        var dst := root+treading.lerp(sweep,speed)*k
        _chain(_arms[side],dst,Vector3(sign_x*.51,-.78,-.29))
        var frog := smoothstep(.25,.57,p)*(1.-smoothstep(.62,.95,p))
        var paddle := Vector3(sign_x*(.02+.31*frog),-.347+.21*frog,-.733+.41*frog)
        var hold := Vector3(sign_x*(.119+.093*relax),-.70+.068*sign_x*sin(p*TAU),.03+.132*sign_x*cos(p*TAU))
        _chain(_legs[side],hip+hold.lerp(paddle,speed)*k,Vector3(.58*sign_x,-.33-.58*speed,1.-.86*speed))

func _height_on_ladder(shift: float,side: int) -> Vector2:
    # Mainkai rungs are placed 30.8 cm apart. The left foot, for
    # instance, plants every second rung rather than sliding up the wall.
    var phase := fposmod((root_level+shift)/.616-.5*side,1.)
    var lift := smoothstep(.508,.935,phase)
    return Vector2(.616*(lift-phase),sin(PI*lift))

func _climb() -> void:
    var h := height/1.82
    var vault := smoothstep(.571,.781,ascent)
    var tilt := Basis(Vector3.RIGHT,.12+.184*vault)
    var pivot := matrices[0].origin
    var full := Transform3D(tilt,pivot-tilt*pivot+Vector3(0.,-.017-.039*vault,-.064))
    for j in matrices.size():
        matrices[j] = full*matrices[j]
    matrices[5].basis = Basis(Vector3.RIGHT,-.31+.278*vault)*matrices[5].basis
    for side in 2:
        var s := 1. if side==0 else -1.
        var grip := _height_on_ladder(1.799*h+.123,side)
        var foot := _height_on_ladder(.491*h-.006,1-side)
        var palm := Vector3(.178*s,1.799*h+grip.x,.454-.104*grip.y)
        var ankle := Vector3(.106*s,.491*h+foot.x,.321-.066*foot.y)
        var rail := smoothstep(-1.73,-1.05,root_level)
        palm.x = lerpf(palm.x,.31*s,rail)
        palm.y = lerpf(palm.y,minf(1.58*h,.77-root_level),rail)
        palm.z -= .085*vault
        _chain(_arms[side],palm,Vector3(.32*s,-.93,-.33))
        _chain(_legs[side],ankle,Vector3(.119*s,.0,1.0))
