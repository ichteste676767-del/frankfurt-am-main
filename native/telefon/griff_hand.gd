extends RefCounted
## A contact pose in phone coordinates. The two scans have different
## wrists, thumb lengths and palm widths. Calibrate once from the bind
## pose, independent of which walk cycle the player opened the phone in.
const Human=preload("res://humans/human.gd")
var side:float
var chain:Array
var collar:int
var wrist:int
var rest:Array[Transform3D]=[]
var finger:Array[Transform3D]=[]
var grip:Transform3D
var palm_basis:Basis
var pad:=Vector3.ZERO
var _axes:=PackedVector3Array()
var _length:=PackedFloat32Array()
var _reach:float
var _twist:=.0
var _pole:=.0
var _roll:=Quaternion.IDENTITY
var _bend_set:=false
var _slim:bool

func _init(h:Human,right:bool) -> void:
    side=1. if right else -1.
    _slim=h.person_id=="jessi"
    var prefix:="Right" if right else "Left"
    collar=h.slots[prefix+"Shoulder"]
    wrist=h.slots[prefix+"Hand"]
    _reach=h._arm_offset[wrist].length()+h._arm_offset[wrist-1].length()
    # No extra phantom bones. The base of each finger is rigid in the
    # palm. Both interphalangeal joints rotate about their own pivots.
    chain=[wrist-2,wrist-1,wrist,[]]
    var bind:=h.model.inverse
    var centre:=h._arm_offset[wrist+7].lerp(h._arm_offset[wrist+10],.5)
    var z:=centre.normalized()
    var x:=(h._arm_offset[wrist+4]-h._arm_offset[wrist+13]).slide(z).normalized()
    var local:=Basis(x,z.cross(x),z).transposed()
    var palm:=local*bind[wrist].basis.orthonormalized()
    for i in 15:
        var j:=wrist+1+i
        var b:=palm*bind[j].basis.orthonormalized().transposed()
        var p:=local*h._arm_offset[j] if i%3==0 else rest[i-1]*h._arm_offset[j]
        rest.append(Transform3D(b,p))
        # Last phalanx to the centre of its fleshy pad, not the nail.
        var axis:=b*h._arm_offset[j+1] if i%3!=2 else rest[i-1].basis*h._arm_offset[j]
        _axes.append(axis.normalized())
        _length.append(axis.length() if i%3!=2 else (.016 if _slim else .020) if i==2 else .013)
    # The left fingertips sit across the supporting fingers, one finger
    # thickness farther from the glass. Stagger the two thumbs as well.
    x=Vector3(.34*side,.83,.44).normalized()
    z=Vector3(-.46*side,.63,-.50).slide(x).normalized()
    var frame:=Basis(x,z.cross(x),z)
    palm_basis=frame
    var centre_at:=Vector3(.050 if _slim else .053,-.023,-.019)
    if not right: centre_at=Vector3(-.042 if _slim else -.045,-.013,-.034)
    grip=Transform3D(frame*local,centre_at-frame.z*centre.length())
    finger.resize(15)
    for i in 15:
        finger[i]=Transform3D(frame*rest[i].basis,grip.origin+frame*rest[i].origin)
        _axes[i]=frame*_axes[i]
    for i in 4:
        _wrap(i)
    thumb(Vector3(.023*side,-.018,.027))

func _point(i:int,ray:Vector3) -> void:
    # Each incoming direction starts from the same reference basis.
    var rest_basis:=palm_basis*rest[i].basis
    finger[i].basis=Basis(Quaternion(_axes[i],ray.normalized()))*rest_basis
    var end:=finger[i].origin+ray.normalized()*_length[i]
    if i%3!=2:
        finger[i+1].origin=end
    elif i==2:
        pad=end

func _wrap(n:int) -> void:
    var i:=3+3*n
    var p:=finger[i].origin
    var height:=(-.014 if side>0. else -.034)+(.002 if _slim else .0)
    var depth:float=[.015,.009,.006,.003][n]
    var dy:float=[.111,.048,.077,.096][n]
    # Pad thickness is measured on the skinned scan. The index and
    # little finger are thinner than the middle finger on both hands.
    var offset:=.0
    if side>.0:
        offset=([.004,-.0001,.002,.006] if _slim else [.0026,-.0006,.002,.004])[n]
    var slope:=clampf((height-depth-p.z)/_length[i],-.81,.08)
    var first:=Vector3(-side*sqrt(1.-slope*slope),dy,slope)
    _point(i,first)
    var dz:=height-finger[i+1].origin.z
    _point(i+1,Vector3(-side*_length[i+1],dy*_length[i+1],dz*.56))
    _point(i+2,Vector3(-side*_length[i+2],dy*_length[i+2],height+offset-finger[i+2].origin.z))

