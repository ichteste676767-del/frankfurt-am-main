extends "res://humans/human.gd"
## A mobile adult guest. The doorway, tables, bar, stage and battle mark
## retain their original colliders. Walkers make space for the player.
const People=preload("res://club/parkett_leute.gd")
var bio: Dictionary
var number:=0
var colour: Color
var corner:=Vector3.ZERO
var drift:=Vector3.ZERO
var rest:=.0
var greeting:=.0
var noticed:=.0
var wave:=.0
var step_aside:=.0
var refuge:=Vector3.ZERO
var reaction:=.0
var aside:=.0
var _moving:=false
var _band:=MeshInstance3D.new()
var _ink:=StandardMaterial3D.new()
var _bracelet_axis:=Vector3.RIGHT
var _beckon:=[]

func dress(index: int,where: Vector3) -> void:
    number=index
    bio=People.CAST[index]
    name="Parkett_"+bio.name
    colour=Color(bio.band)
    setup(bio.model,1,7.37+.97*index)
    blend_arms(true)
    var digits: Array[int]=[]
    for j in model.bones.size():
        if model.bones[j].begins_with("RightFinger"):
            digits.append(j)
    _beckon=[slots.RightArm,slots.RightForeArm,slots.RightHand,digits]
    variation(bio.top,Vector3(.34,.32,.43))
    position=where
    corner=where
    rotation.y=-signf(where.x)*(.75 if index<2 else 1.47)
    smile=.31
    play("dance2" if index%3 else "dance",.0,.95)
    seek(fposmod(.73+index*2.35,duration()))
    _jewel()

# A bright enamel bangle between two fine gold bands. One draw per dancer.
# The shared hand is visible from across the aisle, including in HUD-free play.
func _jewel() -> void:
    var builder:=SurfaceTool.new()
    builder.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in [-1,0,1]:
        var ring:=TorusMesh.new()
        ring.inner_radius=.032
        ring.outer_radius=.044 if i==0 else .041
        ring.rings=21
        ring.ring_segments=7
        var arrays:=ring.get_mesh_arrays()
        var tint: Color=colour if i==0 else Color("f4be68")
        var spread:=1.52 if i==0 else .69
        builder.set_color(tint.srgb_to_linear())
        for j in arrays[Mesh.ARRAY_INDEX]:
            var n: Vector3=arrays[Mesh.ARRAY_NORMAL][j]
            n.y/=spread
            var point: Vector3=arrays[Mesh.ARRAY_VERTEX][j]
            point.y=point.y*spread+i*.013
            builder.set_normal(n.normalized())
            builder.add_vertex(point)
    _ink.vertex_color_use_as_albedo=true
    _ink.metallic=.46
    _ink.roughness=.26
    _ink.emission_enabled=true
    _ink.emission=colour
    builder.set_material(_ink)
    _band.mesh=builder.commit()
    _band.layers=1<<15
    _band.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(_band)

func bracelet(pulse: float,lit: bool) -> void:
    var wrist:=joint_local("RightHand").origin
    var axis:=wrist.direction_to(joint_local("RightForeArm").origin)
    _bracelet_axis=_bracelet_axis.slide(axis)
    if _bracelet_axis.length_squared()<.0001:
        _bracelet_axis=axis.cross(Vector3.BACK if absf(axis.z)<.87 else Vector3.RIGHT)
    _bracelet_axis=_bracelet_axis.normalized()
    _band.transform=Transform3D(Basis(_bracelet_axis,axis,_bracelet_axis.cross(axis)),wrist+axis*.037)
    _ink.emission_energy_multiplier=(.61+pulse*1.77) if lit else (.105+pulse*.29)

func timers(dt: float) -> void:
    greeting=maxf(.0,greeting-dt)
    wave=maxf(.0,wave-dt)
    reaction=maxf(.0,reaction-dt)
    step_aside=maxf(.0,step_aside-dt)
    aside=maxf(.0,aside-dt)
    noticed=maxf(.0,noticed-dt)
    rest=maxf(.0,rest-dt)

func _come_here() -> void:
    var blend:=smoothstep(.0,.28,greeting)*(1.-smoothstep(1.09,1.48,greeting))
    var call:=.5+.5*cos(greeting*11.7)
    var hand:=matrices[slots.RightHand].origin
    var base:=matrices[slots.RightArm].origin
    var reach:=base+Vector3(-.174+.078*call,.109+.103*call,.414-.189*call)
    _chain(_beckon,hand.lerp(reach,blend),Vector3(-.86,-1.,-.28))
    for j in range(slots.RightArm,slots.RightFinger42+1):
        RenderingServer.skeleton_bone_set_transform(skeleton,j,matrices[j]*model.inverse[j])

