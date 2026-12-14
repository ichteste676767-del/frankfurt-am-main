extends MeshInstance3D
## A single small volume encompassing the contact areas. The shader uses
## absolute metric radii, independent of protagonist, lens and resolution.
const LINKS:=[
    ["LeftFoot","LeftToeBase",.083,1.21],["RightFoot","RightToeBase",.083,1.21],
    ["LeftUpLeg","LeftLeg",.133,.93],["RightUpLeg","RightLeg",.133,.93],
    ["LeftLeg","LeftFoot",.097,.9],["RightLeg","RightFoot",.097,.9],
    ["Hips","Spine01",.192,.95],["Spine01","neck",.187,.88],
    ["LeftArm","LeftForeArm",.099,.71],["RightArm","RightForeArm",.099,.71],
    ["LeftForeArm","LeftHand",.086,.81],["RightForeArm","RightHand",.086,.81],
]
var ink:=ShaderMaterial.new()
var links:=PackedVector4Array()

func setup() -> void:
    name="Auflage"
    var volume:=BoxMesh.new()
    volume.size=Vector3(2.96,2.44,2.96)
    ink.shader=preload("res://ausruhen/auflage.gdshader")
    ink.render_priority=-8
    volume.material=ink
    mesh=volume
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    links.resize(LINKS.size()*2)

func track(h) -> void:
    global_position=h.joint("Hips")
    var origin:=global_position
    for i in LINKS.size():
        var row:Array=LINKS[i]
        var a:Vector3=h.joint(row[0])-origin
        var b:Vector3=h.joint(row[1])-origin
        if i<2:
            a.y-=.058
            b.y+=.028
        links[i*2]=Vector4(a.x,a.y,a.z,row[2])
        links[i*2+1]=Vector4(b.x,b.y,b.z,row[3])
    ink.set_shader_parameter("links",links)
    visible=true
