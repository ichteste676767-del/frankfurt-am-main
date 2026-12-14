extends "res://fx/kontakt.gd"
## The city contact mesh is world aligned. Keep the two small stamps
## tight to the shoes even on the sloping, slightly raised stone finish.
const Station=preload("res://hbf/lage.gd")
var station: Transform3D
var inverse: Transform3D
var grade:=Basis.IDENTITY
var floor_offset:=.0
var on_ramp:=false
var at_height:=.0

func enter(frame: Transform3D,offset: float) -> void:
    station=frame
    inverse=frame.affine_inverse()
    grade=Basis(frame.basis.z,-atan(.92/8.))
    floor_offset=offset

func person(at: Vector3,figure) -> void:
    var local:=inverse*at
    on_ramp=local.x< -47.18 and local.x> -56.81
    at_height=local.y
    if local.x> -56. and local.x<.1:
        at.y+=floor_offset
    actor(figure,at)

func _stamp(p: Vector3,yaw: float,w: float,deep: float,strength: float,body: float) -> void:
    if not on_ramp:
        super._stamp(p,yaw,w,deep,strength,body)
        return
    if strength<.005 or count>=CAPACITY:
        return
    var x: float=(inverse*p).x
    p.y+=Station.floor_y(x)-at_height
    var basis_at:=Basis(Vector3.UP,yaw).scaled_local(Vector3(w,1.,deep))
    if x< -48. and x> -56.:
        basis_at=grade*basis_at
    multimesh.set_instance_transform(count,Transform3D(basis_at,p))
    multimesh.set_instance_custom_data(count,Color(strength,body,.0,1.))
    count+=1
