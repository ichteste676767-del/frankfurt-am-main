extends RefCounted

## Pitch correction, loaded sole depth and ball position in metres, per
## scan and shoe. See test/kurbel_messung.gd. Reading the ~70 MB locomotion
## bank just to put a distant rider on a pedal would stall a street spawn.
const FIT:={
    "kaan":[Vector3(-0.19592,0.10370,0.14489),Vector3(-0.18979,0.10409,0.14426)],
    "jessi":[Vector3(-0.09705,0.10217,0.11619),Vector3(-0.09837,0.10117,0.09718)],
    "banker":[Vector3(-0.19731,0.10534,0.15431),Vector3(-0.19868,0.10513,0.15293)],
    "rentner":[Vector3(-0.20007,0.09672,0.12952),Vector3(-0.20010,0.09659,0.12776)],
    "student":[Vector3(-0.15592,0.10552,0.12705),Vector3(-0.16119,0.10582,0.12942)],
    "bau":[Vector3(-0.19122,0.10327,0.11866),Vector3(-0.20159,0.10309,0.12151)],
    "fan":[Vector3(-0.21318,0.10243,0.12647),Vector3(-0.21196,0.10198,0.13018)],
    "hoodie":[Vector3(-0.20249,0.10779,0.13499),Vector3(-0.20431,0.10751,0.14266)],
    "tourist":[Vector3(-0.16326,0.10018,0.11542),Vector3(-0.16081,0.09949,0.11678)],
    "leder":[Vector3(-0.12920,0.10483,0.12265),Vector3(-0.12778,0.10594,0.12358)],
    "brille":[Vector3(-0.22613,0.09815,0.14968),Vector3(-0.22846,0.09779,0.15036)],
    "buero":[Vector3(-0.04456,0.10049,0.10149),Vector3(-0.05050,0.09979,0.10039)],
    "oma":[Vector3(-0.25106,0.09175,0.13480),Vector3(-0.25534,0.09138,0.13515)],
    "studentin":[Vector3(-0.17365,0.09762,0.11919),Vector3(-0.19460,0.09744,0.12469)],
    "jogger":[Vector3(-0.18438,0.10152,0.12448),Vector3(-0.19449,0.10133,0.12622)],
    "pulli":[Vector3(-0.11770,0.09735,0.11915),Vector3(-0.12922,0.09736,0.11573)],
    "tuch":[Vector3(-0.06901,0.09647,0.10728),Vector3(-0.07193,0.09626,0.10402)],
    "gruen":[Vector3(-0.06851,0.10225,0.10474),Vector3(-0.05405,0.10343,0.10304)],
    "cop_m":[Vector3(-0.10822,0.10649,0.11516),Vector3(-0.09699,0.10730,0.11359)],
    "cop_f":[Vector3(-0.10821,0.09969,0.11205),Vector3(-0.10698,0.09945,0.11245)],
    "bouncer":[Vector3(-0.20670,0.11384,0.16118),Vector3(-0.20922,0.11427,0.15329)],
}
const DEFAULT:=[Vector3(-.15,.102,.12),Vector3(-.15,.102,.12)]
const FLAT:=Basis(Vector3.DOWN,Vector3.BACK,Vector3.LEFT)
const PLATFORM:=.001
var contact:=Vector3.ZERO
var foot:=Basis.IDENTITY
var toe:=Transform3D.IDENTITY
var target:=Transform3D.IDENTITY
var _short:=false

func _init(id: String,i: int,ankle: Transform3D,tip: Transform3D) -> void:
    var shape: Vector3=FIT.get(id,DEFAULT)[i]
    foot=FLAT*Basis(Vector3.BACK,-shape.x)
    _short=id=="jessi"
    contact=Vector3(.0,-shape.y,shape.z)
    toe=ankle.inverse()*tip

# Surface frame at the ball of the foot. The relative toe transform is
# preserved so vertices shared between the two bones don't crease.
func patch(ankle: Transform3D) -> Transform3D:
    var level:=ankle.basis*foot.transposed()
    return Transform3D(level,ankle.origin+level*contact)

func place(surface: Transform3D) -> void:
    target=Transform3D(surface.basis*foot,surface.origin-surface.basis*contact)

# While rising over the seat, roll off the two leading tread ridges.
# Their longitudinal offset and toe spring were measured from the
# players' skinned outsole hulls (test/kurbel_messung.gd).
func push_off(surface:Transform3D,angle:float) -> Transform3D:
    if angle<=.0:
        return surface
    var x:=sin(angle)
    var y:=cos(angle)
    var height:=maxf(.0504*x-.0035*y,.0783*x-.0153*y)
    if _short:
        height=maxf(.026*x-.0045*y,.0618*x-.0166*y)
    height=maxf(.0,height)
    surface.origin+=surface.basis*Vector3(.0,height,.44*angle*height)
    surface.basis*=Basis(Vector3.RIGHT,angle)
    return surface
