extends Node3D

# Hand sockets are baked with the original props. Each avatar supplies
# its own bind frame and chain lengths. Local +Z points into the scene.
const Packed=preload("res://packed.gd")
var models: Array[MeshInstance3D]=[]
var sockets: Array=[]
var _presets: Array=[]
var origins: Array[Vector3]=[]
var tips: Array[Vector3]=[]
var _rest: Array[Transform3D]=[]
var _light:=OmniLight3D.new()
var _spark:=MeshInstance3D.new()
var _flash_time:=.0
var _lift:=.0
var _recoil:=.0
var _dip:=.0
var _look:=Vector2.ZERO
var _first:=false
var _eye:=Vector3.ZERO
var _sight:=.0
var selected:=-1
var seated:=false

static func _xyz(v: Array) -> Vector3:
    return Vector3(v[0],v[1],v[2])

func setup(actor) -> void:
    name="Ausrüstung"
    hide()
    for inv: Transform3D in actor.model.inverse:
        _rest.append(inv.affine_inverse())
    var file:=Packed.new("res://content/strasse/requisiten.pack")
    for item: Dictionary in file.header.items:
        var mesh:=ArrayMesh.new()
        for part: Dictionary in item.parts:
            var a:=[]
            a.resize(Mesh.ARRAY_MAX)
            a[Mesh.ARRAY_VERTEX]=file.next()
            a[Mesh.ARRAY_NORMAL]=file.next()
            a[Mesh.ARRAY_INDEX]=file.next()
            mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
            var mat:=StandardMaterial3D.new()
            mat.albedo_color=Color(part.color).lerp(Color("757882"),.09)
            mat.metallic=part.metal*.79
            mat.roughness=part.rough
            mat.emission_enabled=true
            mat.emission=Color(part.glow).lerp(mat.albedo_color,.13)
            mesh.surface_set_material(mesh.get_surface_count()-1,mat)
        var model:=MeshInstance3D.new()
        model.name=item.id
        model.mesh=mesh
        var size: float=(.79 if item.id=="shotgun" else .93)*actor.height/1.82
        model.scale=Vector3.ONE*size
        model.layers=1<<11
        add_child(model)
        models.append(model)
        origins.append(_xyz(item.origin)*size)
        tips.append(_xyz(item.flash)*size)
        var hands:=[]
        for i in 2:
            var hand: Array=item.hands[i]
            var side: String="Left" if i==0 else "Right"
            var slot: int=actor.slots[side+"Hand"]
            var first: int=actor.slots[side+"Finger1"]
            var f:=_rest[slot].origin.direction_to(_rest[actor.slots[side+"Finger2"]].origin)
            var across:=_rest[actor.slots[side+"Finger4"]].origin-_rest[first].origin
            var n:=f.cross(across).normalized()*(1. if i==1 else -1.)
            var target_f:=_xyz(hand[1])
            var target_n:=_xyz(hand[2])
            var turn:=Basis(target_f,target_n,target_f.cross(target_n))*Basis(f,n,f.cross(n)).transposed()
            var wrist:=_xyz(hand[0])*size-turn*(_rest[first].origin-_rest[slot].origin)
            if i==0 and item.id=="shotgun":
                wrist+=Vector3(.013,.004,.0)
            hands.append(Transform3D(turn,wrist))
        _presets.append(hands)
        sockets.append(hands.duplicate())
    assert(file.done())
    _light.light_bake_mode=Light3D.BAKE_DISABLED
    _light.light_color=Color("ffb260")
    _light.omni_range=3.65
    _light.light_energy=0.
    add_child(_light)
    var star:=QuadMesh.new()
    star.size=Vector2.ONE*.33
    var glow:=ShaderMaterial.new()
    glow.shader=preload("res://fx/blitz.gdshader")
    star.material=glow
    _spark.mesh=star
    _spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _spark.hide()
    add_child(_spark)
    actor.stage_prop=self

func stow() -> void:
    selected=-1
    seated=false
    _lift=.0
    _recoil=.0
    _flash_time=.0
    _light.light_energy=.0
    _spark.hide()
    hide()

func equip(index: int) -> void:
    stow()
    selected=index
    for i in models.size():
        models[i].visible=i==index
    _light.position=tips[index]
    _spark.position=tips[index]+Vector3.BACK*.045

func fire() -> void:
    _flash_time=.084
    _recoil=1.
    _spark.show()
    _spark.scale=Vector3.ONE*(1.55 if selected==1 else .94)
    _light.light_energy=6.9 if selected==1 else 4.1

func update(dt: float,view: Vector2,first: bool,zoom: float,dip: float,eye: Vector3) -> void:
    if selected<0:
        return
    _lift=move_toward(_lift,1.,dt*6.6)
    _sight=zoom
    _look=view
    _first=first
    _eye=eye
    _dip=dip
    _recoil*=exp(-dt*(9.6 if selected==1 else 15.))
    if _flash_time>.0:
        _flash_time=maxf(.0,_flash_time-dt)
        _spark.visible=_flash_time>.045
        _light.light_energy*=exp(-dt*39.)
        if _flash_time==.0:
            _light.light_energy=.0

# Measure both animated arms before solving either one. Fit the pose to
# the current skeleton from the baked transforms, never last frame's result.
func _fit(actor) -> void:
    for side in [1,0]:
        var chain: Array=actor._arms[side]
        var shoulder: Vector3=actor.matrices[chain[0]].origin
        var elbow: Vector3=actor.matrices[chain[1]].origin
        var wrist: Vector3=actor.matrices[chain[2]].origin
        var reach: float=(shoulder.distance_to(elbow)+elbow.distance_to(wrist))*.974
        var local: Transform3D=_presets[selected][side]
        var offset:=transform*local.origin-shoulder
        var allowed:=sqrt(maxf(.0,reach*reach-offset.slide(basis.z).length_squared()))
        var excess:=maxf(.0,offset.dot(basis.z)-allowed)
        if selected==1 and side==0:
            var slide:=minf(.126,excess)
            local.origin.z-=slide
            excess-=slide
        position-=basis.z*excess
        sockets[selected][side]=local

