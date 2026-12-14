extends RefCounted
const Actor = preload("res://humans/swimmer.gd")
const Line = preload("res://world/tram.gd")
## Reach for the real suspended handle. The same hinge angle drives the
## rendered handle and the palm. Arm and finger lengths come from the
## player's current skeleton, so there is no Kaan-sized reach for Jessi.
var weight := .0
var hold_error := INF
var finger_error := INF
const RADIUS := [.029,.026,.027,.026,.0245]

func reset() -> void:
    weight = .0
    hold_error = INF
    finger_error = INF

func apply(actor: Actor,line: Line,t: Transform3D,door: int,dt: float,available: bool) -> void:
    if weight<=.0001 and (not available or door==3):
        reset()
        return
    if actor._arms.is_empty():
        actor._indices()
    var ids: Array = actor._arms[1]
    var hand: int = ids[2]
    var pose: Array[Transform3D] = actor.matrices
    var joint: int = ids[0]
    var elbow: int = ids[1]
    var origin := pose[joint].origin
    var target := actor.global_transform.affine_inverse()*t
    var pole := target*line.grip_position(door)
    var palm := Basis(target.basis.z,.556)
    var wrist := pole-palm*target.basis.x*(actor.height*.049)+target.basis.y*.033+target.basis.z*.009
    var reach := origin.distance_to(pose[elbow].origin)+pose[elbow].origin.distance_to(pose[hand].origin)
    # Elevate the clavicle before reaching up. Solve the shoulder angle
    # against the actual upper/forearm lengths, with a little elbow flex
    # left to absorb braking. A short passenger needn't stretch a bone.
    var shoulder: int = actor.slots.RightShoulder
    var hinge := pose[shoulder].origin
    var collar := origin-hinge
    var toward := wrist-hinge
    var span := maxf(.001,2.*collar.length()*toward.length())
    var cosine := (collar.length_squared()+toward.length_squared()-pow(reach-.012,2.))/span
    var raise := clampf(collar.angle_to(toward)-acos(clampf(cosine,-1.,1.)),.063,.555)
    var about := collar.cross(toward).normalized()
    if about.is_zero_approx():
        about = Vector3.BACK
    var raised := hinge+Basis(about,raise)*collar
    var forward := target.basis.x.dot(Vector3.BACK)
    var can := available and door!=3 and forward>.64 and wrist.distance_to(raised)<reach+.001
    weight = move_toward(weight,1. if can else .0,dt*(2.27 if can else 4.3))
    hold_error = INF
    finger_error = INF
    if weight<.0001:
        return
    var lift := smoothstep(.0,1.,weight)
    var tilt := Basis(about,raise*lift)
    var elevate := Transform3D(tilt,hinge-tilt*hinge)
    for j in [shoulder,joint,elbow,hand]:
        pose[j] = elevate*pose[j]
    for j in ids[3]:
        pose[j] = elevate*pose[j]
    var draw := pose[hand].origin.lerp(wrist,lift)
    draw.z += .119*sin(lift*PI)
    actor._chain(ids,draw,Vector3(-.73,-1.,-.28))
    # Align the knuckles along the horizontal grip, palm down. Rotate the
    # whole finger fan about the wrist before closing it around the rubber.
    var old := pose[hand]
    var axis: Vector3 = (pose[actor.slots.RightFinger1].origin-pose[actor.slots.RightFinger4].origin).normalized()
    var fingers: Vector3 = ((pose[actor.slots.RightFinger2].origin+pose[actor.slots.RightFinger3].origin)*.5-old.origin).slide(axis).normalized()
    var knuckles := Basis(axis,fingers.cross(axis),fingers)
    var desired := palm*Basis(-target.basis.z,target.basis.y,target.basis.x)
    var roll := Basis.IDENTITY.slerp((desired*knuckles.transposed()).orthonormalized(),smoothstep(.19,.99,lift))
    # Pronation happens in the forearm. Sharing its axial component
    # keeps the sleeve open instead of twisting the entire cuff at the hand.
    var forearm := (pose[hand].origin-pose[elbow].origin).normalized()
    var q := roll.get_rotation_quaternion()
    var twist := wrapf(2.*atan2(Vector3(q.x,q.y,q.z).dot(forearm),q.w),-PI,PI)
    pose[elbow].basis=Basis(forearm,clampf(twist*.82,-1.92,1.92))*pose[elbow].basis
    pose[hand].basis = roll*old.basis
    var move := pose[hand]*old.affine_inverse()
    for i in ids[3]:
        pose[i] = move*pose[i]
    _grasp(pose,ids[3],target.basis,pole,smoothstep(.72,1.,lift))
    if weight>.999:
        hold_error = wrist.distance_to(pose[hand].origin)
    for i in range(shoulder,actor.slots.LeftUpLeg):
        RenderingServer.skeleton_bone_set_transform(actor.skeleton,i,pose[i]*actor.model.inverse[i])

# Close each phalanx on a tangent to the cylindrical grip. Rotate the
# remaining chain around the joint, preserving the measured finger lengths.
# The thumb goes under the handle, in opposition to the other four digits.
func _grasp(pose: Array[Transform3D],ids: Array,axes: Basis,pole: Vector3,w: float) -> void:
    if w<.001 or ids.size()!=15:
        return
    finger_error = .0
    for digit in 5:
        var first := digit*3
        var sense := 1. if digit==0 else -1.
        var radius: float = RADIUS[digit]
        var nearest := INF
        for segment in 3:
            var j: int = ids[first+segment]
            var at := pose[j].origin
            var point := at-pole
            var xy := Vector2(point.dot(axes.x),point.dot(axes.y))
            var angle := xy.angle()+sense*(PI*.5+acos(minf(1.,radius/maxf(.001,xy.length()))))
            var aim := axes.x*cos(angle)+axes.y*sin(angle)
            var old := pose[ids[first+segment+1]].origin-at if segment<2 else at-pose[ids[first+1]].origin
            var turn := Basis(Quaternion.IDENTITY.slerp(Quaternion(old.normalized(),aim.normalized()),w))
            var shift := Transform3D(turn,at-turn*at)
            pose[j].basis=turn*pose[j].basis
            for child in range(segment+1,3):
                var index: int = ids[first+child]
                pose[index]=shift*pose[index]
            if segment<2:
                var path := turn*old
                var finish := xy+Vector2(path.dot(axes.x),path.dot(axes.y))
                var contact := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,xy,finish)
                nearest=minf(nearest,contact.length())
        if digit!=0:
            finger_error=maxf(finger_error,absf(nearest-radius))
