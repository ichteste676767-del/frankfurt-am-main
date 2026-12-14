extends "res://play/marktleute_hand.gd"
## Both hands are calibrated from the scan. In the palm frame Z runs
## towards the knuckles, X towards the index, -Y into the right palm.
## Solve the elbow and the hand separately so the fingers can follow fur
## while the elbow swings free of the knee.

var _pad: Vector3
var _bind_upper: Basis
var _bind_lower: Basis
var _wrist_bind: Basis

func _init(h: Human, right: bool) -> void:
    super(h,right)
    var upper: int = chain[0]
    var elbow: int = chain[1]
    var wrist: int = chain[2]
    var u := h.model.inverse[upper].basis.orthonormalized().transposed()
    var v := h.model.inverse[elbow].basis.orthonormalized().transposed()
    var a := u*h._arm_offset[elbow]
    var b := v*h._arm_offset[wrist]
    var hinge := a.cross(b).normalized()
    _bind_upper = _frame(a,hinge).transposed()*u
    _bind_lower = _frame(b,hinge).transposed()*v
    _wrist_bind = h.model.inverse[wrist].basis.orthonormalized()
    # The scan's wrist is inside the sleeve. The soft contact patch is
    # under the metacarpals, slightly short of their distal joints.
    _pad = Vector3(.0,(-.022 if h.person_id=="kaan" else -.016)*direction,knuckles.z*.94)

static func _frame(segment: Vector3, hinge: Vector3) -> Basis:
    var z := segment.normalized()
    var x := hinge.slide(z).normalized()
    return Basis(x,z.cross(x),z)

func place(h: Human, point: Vector3, fingers: Vector3, pad_normal: Vector3,
        pole: Vector3, weight: float, lift: float, relax: float) -> void:
    if weight<=.0:
        return
    var upper: int = chain[0]
    var elbow: int = chain[1]
    var hand: int = chain[2]
    var p := h.matrices
    var z := fingers.normalized()
    var x := z.cross(pad_normal).normalized()*direction
    var frame := Basis(x,z.cross(x),z)
    var dest := point-frame*_pad
    var old := p[hand]
    var axis := p[upper].origin.direction_to(old.origin)
    var before := (p[elbow].origin-p[upper].origin).slide(axis).normalized()
    var aim := old.origin.lerp(dest,weight)+Vector3.UP*(weight*(1.-weight)*lift)
    var bend := before.lerp(pole,smoothstep(.0,.84,weight))
    _protract(p,aim,weight)
    var shift := p[hand].origin-old.origin
    for j in chain[3]:
        p[j].origin += shift
    h._chain(chain,aim,bend)
    var a := p[elbow].origin-p[upper].origin
    var b := p[hand].origin-p[elbow].origin
    var normal := a.cross(b).normalized()
    # Rotate the sleeve with the elbow crease. The scanned forearm
    # shares the hand's axial rotation instead of twisting at the cuff.
    var wrist := p[hand]
    var goal := frame*base
    var fore := _frame(b,normal)*_bind_lower
    var relative := (goal*_wrist_bind*h.model.inverse[elbow].basis.orthonormalized().transposed()*fore.transposed()).orthonormalized()
    var q := relative.get_rotation_quaternion()
    var roll := wrapf(2.*atan2(Vector3(q.x,q.y,q.z).dot(b.normalized()),q.w),-PI,PI)
    fore = Basis(b.normalized(),clampf(roll,-2.36,2.36)*.63)*fore
    p[upper].basis = p[upper].basis.slerp(_frame(a,normal)*_bind_upper,weight)
    p[elbow].basis = p[elbow].basis.slerp(fore,weight)
    p[hand].basis = wrist.basis.slerp(goal,weight)
    palm = p[hand]*(base.transposed()*_pad)
    error = palm.distance_to(point)
    var rebase := p[hand]*wrist.affine_inverse()
    var open := Basis.IDENTITY
    for i in 15:
        var j: int = chain[3][i]
        var turned := rebase*p[j]
        if i%3==0:
            var extra := .28 if i==12 else .075 if i==9 else .0
            var straighten := (.57 if i==0 else relax+extra*(1. if direction>.0 else .25))*direction*weight
            open = Basis((p[hand].basis*base.transposed().x).normalized(),-straighten)
        var parent := hand if i%3==0 else j-1
        p[j].origin = turned.origin if i%3==0 else p[parent]*h._arm_offset[j]
        p[j].basis = open*turned.basis