func _pose_hand(actor,side: int,blend: float) -> void:
    var chain: Array=actor._arms[side]
    var hand: int=chain[2]
    var socket: Transform3D=transform*sockets[selected][side]
    var start: Vector3=actor.matrices[hand].origin
    actor._chain(chain,start.lerp(socket.origin,blend),Vector3(.58 if side==0 else -.69,-1.,-.24))
    var rot:=socket.basis
    var wrist: Transform3D=actor.matrices[hand]
    var frame:=rot*_rest[hand].basis.orthonormalized()
    actor.matrices[hand].basis=wrist.basis.slerp(frame,blend)
    var finger_ids: Array=chain[3]
    if finger_ids.size()!=15:
        return
    var idx: int=finger_ids[3]
    var axis:=rot*(_rest[finger_ids[12]].origin-_rest[idx].origin).normalized()*(1. if side==0 else -1.)
    for digit in 5:
        var prev:=hand
        var orient:=rot
        var around:=axis
        if digit==0:
            var thumb:=_rest[finger_ids[0]].origin
            around=rot*(_rest[finger_ids[1]].origin-thumb).cross(_rest[finger_ids[12]].origin-thumb).normalized()
        for link in 3:
            var j: int=finger_ids[digit*3+link]
            var at: Vector3=actor.matrices[prev].origin+orient*(_rest[j].origin-_rest[prev].origin)
            var angle: float=[.48,1.10,1.57][link]*(.81+.069*digit)
            if digit==0:
                angle=[.3,.55,.85][link]
            elif side==0:
                angle=[.33,.81,1.15][link] if selected==0 else [.69,1.63,2.1][link]+digit*.052
            orient=Basis(around,angle)*rot
            var goal:=Transform3D(orient*_rest[j].basis.orthonormalized(),at)
            actor.matrices[j]=actor.matrices[j].interpolate_with(goal,blend)
            prev=j

# In a vehicle the wheel constraint runs after the motion-capture pose.
# Resolve the free arm once in that final pose, leaving the other at the wheel.
func seated_pose(actor,boat: bool) -> void:
    if selected<0 or _lift<=.0 or not seated:
        return
    var blend:=smoothstep(.0,1.,_lift)
    var side:=1 if boat and _look.x<-.09 else 0
    var arm: Array=actor._arms[side]
    var pose: Array=actor.matrices
    var shoulder: Vector3=pose[arm[0]].origin
    var wrist: Vector3=pose[arm[2]].origin
    var elbow: Vector3=pose[arm[1]].origin
    var reach: float=(shoulder.distance_to(elbow)+elbow.distance_to(wrist))*.92
    var turn:=Basis.from_euler(Vector3(-clampf(_look.y,-.89,.8)-.11*_recoil+.56*_dip,_look.x,.0))
    var extension:=turn.z
    if not boat:
        extension.x=maxf(.81,extension.x)
    var end:=shoulder+extension.normalized()*reach
    var socket: Transform3D=_presets[selected][1]
    sockets[selected][side]=socket
    transform=Transform3D(turn,end-turn*socket.origin)
    _pose_hand(actor,side,blend)
    position+=pose[arm[2]].origin-end
    visible=blend>.17

func apply(actor) -> void:
    if selected<0 or _lift<=.0 or seated:
        return
    var blend:=smoothstep(.0,1.,_lift)
    var heavy:=selected==1
    var shoulder: Vector3=actor.matrices[actor.slots.RightArm].origin
    var other: Vector3=actor.matrices[actor.slots.LeftArm].origin
    var yaw:=clampf(_look.x,-.74,.74)
    var rise:=_recoil*(.20 if heavy else .115)
    var pitch:=clampf(_look.y,-.92,.88)+rise-.51*(1.-blend)-.50*_dip
    var turn:=Basis.from_euler(Vector3(-pitch,yaw,-.035-.46*_dip))
    var centre:=shoulder.lerp(other,.32 if heavy else .395)
    var start: Vector3=centre+Vector3(.0,-.025,.019) if heavy else centre+turn.z*(actor.height*.316)+turn.y*.04
    if _first:
        # Keep the animated hands in view even as the camera passes the chin.
        start.x-=.056*(1.-_sight)
        start.y+=.034+(.091 if heavy else .017)*_sight
    start+=turn.y*(.018*_sight-.12*_dip)+turn.z*(-.065*_recoil-.15*_dip)
    transform=Transform3D(turn,start-turn*origins[selected])
    if _first and _sight>.0:
        # Keep a small gap under the centre dot, with room for gait and recoil.
        var view:=Basis.from_euler(Vector3(-_look.y,yaw,.0))
        var projected:=view.transposed()*(transform*tips[selected]-_eye)
        var correction:=Vector3(-projected.x,-projected.y-.054*projected.z,.0)
        position+=view*correction.limit_length(.138)*_sight*blend*(1.-_dip)*(1.-_recoil)
    _fit(actor)
    _pose_hand(actor,1,blend)
    _pose_hand(actor,0,smoothstep(.22,.96,blend))
    if blend<1.:
        var socket: Transform3D=transform*sockets[selected][1]
        position+=actor.matrices[actor.slots.RightHand].origin-socket.origin
    visible=blend>.17
