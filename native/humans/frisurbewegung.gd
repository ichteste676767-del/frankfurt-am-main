extends RefCounted

## A six-link centreline from the elastic down to the free end. Only a
## person actually wearing a tail has this object. The links use the same
## scan-space controls as the fibre generator in frisur-zopf.mjs.
const PARAMETERS:=[&"lock2",&"lock3",&"lock4",&"lock5",&"lock6",&"lock7"]
var points:=PackedVector3Array()
var _rest: PackedVector3Array
var _speed:=PackedVector3Array()
var _previous:=Vector3.INF
var _radius: float

func _init(path: PackedVector3Array,braided: bool) -> void:
    _rest=path
    _radius=.018 if braided else .027
    points.resize(8)
    _speed.resize(8)

# Restrict a unit direction to the cap of a sphere. Projecting the point
# outward instead would lengthen the plait whenever it grazes the collar.
static func _cap(direction: Vector3,outward: Vector3,limit: float) -> Vector3:
    var axial:=direction.dot(outward)
    if axial>=limit:
        return direction
    if limit>=1.:
        return outward
    var tangent:=direction-outward*axial
    if tangent.length_squared()<.00000001:
        tangent=outward.cross(Vector3.RIGHT if absf(outward.x)<.8 else Vector3.UP)
    return outward*limit+tangent.normalized()*sqrt(maxf(.0,1.-limit*limit))

func advance(actor,dt: float) -> void:
    var pose: Array[Transform3D]=actor.matrices
    var bind: Array[Transform3D]=actor.model.inverse
    var head:=pose[5]*bind[5]
    var neck:=pose[4]*bind[4]
    var back:=pose[3]*bind[3]
    var frame:=back.affine_inverse()
    var centre:=head*Vector3(.0,.85,.009)
    var scale:=head.basis.y.length()
    var minimum:=(.102+_radius)*scale
    var anchor:=head*_rest[1]
    var placement: Transform3D=actor.global_transform if actor.is_inside_tree() else actor.transform
    var world:=placement*anchor
    var reset:=not _previous.is_finite() or world.distance_squared_to(_previous)>.139 or dt>.085
    _previous=world
    var item: MeshInstance3D=actor.parts.hair
    var down:=(placement.basis.inverse()*Vector3.DOWN).normalized()
    var wet: float=actor.wetness
    var follow:=anchor-points[1]
    var rear:=-back.basis.z.normalized()
    points[1]=anchor
    for i in range(2,8):
        var t:=float(i)/7.
        var local:=_rest[i]
        # Match the generated bone weights, then send only corrections.
        var blend:=smoothstep(.23,.91,t)
        var base:=(head*local)*(1.-.78*blend)+(neck*local)*(.17*blend)+(back*local)*(.61*blend)
        var segment:=head.basis*(local-_rest[i-1])
        var length:=segment.length()
        var parent:=points[i-1]
        var pull:=smoothstep(.244,.741,t)*(.69+.19*wet)
        var desired:=segment.normalized().lerp(down,pull).normalized()
        var target:=parent+desired*length
        # A critically damped local response. The tip follows later than
        # the first turn around the band. Teleporting starts at rest.
        var next:=target
        if reset:
            _speed[i]=Vector3.ZERO
        else:
            var rate:=(42.-19.*t)*(1.+.29*wet)
            var delta:=points[i]+follow*.43-target
            var impulse:=_speed[i]+delta*rate
            var decay:=exp(-rate*dt)
            next=target+(delta+impulse*dt)*decay
            _speed[i]=((_speed[i]-impulse*(rate*dt))*decay).limit_length(1.05)
        # Exact spherical clearance for a fixed link, then a short
        # iteration for the curved collar plane in upper-spine space.
        var radial:=parent-centre
        var distance:=maxf(.001,radial.length())
        var threshold:=(minimum*minimum-distance*distance-length*length)/(2.*length*distance)
        var outward:=radial/distance
        var direction:=parent.direction_to(next)
        if direction.length_squared()<.5:
            direction=segment/length
        # The elastic steers the first turn. Further down, leave room for
        # a free swing but prevent a stride folding a segment back on itself.
        direction=_cap(direction,desired,.935-.236*t)
        for pass_index in 3:
            direction=_cap(direction,outward,threshold)
            next=parent+direction*length
            var torso:=frame*next
            if torso.y>=.805:
                break
            var limit:=(-.087-_radius-.033*smoothstep(-.723,-.593,-torso.y))*smoothstep(-.805,-.727,-torso.y)
            if torso.z<=limit:
                break
            var slope:=((frame*parent).z-limit)*back.basis.z.length()/length
            direction=_cap(direction,rear,slope)
            next=parent+direction*length
        follow=next-points[i]
        points[i]=next
        item.set_instance_shader_parameter(PARAMETERS[i-2],next-base)