func thumb(target:Vector3) -> void:
    var start:=finger[0].origin
    var aim:=start.direction_to(target)
    var out:=Vector3(.28*side,.54,1.).slide(aim).normalized()
    var joint:=target-(aim-out*.54).normalized()*_length[2]
    var axis:=start.direction_to(joint)
    var a:=_length[0]
    var b:=_length[1]
    var d:=clampf(start.distance_to(joint),absf(a-b)+.002,a+b-.0004)
    var u:=(a*a-b*b+d*d)/(.000001+2.*d)
    var v:=sqrt(maxf(.0,a*a-u*u))
    _point(0,axis*u+out.slide(axis).normalized()*v)
    _point(1,start+axis*d-finger[1].origin)
    _point(2,target-finger[2].origin)

func pose(h:Human,phone:Transform3D,w:float) -> void:
    if w<.0001:
        _bend_set=false
        _roll=Quaternion.IDENTITY
        _twist=.0
        return
    var p:=h.matrices
    var upper:=wrist-2
    var elbow:=wrist-1
    var old_wrist:=p[wrist]
    var natural:=p[elbow].basis.transposed()*old_wrist.basis
    var aim:=phone*grip
    var goal:=old_wrist.origin.lerp(aim.origin,w)
    goal+=Vector3(-.145*side,.11,.14)*(w*(1.-w))
    if side<.0 and w<1.:
        # Come around the rim, then slide the fingertips onto the back
        # of the other hand. A straight wrist path cuts through the case.
        goal+=phone.basis*Vector3(-.95,.14,-.27)*(w*w*(1.-w))
    # Lead with the clavicle. Roll the shoulder blade forward a little
    # farther if the incoming gait has retracted that shoulder.
    var clavicle:=p[upper].origin-p[collar].origin
    var reach:=clampf((goal.distance_to(p[upper].origin)-_reach+.082)*6.,.0,.38)
    var shrug:=Basis(Vector3.UP,side*w*(.194+reach))
    var shift:=shrug*clavicle-clavicle
    p[collar].basis=shrug*p[collar].basis
    var old_axis:=p[upper].origin.direction_to(old_wrist.origin)
    var old_plane:=(p[elbow].origin-p[upper].origin).slide(old_axis).normalized()
    for j in range(upper,wrist+1):
        p[j].origin+=shift
    var ray:=p[upper].origin.direction_to(goal)
    var prior:=(Basis(Quaternion(old_axis,ray))*old_plane).slide(ray).normalized()
    var pole:=Vector3(-.45*side,-1.,-.53).slide(ray).normalized()
    if prior.is_zero_approx(): prior=pole
    if pole.is_zero_approx(): pole=prior
    var arc:=prior.signed_angle_to(pole,ray)
    _pole=arc if not _bend_set else _pole+angle_difference(_pole,arc)
    _bend_set=true
    h._chain(chain,goal,prior.rotated(ray,_pole*smoothstep(.0,.85,w)))
    # Distribute pronation along the forearm. Keep the interpolation
    # hemisphere across a change of gait or a quick reversal of the draw.
    var q:=(aim.basis*p[wrist].basis.inverse()).orthonormalized().get_rotation_quaternion()
    if q.dot(_roll)<.0: q=-q
    _roll=q
    p[wrist].basis=aim.basis if w>=.99999 else Basis(Quaternion.IDENTITY.slerpni(q,w))*p[wrist].basis
    var fore:=p[elbow].origin.direction_to(p[wrist].origin)
    var diff:=(p[wrist].basis*(p[elbow].basis*natural).inverse()).orthonormalized().get_rotation_quaternion()
    var spin:=2.*atan2(fore.dot(Vector3(diff.x,diff.y,diff.z)),diff.w)
    _twist+=angle_difference(_twist,spin)
    p[elbow].basis=Basis(fore,.67*clampf(_twist,-2.16,2.16))*p[elbow].basis
    var from:=old_wrist.affine_inverse()
    var to:=grip.affine_inverse()
    for i in 15:
        var j:=wrist+1+i
        var joint:=to*finger[i]
        if w>=.99999:
            p[j]=p[wrist]*joint
        else:
            var prev:=from*p[j]
            var basis:=prev.basis.slerp(joint.basis,w)
            var parent:=wrist if i%3==0 else j-1
            p[j]=Transform3D(p[wrist].basis*basis,p[parent]*h._arm_offset[j])
