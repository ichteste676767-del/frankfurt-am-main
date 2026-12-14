extends "res://street/leben_person.gd"
## Station travellers use the city's actual wardrobe, attention, phone,
## gait transitions, HOLD and foot locking. Their itineraries and movement
## stay on the station survey, independent of street AI and street physics.
const Figure=preload("res://hbf/pendler/figur.gd")
const Station=preload("res://hbf/lage.gd")
class Stop:
    var at: Vector2
    var time: float
    var action: String
    var look: Vector2
    func _init(x: float,z: float,seconds: float,what: String,to: Vector2):
        at=Vector2(x,z)
        time=seconds
        action=what
        look=to

var figure: Figure
var first_name: String
var role: String
var stops: Array[Stop]=[]
var leg:=0
var laps:=0
var stay:=.0
var beat:=.0
var together:=.0
var task:=""
var companion:=false
var door:=.0
var in_coach:=false
var exiting:=false
var platform:=false
var held_for_arrival:=false
var seat:=false
var mark:=Vector2.ZERO
var stalled:=.0
var glance_at:=Vector2.INF
var greeting:=.0
var spoke:=0
var listen:=.0
var spacing:=.69
var walking:=""
var aiming:=Vector3.INF
var gesture:=.0
var hug:=.0
var recognition:=.0
var sip:=.0
var first_pose:=true
var _sheltered:=false
var pose_age:=.0
var last_visual:=.0
var passing:=.0
var moved:=.0

func introduce(key: int,id: String,first: String,where: Vector2,pace: float,what: String,ink: String,kind: String,job: String) -> void:
    name="Fahrgast_%02d_%s"%[key,first]
    first_name=first
    role=job
    uid=2800+key
    person_id=id
    phase=fposmod(float(uid)*2.399963,TAU)
    off_angle=.37*sin(phase)
    _threshold=1.6
    pos=where
    position=Vector3(pos.x,Station.floor_y(pos.x),pos.y)
    figure=Figure.new()
    avatar=figure
    add_child(figure)
    quality=3
    figure.setup(id,3,phase)
    figure.blend_arms(true)
    figure.scale=Vector3.ONE*(1.+.035*cos(phase*3.71))
    var top:=Vector3(1.+.26*sin(phase),.9+.19*cos(phase),.94+.23*sin(phase*2.7))
    var bottom:=Vector3(.74+.17*sin(phase*2.),.78+.21*cos(.5*phase),.88+.23*sin(phase))
    dress(top,bottom)
    figure.equip(what,Color(ink))
    if what in ["roll","business","guitar"]:
        spacing=.83
    walking=kind
    speed=pace
    relax=.93+.079*sin(phase)
    gait=kind
    next_glance=absf(sin(phase))*2.7
    pose_age=phase*.016
    last_visual=phase*.014

func stop(x: float,z: float,seconds:=.0,what:="",at:=Vector2.INF) -> void:
    stops.append(Stop.new(x,z,seconds,what,at))

func start(index:=0,waiting:=false) -> void:
    leg=index
    var dest:=stops[leg]
    mark=dest.at
    stay=.0
    beat=.0
    task=""
    together=.0
    listen=.0
    greeting=.0
    stalled=.0
    motion=Vector2.ZERO
    wish=Vector2.ZERO
    course=Vector2.ZERO
    first_pose=true
    if waiting:
        pos=mark
        begin_stop()
    facing=pos.direction_to(dest.look if waiting and dest.look.is_finite() else mark)
    if facing==Vector2.ZERO:
        facing=pos.direction_to(stops[(leg+1)%stops.size()].at)
    rotation.y=atan2(facing.x,facing.y)
    position=Vector3(pos.x,Station.floor_y(pos.x),pos.y)
    if avatar.hold:
        avatar.hold.reset()
    if avatar.stand:
        avatar.stand.clear()
    reset_physics_interpolation()

func begin_stop() -> void:
    var dest:=stops[leg]
    stay=dest.time
    beat=.0
    task=dest.action
    together=.0
    glance_at=dest.look
    if glance_at.is_finite():
        facing=pos.direction_to(glance_at)
    if stay<=.0:
        depart()

func depart() -> void:
    stay=.0
    task=""
    together=.0
    stalled=.0
    leg+=1
    if leg>=stops.size():
        leg=0
        laps+=1
    mark=stops[leg].at

