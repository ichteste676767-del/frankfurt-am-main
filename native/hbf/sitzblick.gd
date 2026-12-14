extends RefCounted
## MS 71, train-local lens. +X towards the buffers, -Z towards platform 12.
## Angles are kept in the same world frame as the player's mouse look.
const Plan=preload("res://hbf/lage.gd")
var pos:=Vector3.ZERO
var yaw:=.0
var pitch:=.0
var fov:=.0
var _bounce: OmniLight3D

func reading_light(coach: Node3D,chair: Vector3) -> void:
    # The shelf strip and reading lamps are baked into the carriage.
    # Return their soft light to the two moving character layers only.
    if not _bounce:
        _bounce=OmniLight3D.new()
        _bounce.name="Leselicht"
        _bounce.light_cull_mask=(1<<10)|(1<<11)
        _bounce.light_bake_mode=Light3D.BAKE_DISABLED
        _bounce.light_color=Color("ffead5")
        _bounce.light_size=.315
        _bounce.omni_range=2.21
        _bounce.omni_attenuation=1.14
        _bounce.light_specular=.36
        _bounce.light_volumetric_fog_energy=.0
        _bounce.visible=false
        coach.add_child(_bounce)
    _bounce.position=Vector3(chair.x+1.062,2.685,chair.z*.53)
    _bounce.reset_physics_interpolation()

func fade_light(amount: float) -> void:
    _bounce.visible=amount>.001
    _bounce.light_energy=.78*amount

# Compose against a mark, not a live joint. This leaves breathing, footfalls
# and head turns in the picture instead of driving the camera with them.
func _frame(eyes: Vector3,u: float,v: float) -> void:
    var d:=eyes-pos
    var half_height:=tan(deg_to_rad(fov)*.5)
    var pan:=atan((.5-u)*3.2*half_height)
    yaw=Plan.YAW+atan2(d.x,d.z)-pan
    pitch=atan2(d.y,Vector2(d.x,d.z).length()*cos(pan))-atan((.5-v)*2.*half_height)

func passenger(chair: Vector3,side: float,tall: bool,elapsed: float,amount: float) -> void:
    # First see their face from the aisle beside the table. As the train
    # brakes, pass the coffee and reveal the platform over the other shoulder.
    # Hold the last composition for the nameboard and anyone staying aboard.
    var drift:=clampf(amount/.76,.0,1.08)
    var near_table:=(1.-smoothstep(.42,7.48,elapsed))*drift
    var closing:=(1.-smoothstep(5.65,14.7,elapsed))*drift
    var settle:=smoothstep(12.81,20.78,elapsed)*drift
    var table:=smoothstep(3.32,6.42,elapsed)*(1.-smoothstep(6.42,10.05,elapsed))*drift
    var eye_height:=2.197 if tall else 2.101
    pos=Vector3(chair.x+.74+.43*near_table+.32*closing-.104*settle,
        eye_height+.192-.16*closing+.113*table,
        side*(.182-.203*closing-.103*table+.041*settle+(.093 if tall else .0)))
    fov=55.8-7.6*closing+3.1*table+2.6*settle
    var anchor:=Vector3(chair.x+.185,eye_height,chair.z-.037*side)
    _frame(anchor,.5-(.139+.026*closing-.032*settle)*side,
        .39-.043*table+.039*settle-(.021 if tall else .0))

func window(chair: Vector3,side: float) -> void:
    pos=Vector3(chair.x+.39,2.184,-1.196*side)
    fov=67.
    _frame(pos+Vector3(.291,-.059,-side),.5,.5)

const ARM:=1.52
const AISLE_SIDE:=.275
const WALK_FOV:=60.5

