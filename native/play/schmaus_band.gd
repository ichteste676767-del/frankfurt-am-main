extends MeshInstance3D
## A woven band over the joint between sleeve and hand. One coloured
## stitch for each of the counters visited this session. Follows the skin
## for the duration of a tasting without modifying the outfit mesh.
const Form=preload("res://play/schmaus_form.gd")
const Human=preload("res://humans/human.gd")
var _count:=-1

func stitch(h: Human,visited: Dictionary) -> void:
    if visited.size()==_count:
        return
    _count=visited.size()
    var m:=Form.new()
    var r:=32. if h.person_id=="jessi" else 36.
    # Keep a close-fitting, soft inner cuff under the band where the
    # separately skinned jacket and hand meet at an acute angle.
    m.turn("22222a",Vector3.ZERO,[1,-9,r-4,-9,r-2,11,r-5,21,r-10,28,1,30],26)
    m.turn("191e28",Vector3.ZERO,[r-6,-13,r-2,-14,r,-12,r,15,r-1,18,r-6,18],28)
    for k in [-1,1]:
        m.ring("4b4844",Vector3(0,2+k*12,0),r,.91)
        m.ring("333640",Vector3(0,2+k*10,0),r,.75)
    for i in 3:
        var dye: String=["df5e36","8ac184","f4be55"][i]
        var house: String=["grill","obst","cafe"][i]
        for j in 9:
            var y: float=(i-1)*5.+2.
            var a: float=(j-4)*.13
            var p:=Vector3(sin(a)*r,y,cos(a)*r)
            m.blob(dye if visited.has(house) else "3b3e45",p,Vector3(2.42,1.35,.93),a,.03,6)
    mesh=m.surface()
    var fabric:=StandardMaterial3D.new()
    fabric.roughness=.74
    fabric.vertex_color_use_as_albedo=true
    material_override=fabric
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    layers=1<<15

func fit(h: Human) -> void:
    var wrist:=h.matrices[h.slots.RightHand].origin
    var y:=wrist.direction_to(h.matrices[h.slots.RightForeArm].origin)
    # The outer fabric of the bent sleeve is displaced forward of the
    # skeleton. Make the inner edge follow that fold as the wrist rises.
    var bend:=smoothstep(-.4,.69,-y.y)
    var seam:=Vector3.BACK.slide(y)*bend
    y=(y+.35*seam).normalized()
    var z:=Vector3.LEFT.slide(y).normalized()
    if z.length_squared()<.75:
        z=Vector3.BACK.slide(y).normalized()
    global_transform=h.global_transform*Transform3D(Basis(y.cross(z),y,z),wrist+y*.005+seam*.011)