# Alternate looking up and looking back at a ticket. A conversation uses
# the same clock for both partners but they don't deliver the same beats.
func routine(t: float,day: float) -> void:
    idle="stand"
    happy=.045+.036*sin(phase+t*.31)
    talking=.0
    gesture=.0
    sip=.0
    hug=.0
    recognition=.0
    gaze=Vector2(.146*sin(t*1.13+phase),.042*sin(phase*5.+t*.73))
    aiming=Vector3.INF
    gait=walking
    var s:=fposmod(beat+.77*phase+laps*2.1,14.4)
    if stay>.0:
        match task:
            "thanks":
                idle="nod" if beat<2.8 else "listen"
                happy=.47
                if beat>2.8 and beat<4.2 and role=="ruth":
                    recognition=1.
            "lookup":
                idle="think" if s<4.2 else "arms_crossed" if s>9.2 else "listen"
                gaze.y=-.34
                gaze.x=.33*sin(.87*t+phase)
            "text":
                idle="text" if beat<stops[leg].time*.75 else "nod"
            "map":
                gaze.y=.44 if beat>1. and stay>1. else -.17
                idle="listen"
            "photo":
                idle="photo" if beat<8.4 else "text"
                happy=.32
                gaze.y=-.08
            "order":
                idle="talk2" if beat<3. else "listen" if stay>1.5 else "nod"
                talking=.68 if beat<2.85 else .0
                happy=.24
            "call":
                idle="phone"
                talking=.76 if sin(t*1.32+phase)>.0 else .03
            "cup":
                idle="drink_idle"
                var u:=fposmod(beat,8.9)
                sip=smoothstep(.57,1.42,u)*(1.-smoothstep(2.42,3.19,u))
                gaze.y=-.145*sip
            "wait","flowers","meet","platform":
                if figure.prop in ["roll","business","flower"]:
                    idle="text" if s<4.4 else "stand" if s<9.3 else "listen"
                elif walking=="oldwalk":
                    idle="listen" if s<6.9 else "stand"
                elif s<5.4:
                    idle="arms_crossed"
                elif s<8.7:
                    idle="think"
                elif s>11.4:
                    idle="hands_hips"
                gaze.x=.42*sin(.64*t+phase)
                gaze.y=-.13 if day<.5 else -.05
            _:
                idle="listen"
    if partner and companion and pos.distance_squared_to(partner.pos)<7.8:
        exchange(t,false)
    if seat:
        idle="sit" if uid%2 else "sit2"
        var u:=fposmod(t+phase,13.)
        sip=smoothstep(.57,1.42,u)*(1.-smoothstep(2.42,3.19,u))
        if partner:
            exchange(t,false)
    if not seat and figure.prop=="coffee" and stay>.0 and task!="cup":
        idle="stand"

func exchange(t: float,stationary: bool) -> void:
    var cycle:=fposmod(t,9.82)
    speaker=(cycle<4.35 if not follows else cycle>4.65 and cycle<9.38)
    talk_turn=(4.35 if not follows else 9.38)-cycle
    turn_length=4.35 if not follows else 4.73
    talking=.76 if speaker and (cycle<3.45 or cycle>4.65) else .0
    happy=.5 if cycle>7.23 else .26
    if stationary:
        idle=("talk2" if follows else "talk") if speaker else ("nod" if cycle<3.2 else "laugh" if cycle>7.48 else "listen")
        facing=pos.direction_to(partner.pos)
    var angle:=angle_difference(rotation.y,atan2(partner.pos.x-pos.x,partner.pos.y-pos.y))
    if stationary or (absf(angle)<2.13 and sin(t*1.75+phase)<.21):
        gaze.x=clampf(angle,-.84,.84)
        shared_attention=partner.global_position+Vector3.UP*(partner.avatar.height*.92)

func shelter(covered: bool) -> void:
    if _sheltered==covered or not figure.parts.has("far"):
        return
    _sheltered=covered
    figure.parts.far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if covered else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func show_pose(dt: float,level: int,onscreen: bool,rain: float) -> void:
    if quality!=level:
        detail(level,onscreen,false)
        if figure.item:
            figure.item.detail(level>=2)
    else:
        in_view=onscreen
    pose_age+=dt
    last_visual+=dt
    if level>=3:
        return
    var period:=.0 if level==0 else .025 if level==1 else .053 if camera_distance<30. else .096 if camera_distance<52. else .149
    if not onscreen and distance>5.:
        period=.216
    if not first_pose and pose_age<period:
        return
    var step:=minf(.22,last_visual)
    last_visual=.0
    pose_age=fmod(pose_age,period) if period>.0 else .0
    var pace:=motion.length()
    figure.pull=move_toward(figure.pull,smoothstep(.1,1.02,pace),step*1.94)
    figure.sip=sip
    figure.reading=move_toward(figure.reading,1. if task=="map" and stay>.66 and listen<=.0 else .0,step*1.52)
    figure.wave=move_toward(figure.wave,recognition,step*3.82)
    figure.reach=move_toward(figure.reach,hug,step*2.35)
    var amount:=.0
    if hug>.0 and partner:
        figure.partner_at=figure.to_local(partner.global_position)
        amount=1.-smoothstep(.41,.84,pos.distance_to(partner.pos))
    figure.embrace=move_toward(figure.embrace,amount,step*2.77)
    if aiming.is_finite():
        figure.point_to=figure.to_local(aiming)
    figure.point_weight=move_toward(figure.point_weight,gesture,step*2.37)
    rest=1. if stay>.0 or listen>.0 or in_coach or held_for_arrival else .0
    # Flight of the umbrella takes place outdoors elsewhere. Rain here
    # leaves a damp jacket which dries gradually once through the portal.
    var outside:=smoothstep(.4,2.4,pos.x)
    if first_pose:
        _pose_time=.05
        _pose_yaw=rotation.y
        _pose(.0)
        avatar.seek(fposmod(phase/TAU+.19,1.)*avatar.duration())
        first_pose=false
    animate(maxf(.001,step),rain*outside)
    if seat:
        var hip:=figure.matrices[0].origin*figure.scale
        figure.position=Vector3(-hip.x,(.572 if pos.x< -74. else .575)-hip.y,-hip.z)

func moving_fast() -> bool:
    return motion.length_squared()>2.92 or gait in ["phonewalk","textwalk"] and stay<=.0
