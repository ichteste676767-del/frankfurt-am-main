extends RefCounted

# Per-artist data only. The stage and loge share this description and one
# skinned mesh. The pose, expression and material overrides live on each actor.
const Packed=preload("res://packed.gd")
const SHAPES:=["blink","blinkL","squint","lookY","brow","browL","smile","smileL","jaw","upper","press","funnel","stretch","browDown"]
const CUES:=[1.71,5.43,9.81,10.16,14.22,18.86,23.04,28.27,31.76]
# x and y are offsets in head space, z is attention to the viewer. During
# a fixation the eyes compensate for the rotation of the head. Most of the
# large changes in focus coincide with a blink.
const LOOK:=[
    Vector3(.012,.006,.94),Vector3(-.14,.043,.15),Vector3(-.008,.014,.96),
    Vector3(.149,-.024,.12),Vector3(.055,.014,.48),Vector3(.0,.004,.95),
    Vector3(-.115,-.059,.22),Vector3(-.019,.009,.89),Vector3(.103,.057,.31),
    Vector3(.012,.006,.94)
]
var center: Vector3
var span: float

static func _coords(v: Array) -> Vector4:
    return Vector4(v[0],v[1],v[2],v[3])

func surface(data: Packed,assets,person: String) -> ArrayMesh:
    var h:=data.header
    assert(h.name==person and h.shapes==SHAPES)
    center=Vector3(h.eyes[0],h.eyes[1],h.eyes[2])
    span=h.span
    var a:=[]
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX]=data.next()
    a[Mesh.ARRAY_NORMAL]=data.next()
    a[Mesh.ARRAY_TEX_UV]=data.next()
    a[Mesh.ARRAY_INDEX]=data.next()
    a[Mesh.ARRAY_BONES]=data.next()
    a[Mesh.ARRAY_WEIGHTS]=data.next()
    a[Mesh.ARRAY_CUSTOM0]=data.next()
    a[Mesh.ARRAY_CUSTOM1]=data.next()
    a[Mesh.ARRAY_TEX_UV2]=data.next()
    a[Mesh.ARRAY_COLOR]=data.next()
    var mesh:=ArrayMesh.new()
    mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
    var shapes: Array[Array]=[]
    for key: String in SHAPES:
        mesh.add_blend_shape(key)
        var shape:=[]
        shape.resize(Mesh.ARRAY_MAX)
        shape[Mesh.ARRAY_VERTEX]=data.next()
        shape[Mesh.ARRAY_NORMAL]=data.next()
        shapes.append(shape)
    var flags:=(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes,{},flags)
    var mat:=ShaderMaterial.new()
    mat.shader=preload("res://club/gesicht.gdshader")
    mat.set_shader_parameter("atlas",assets.texture(person+"_face"))
    mat.set_shader_parameter("detail",assets.texture(person+"_licht"))
    mat.set_shader_parameter("pores",assets.texture("portraet_poren"))
    mat.set_shader_parameter("eye_a",_coords(h.pupils[0]))
    mat.set_shader_parameter("eye_b",_coords(h.pupils[1]))
    mesh.surface_set_material(0,mat)
    return mesh

# The hairstyle supplied with the costume ends at the scanned face. Extend
# that same draw instead of adding alpha cards or a second actor.
static func hair(a: Array,data: Packed) -> void:
    assert(a[Mesh.ARRAY_VERTEX].size()==data.header.groom)
    for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX,
              Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_COLOR]:
        a[k].append_array(data.next())
    assert(data.done() and a[Mesh.ARRAY_VERTEX].size()==data.header.groom+8*data.header.locks)

func play(face: MeshInstance3D,t: float,phase: float,who: float,viewer: Vector3,reply: float,tease: bool,speech: float) -> void:
    var shut:=.0
    var aiming: Vector3=LOOK[0]
    for i in CUES.size():
        var dt: float=t-CUES[i]
        if dt<-.087:
            break
        aiming=LOOK[i+1]
        if dt<.15:
            var origin: Vector3=LOOK[i]
            aiming=origin.lerp(aiming,smoothstep(-.043,.051,dt))
            shut=smoothstep(-.073,-.003,dt)*(1.-smoothstep(.017,.144,dt))
            break
    var delay:=1.-reply
    var response:=smoothstep(.0,.08,delay)*(1.-smoothstep(.52,.98,delay))
    var goal:=viewer.normalized()
    var contact:=maxf(aiming.z,response)*smoothstep(.49,.91,goal.z)
    # Brief refixations between the two eyes of the person across the room.
    var drift:=.014*tanh(7.*sin(phase*17.+who))+.004*sin(phase*43.+who)
    var gaze:=Vector2(aiming.x,aiming.y).lerp(Vector2(goal.x,-goal.y)*.87,contact)
    gaze=(gaze+Vector2(drift,.005*sin(phase*23.))).limit_length(.335)
    gaze.y=clampf(gaze.y,-.145,.208)
    var vergence:=contact*clampf(.5*span/maxf(.25,viewer.length()),0.,.042)
    var wink:=smoothstep(.072,.116,delay)*(1.-smoothstep(.149,.215,delay))
    var voice:=clampf(speech,.0,1.)
    var smile:=.087+.038*sin(phase*3.+who)+.044*sin(phase*7.)+.063*contact
    smile=clampf((smile+response*(.25 if tease else .39))*(1.-.48*voice),.0,.72)
    var blink:=maxf(shut,clampf(.054+.097*smile+.41*gaze.y,.0,.19))
    var one_side:=wink*(1.-blink)
    var squint:=(.026+smile*.34+.114*wink)*(1.-blink)*(1.-wink)
    var brow:=.044+.04*sin(phase*8.+who)+.17*response+.176*voice
    var arch:=.033*sin(phase*7.-who)+response*(.271 if tease else .046)
    var side:=.041*cos(phase*5.+who)+response*(.17 if tease else .047)
    # The recorded dialogue supplies an amplitude envelope. Use it for jaw
    # travel, upper-lip lift and rounding, preserving every recorded pause.
    var open:=voice*(.34+.23*voice)
    var spread:=smoothstep(.27,.78,voice)
    face.set_instance_shader_parameter("expression",Vector4(gaze.x,gaze.y,blink,open))
    face.set_instance_shader_parameter("lids",Vector3(one_side,squint,vergence))
    face.set_blend_shape_value(0,blink)
    face.set_blend_shape_value(1,one_side)
    face.set_blend_shape_value(2,squint)
    face.set_blend_shape_value(3,gaze.y)
    face.set_blend_shape_value(4,brow)
    face.set_blend_shape_value(5,arch)
    face.set_blend_shape_value(6,smile)
    face.set_blend_shape_value(7,side)
    face.set_blend_shape_value(8,open)
    face.set_blend_shape_value(9,voice*.34)
    face.set_blend_shape_value(10,voice*(1.-spread)*.48)
    face.set_blend_shape_value(11,voice*(1.-spread)*.76)
    face.set_blend_shape_value(12,voice*spread*.23)
    face.set_blend_shape_value(13,.25*wink)