func rise(chair: Vector3,body: Vector3,side: float,tall: bool,t: float,from_window: bool) -> void:
    # Follow the weight transfer before swinging behind the shoulders.
    # The seated rider leans forward, then steps sideways into the aisle.
    var initial_yaw:=yaw
    var initial_pitch:=pitch
    var back:=smoothstep(.10,1.87,t)
    var stand:=smoothstep(.405,1.285,t)
    var lean:=smoothstep(.05,.52,t)*(1.-smoothstep(.52,1.16,t))
    var shoulder:=Vector3(body.x-ARM,2.573 if tall else 2.507,side*AISLE_SIDE)
    if from_window:
        # Come up over the headrest, then back into the open aisle. A
        # straight diagonal from the glass would pass through the rider.
        pos.x=lerpf(pos.x,shoulder.x,smoothstep(.0,1.28,t))
        pos.y=lerpf(pos.y,2.636,smoothstep(.0,.436,t))
        pos.y=lerpf(pos.y,shoulder.y,smoothstep(.58,1.66,t))
        pos.z=lerpf(pos.z,shoulder.z,smoothstep(.22,1.105,t))
    else:
        pos.x=lerpf(pos.x,shoulder.x,back)
        pos.y=lerpf(pos.y,shoulder.y,stand)
        pos.z=lerpf(pos.z,shoulder.z,back)
    var mark:=Vector3(lerpf(chair.x+.185,body.x+.105,stand)+lean*.226,
        lerpf(2.197 if tall else 2.101,shoulder.y-.055,stand)-lean*.083,
        body.z-.037*side*(1.-back))
    var swivel:=smoothstep(.29,1.64,t)
    fov=lerpf(fov,WALK_FOV,smoothstep(.0,1.64,t))
    _frame(mark,.5-side*lerpf(.107,.088,swivel),.429-(.021*(1.-stand) if tall else .0))
    if from_window:
        # Keep looking into the station until the rider is in front
        # of the camera. Tracking a point under the lens can flip yaw.
        var catch_up:=smoothstep(.46,1.265,t)
        yaw=lerp_angle(initial_yaw,yaw,catch_up)
        pitch=lerpf(initial_pitch,pitch,catch_up)
    else:
        var lead:=smoothstep(.0,.214,t)
        yaw=lerp_angle(initial_yaw,yaw,lead)
        pitch=lerpf(initial_pitch,pitch,lead)

# The door is offset from the line of the aisle. Curve the lens between
# a few measured marks with a continuous velocity at each one. Parameter
# and tangents are in metres of the passenger's walk, not frame numbers.
# Each knot contains (distance, longitudinal offset, lateral offset).
const PATH:=[
    Vector3(-.5,-2.256,.052),
    Vector3(1.11,-.535,-.038),
    Vector3(1.81,-.269,-.713),
    Vector3(2.4,-.438,-1.401),
    Vector3(2.81,-.891,-2.02),
    Vector3(3.65,-2.56,-3.125)
]
const TANGENTS:=[
    Vector2(1.,.0),Vector2(.725,-.446),Vector2(.0,-1.09),
    Vector2(-.598,-1.367),Vector2(-1.70,-1.56),Vector2(-1.36,-1.05)
]

static func _threshold(distance: float) -> Vector2:
    for i in range(1,PATH.size()):
        var a: Vector3=PATH[i-1]
        var b: Vector3=PATH[i]
        if distance>b.x: continue
        var span:=b.x-a.x
        var t:=(distance-a.x)/span
        var start:=Vector2(a.y,a.z)
        var end:=Vector2(b.y,b.z)
        var velocity: Vector2=TANGENTS[i-1]*(1.-t)-TANGENTS[i]*t
        return start.lerp(end,smoothstep(.0,1.,t))+velocity*(span*t*(1.-t))
    return Vector2(PATH[-1].y,PATH[-1].z)

func walk(body: Vector3,side: float,tall: bool,door: float,distance: float,preset: Vector4) -> void:
    # Centre between the partitions from either seat. The extra space
    # leaves room for the follow camera if the player takes over here.
    var arc:=smoothstep(-2.87,-.5,distance)
    var release:=smoothstep(2.02,3.65,distance)
    var height:=2.573 if tall else 2.507
    pos=Vector3(body.x-ARM,height,lerpf(side*AISLE_SIDE,PATH[0].z,arc))
    if distance>=PATH[0].x:
        var offset:=_threshold(distance)
        pos.x=door+offset.x
        pos.z=offset.y
    # Match the selected follow lens while there is room on the
    # platform. The close shoulder should not pull back only to zoom in.
    var end_arm:=minf(2.56,preset.x*cos(.091))
    var clear:=smoothstep(2.78,3.65,distance)
    pos.x+=(2.56-end_arm)*clear
    pos.z+=(minf(.525,preset.z)-.525)*clear
    pos.y=lerpf(height,Plan.PLATFORM+preset.y+end_arm*tan(.091),release)
    var turn:=smoothstep(-1.8,.82,distance)
    var across:=smoothstep(1.02,2.36,distance)
    fov=lerpf(WALK_FOV+3.1*turn,preset.w,release)
    var u:=lerpf(.5-.088*lerpf(side,1.,arc),.56,turn)
    u=lerpf(u,.5,across)
    _frame(Vector3(body.x+.105*(1.-turn),height-.055,body.z),u,.429)
    # Look a little further down the aisle through the turn. This also
    # lets the shoulder sweep see the overhead rack before the boom can
    # extend into the corner if the rider takes control mid-turn.
    var corner:=smoothstep(-.86,.04,distance)*(1.-smoothstep(.72,1.58,distance))
    pitch-=.035*corner
    var hall:=lerp_angle(Plan.YAW+2.974,Plan.TOWARD_CITY,smoothstep(1.82,3.65,distance))
    yaw=lerp_angle(yaw,hall,smoothstep(1.03,1.74,distance))
    pitch=lerpf(pitch,-.091,release)