func walk_to(dt: float,goal: Vector3,focus: Vector3,hurry: bool) -> void:
    var delta:=goal-position
    var distance:=delta.length()
    var direction:=delta.normalized()
    if not _moving and distance>(.045 if hurry else .285):
        _moving=true
    if distance<(.018 if hurry else .086):
        _moving=false
    var v:=minf(1.38 if hurry else 1.02,sqrt(distance*4.4)) if _moving else .0
    var turn_from:=rotation.y
    var look:=focus-position
    var heading:=direction if v>.2 and distance>.3 else look
    if heading.length_squared()>.001:
        var target:=atan2(heading.x,heading.z)
        var change:=angle_difference(turn_from,target)
        var speed:=6.35 if hurry else 4.12
        rotation.y=turn_from+clampf(change*(1.-exp(-dt*9.5)),-speed*dt,speed*dt)
        if distance>.4:
            v*=1.-smoothstep(.72,2.95,absf(change))*.88
    drift=drift.move_toward(direction*v,dt*(6.1 if hurry else 4.1))
    position+=drift.limit_length(distance/maxf(.001,dt))*dt
    var moving:=drift.length()>.12
    var local_motion:=Basis(Vector3.UP,-rotation.y)*drift
    locomotion(dt,local_motion,angle_difference(turn_from,rotation.y)/maxf(dt,.001),local_motion,moving)
    if moving:
        var step: String="walk" if drift.length()>.86 else "stroll"
        play(step,.22,clampf(drift.length()/maxf(natural_speed(step),.42),.63,1.34))

func take_place() -> void:
    drift=Vector3.ZERO
    _moving=false
    if hold:
        hold.reset()
    if stand:
        stand.clear()

func social(dt: float,beat: float,company,viewer: Vector3,watch: bool,party: bool,clapping: bool) -> void:
    var other: Vector3=company.position
    var phrase:=floori((beat+number*2.13)/8.)
    var dancing: bool=number<2 or posmod(phrase+number,4)>1
    var stage:=Vector3(.0,1.68,.4)
    var talking:=posmod(floori(beat/5.)+number/2,2)==0
    var near:=position.distance_squared_to(viewer)<4.4
    var look:=other if position.distance_squared_to(other)<9.5 else stage
    if dancing and sin(beat*.27+number)>.32:
        look=stage
    if clapping:
        look=stage
    if watch or greeting>.0 or (near and noticed>.0):
        look=viewer
    if wave>.0 or party or step_aside>.0 or aside>.0:
        look=viewer
    var target:=corner
    if watch and target.distance_squared_to(viewer)<8.6:
        target+=target.direction_to(viewer)*.24
    if step_aside>.0:
        target=refuge
    elif reaction>.0:
        target=position
    walk_to(dt,target,look,step_aside>.0)
    var engaging:=greeting>.0 or watch or (near and noticed>.0)
    var watching:=look==stage
    attention=global_position-position+look+Vector3.UP*(.33 if watching else 1.56)
    speak=.0
    smile=.34+.17*cos(beat*.57+number)
    if drift.length()<.13:
        var style: String="dance2" if (posmod(phrase+3*number,3)!=1) else "dance"
        var speed:=1. if style=="dance2" else .846
        if aside>.0:
            style="talk2"
            speak=.53+.24*cos(beat*8.9)
            smile=.86
        elif step_aside>.0:
            style="hands_hips" if number%2 else "shrug"
        elif wave>.0 or clapping:
            style="cheer" if number%2==0 and wave>.0 else "clap"
            speed=1.04+number*.029
            smile=.85
        elif party:
            style="dance2"
            speed=1.09
        elif greeting>.0:
            style="wave"
            smile=.83
        elif reaction>.0:
            style="laugh"
            smile=.76
        elif engaging:
            style="nod" if number%2==0 else "listen"
            smile=.68
        elif rest>.0:
            style="hands_hips" if number%3==0 else "listen"
        elif not dancing:
            style="talk2" if talking else "listen"
            if talking:
                speak=.41+.28*sin(beat*4.)
            elif cos(beat*.32+number)>.76:
                style="laugh"
                smile=.82
        play(style,.31,speed*(.97+.019*(number%4)))
    advance(dt,greeting>.0)
    if greeting>.0 and wave<=.0 and step_aside<=.0 and aside<=.0:
        _come_here()

