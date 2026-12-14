extends RefCounted

## One near actor, no references back to their rig or their interlocutor.
## A recorded performance can drive the face from the playback clock.
## Silent street takes still share a phrase clock for lips and gestures.
const Voice=preload("res://humans/lippenspur.gd")
var _voice: Voice
var jaw := .0
var press := .0
var round_lips := .0
var stretch := .0
var emphasis := .0
var response := .0
var recognition := .0
var warmth := .0
var nod := .0
var tilt := .0
var diversion := Vector2.ZERO
var target_eye := Vector2.ZERO
var _phase: float
var _tempo: float
var _side: float
var _speaking := false
var _time := .0
var _pause := .0
var _attentive := false
var _phrase := 0
var _length := .0
var _accent := .0
var _posture := Vector3.ZERO
var _gesture := Vector2.ZERO
var _follow := Vector2.ZERO
var _aim := Vector2.ZERO
var _aim_speed := Vector2.ZERO
var tracking := false
var _previous := Vector2.ZERO
var _shift := -10.
var _blink := -10.
var _soft_close := .0
var _gaze_lid := .0
var _meeting:=10.
var _last_blink:=.0
var _lip_lead:=.0
var _brow_lead:=.0
var _spoken_beat:=.0
var _contact_roll:=.0
var _gap:=.0
var _heard:=false
var _break_time:=-10.

func _init(phase: float) -> void:
    _phase=phase
    _tempo=3.92+.48*sin(phase*1.72)
    _side=1. if cos(phase*5.3)>.0 else -1.

static func _pulse(t: float,rise: float,end: float) -> float:
    return smoothstep(.0,rise,t)*(1.-smoothstep(rise,end,t))

func _begin() -> void:
    _phrase+=1
    _length=1.43+.31*cos(_phase+_phrase*1.97)
    _accent=.44+.17*sin(_phase*3.1+_phrase*2.35)
    _time=.0
    _pause=.0

func voice_time(id: String,position: float) -> void:
    if id.is_empty():
        _voice=null
        _gap=.0
        _heard=false
        _spoken_beat=.0
        return
    if not _voice:
        _voice=Voice.new()
    if not _voice.sample(id,position):
        _voice=null

func _speech(dt: float,voice: float) -> void:
    if voice>.05:
        if not _speaking:
            _begin()
        _speaking=true
        _time+=dt
        if _time>_length:
            var remainder:=_time-_length
            _begin()
            _time=remainder
    else:
        _speaking=false
        _pause+=dt
        _time=.0
        if jaw+press+round_lips+stretch+emphasis<.0001:
            jaw=.0
            press=.0
            round_lips=.0
            stretch=.0
            emphasis=.0
            return
    if _voice:
        var fast:=1.-exp(-dt*52.)
        jaw=lerpf(jaw,_voice.pose.x,fast)
        press=lerpf(press,_voice.pose.y,fast)
        round_lips=lerpf(round_lips,_voice.pose.z,fast)
        stretch=lerpf(stretch,_voice.pose.w,fast)
        emphasis=lerpf(emphasis,_voice.stress*.54,1.-exp(-dt*19.))
        return
    # Round or spread *before* opening the jaw. Different consonant
    # closures, stresses and phrase lengths avoid a repeating chewing loop.
    var gain := voice*smoothstep(.04,.25,_length-_time) if _speaking else .0
    var progress := _time*_tempo
    progress+=.065*sin(progress*3.43+_phase)
    var form := sin(floorf(progress)*2.19+_phrase*4.67+_phase)
    var u := fposmod(progress,1.)
    # A short, rounded sound and a sustained open vowel do not share
    # their peak. A full jaw target spans almost 21 mm on these rigs.
    # Reserve that range for the large expressions, not every syllable.
    var vowel := _pulse(u,.48+.096*form,1.)
    var shape := gain*_pulse(u,.298+.048*form,.94)
    # Most neighbouring syllables run together. Only selected consonants
    # close the lips completely. Keep this continuous at the phase wrap.
    var joint:=floorf(progress+.5)
    var joined:=smoothstep(-.65,.43,sin(2.783*joint+_phase+_phrase*1.561))
    var boundary:=1.-smoothstep(.0,.31,minf(u,1.-u))
    var seal := gain*boundary*(1.-joined)
    var stress := gain*_pulse(_time-_accent+.18,.18,.46)
    var fast := 1.-exp(-dt*38.)
    var opening:=gain*(.008+.159*joined*boundary+vowel*(.478+.128*form))+.115*stress*(.41+.59*vowel)
    jaw=lerpf(jaw,opening,fast)
    press=lerpf(press,seal*.72,fast)
    round_lips=lerpf(round_lips,shape*smoothstep(-.28,.84,form),fast)
    stretch=lerpf(stretch,shape*smoothstep(-.22,.91,-form),fast)
    emphasis=lerpf(emphasis,gain*_pulse(_time-_accent+.23,.12,.43),1.-exp(-dt*19.))

func prepare(dt: float,clock: float,voice: float,social: float,clip: String,mood: Vector3,bearing: float) -> void:
    if social>.0 and not _attentive:
        _pause=.0
        _meeting=.0
    _meeting+=dt
    _attentive=social>.0
    if _attentive or _contact_roll>.0001:
        var settle:=social if clip in ["talk","talk2","listen","nod","wave","shrug","laugh"] else .0
        _contact_roll=lerpf(_contact_roll,settle,1.-exp(-dt*10.4))
    if _voice:
        voice=maxf(.54,voice) if _voice.live else .0
    _speech(dt,voice)
    var life := maxf(social,voice)
    var t := clock+_phase
    # A small breath and a brief release of the lips at the end of a
    # phrase. This only uses the lip shapes, leaving the resting jaw shut.
    if not _speaking and _phrase>0 and _pause<.48:
        press=maxf(press,.168*_pulse(_pause,.118,.415))
    # A quiet acknowledgement after the other person takes the floor.
    # The listener does not bounce on every syllable or repeat on a timer.
    var cue := _pause-.86-.24*cos(_phase+_phrase)
    response=lerpf(response,social*_pulse(cue,.14,.51),1.-exp(-dt*19.))
    var beat := voice*_pulse(_time-_accent+.05,.14,.42)
    if _voice:
        # A recorded stress reaches the brows first, then the chin.
        _spoken_beat=lerpf(_spoken_beat,_voice.stress,1.-exp(-dt*8.6))
        beat=voice*_spoken_beat
        # A breath between clauses can carry a blink. Ignore brief lip
        # closures, playback preroll and the silent hold after the line.
        if _voice.pose.x>.11:
            _heard=true
        if _voice.live and _heard and _voice.pose.x<.025 and _voice.pose.y<.14:
            _gap+=dt
            if _gap>.073 and _meeting>.57:
                _heard=false
                if clock-_blink>1.46:
                    _break_time=clock
                    _shift=clock-.012
        else:
            _gap=.0
    var plan := voice*_pulse(_time-.035,.115,.38)
    if _voice:
        plan=voice*_pulse(clock-_break_time,.117,.361)
    var side := _side if _phrase%2==1 else -_side
    var glance := plan if _accent>.44 else .0
    # Meet the other person's gaze before looking aside to form an answer.
    # A recognition cue does not repeat on a clip change or a new syllable.
    if life>.0 or mood.x>.001 or warmth+recognition+absf(_lip_lead)+absf(_brow_lead)>.0001:
        glance*=smoothstep(.42,.82,_meeting)
        var friendly:=1.-maxf(mood.y,mood.z)
        var hello:=friendly*social*_pulse(_meeting-.037,.147,.513)
        recognition=lerpf(recognition,hello,1.-exp(-dt*24.))
        var soften:=social*_pulse(_meeting-.143,.222,.82)
        warmth=lerpf(warmth,friendly*(.086*soften+.064*response+.052*beat),1.-exp(-dt*12.))
        var smile_lead:=.067*soften+.064*response+.092*beat+.074*mood.x
        _lip_lead=lerpf(_lip_lead,_side*smile_lead,1.-exp(-dt*11.))
        var arch:=.131*hello+.154*emphasis+.085*response
        _brow_lead=lerpf(_brow_lead,_side*arch,1.-exp(-dt*19.))
    var ease:=maxf(.11*glance,.082*response)
    _soft_close=lerpf(_soft_close,ease,1.-exp(-dt*17.))
    diversion=diversion.lerp(Vector2(side*.146,.071)*glance,1.-exp(-dt*28.))
    var pitch := .081*response+.078*beat-.045*plan
    nod=lerpf(nod,pitch,1.-exp(-dt*24.))
    var listen := smoothstep(.08,.72,_pause)*(1.-smoothstep(2.4,4.2,_pause))
    tilt=lerpf(tilt,side*(.056*listen*social+.032*beat-.022*plan),1.-exp(-dt*7.))
    # One hand prepares the accent slightly before the stressed vowel.
    # Its wrist follows the elbow and settles later on the way down.
    var hands := Vector2.ZERO
    if _speaking and clip in ["talk","talk2"]:
        var cue_hand:=voice*(_voice.stress if _voice else _pulse(_time-_accent+.29,.215,.64))
        hands=Vector2(1.,.26)*cue_hand if side>.0 else Vector2(.26,1.)*cue_hand
    _gesture=_gesture.lerp(hands,1.-exp(-dt*16.))
    _follow=_follow.lerp(_gesture,1.-exp(-dt*10.))
    # Inhale before the phrase. Lean in to listen, settling asymmetrically.
    # The support leg and hands-on-hips contact stay with the recorded take.
    var target := Vector3.ZERO
    if clip in ["stand","hands_hips","arms_crossed","listen","talk","talk2","nod","laugh","shrug","sit","sit2"]:
        var breath := sin(t*1.64+.25*sin(t*.71))
        var shift := smoothstep(-.62,.62,sin(.79*t+.44*sin(1.43*t)))*2.-1.
        var stance := _side*(.009+.033*shift)
        var forward := .011*breath+social*(.042*listen-.041*mood.y+.029*mood.z)
        forward+=.044*beat-.027*plan
        var orient := .23*clampf(bearing,-.82,.82)*social
        target=Vector3(forward,orient+side*(.059*beat-.031*plan)+.027*shift,stance+life*.021*side)
        if clip in ["hands_hips","sit","sit2"]:
            target*=.66
    _posture=_posture.lerp(target,1.-exp(-dt*8.6))

# Distribute a small bend along the spine. Every child inherits the exact
# rigid transform of its parent, including both shoulder and finger chains.
func torso(pose: Array[Transform3D],bones: Dictionary,weight: float) -> void:
    var angles := _posture*weight
    if angles.length_squared()<.000001:
        return
    var lower := Basis.from_euler(angles*.42)
    var pivot := pose[bones.Spine02].origin
    var move := Transform3D(lower,pivot-lower*pivot)
    pose[bones.Spine02]=move*pose[bones.Spine02]
    pose[bones.Spine01]=move*pose[bones.Spine01]
    pivot=pose[bones.Spine].origin
    var upper := Basis.from_euler(angles)
    move=Transform3D(upper,move*pivot-upper*pivot)
    for j in range(bones.Spine,bones.LeftUpLeg):
        pose[j]=move*pose[j]

# Adapt the captured gesture only where the hand has room. Bend around
# this elbow's plane and turn the forearm about its own long axis. All
# fifteen finger joints keep the source grip relative to the moving palm.
func hands(pose: Array[Transform3D],bones: Dictionary,left_loaded: bool,cover: float) -> void:
    if _follow.length_squared()<.00001:
        return
    for i in 2:
        var w:=_gesture[i]
        var follow:=_follow[i]
        if left_loaded:
            if i==0:
                continue
            w=maxf(w,_gesture.x)
            follow=maxf(follow,_follow.x)
        var j:int=bones.LeftArm if i==0 else bones.RightArm
        var arm:=pose[j].origin
        var elbow:=pose[j+1].origin
        var palm:=pose[j+2].origin
        var side:=1. if i==0 else -1.
        var free:=smoothstep(.06,.16,side*(palm.x-pose[0].origin.x))
        free*=1.-smoothstep(.22,.37,palm.y-pose[0].origin.y)
        if i==1:
            free*=1.-cover
        if free<.001:
            continue
        var fore:=(palm-elbow).normalized()
        var upper:=(elbow-arm).normalized()
        var axis:=upper.cross(fore+Vector3.BACK*.32)
        if axis.length_squared()<.013:
            continue
        free*=smoothstep(.013,.072,axis.length_squared())
        axis=axis.normalized()
        var bend:=w*free*lerpf(.18,.49,smoothstep(.36,.88,fore.dot(upper)))
        var delta:=Basis(axis,bend)*Basis(fore,-side*follow*free*.24)
        pose[j+1].basis=delta*pose[j+1].basis
        var wrist:=Basis(axis,(follow-w)*free*.36)*delta
        var move:=Transform3D(wrist,elbow+delta*(palm-elbow)-wrist*palm)
        for k in range(j+2,j+18):
            pose[k]=move*pose[k]

# Analytic critically damped tracking. A fast saccade starts immediately.
# Neck rotation gathers speed gradually and survives an interrupted turn.
func aim(dt: float,target: Vector2,clock: float) -> Vector2:
    if target.distance_squared_to(_previous)>.42*.42 and clock-_blink>1.16:
        _shift=clock
    _previous=target
    var delta := _aim-target
    var impulse := _aim_speed+delta*17.
    var decay := exp(-dt*17.)
    var next:=target+(delta+impulse*dt)*decay
    _aim=_aim.move_toward(next,dt*4.4)
    _aim_speed=((_aim_speed-impulse*(17.*dt))*decay).limit_length(4.4)
    tracking=_aim.length_squared()>.000001 or _aim_speed.length_squared()>.0001
    return _aim

# The conversational takes contain a pronounced sustained head cant. Ease
# only its excess while making eye contact, leaving brief listening tilts
# and the player's full-body movement intact.
func balance(frame: Basis,weight: float) -> float:
    var cant:=atan2(frame.x.y,frame.y.y)
    var straighten:=smoothstep(.047,.212,absf(cant))
    var steady:=smoothstep(.0,.32,_meeting)*(.59+.083*sin(_meeting*2.08+_phase))
    return -weight*_contact_roll*steady*straighten*clampf(cant,-.285,.285)

# Express the target relative to the *finished* head pose, after turning,
# nodding and tilting. Eye counter-rotation then keeps the world point still.
func fixation(frame: Basis,ray: Vector3,clock: float) -> void:
    var local := frame.transposed()*ray
    # Give the partner's eyes, nose and lips different hold times. Keep
    # the displacements in metres, so looking across a street does not
    # produce the same angular excursion as looking across a small table.
    var sample:=clock*(1.71+.143*cos(_phase*1.43))+.28*sin(2.4*clock+_phase)+_phase
    var fix:=floorf(sample)
    var pick:=sin(fix*2.77+_phase*.37)
    var drift:=sin(clock*6.37+_phase)*.00128
    local.x+=.0255*clampf(pick*1.41,-1.,1.)+drift
    local.y+=.004*sin(3.43*fix)-.42*drift
    if cos(fix*3.4+_phase)>.79:
        local.y-=.046 if _speaking else .054
    var yaw := atan2(local.x,local.z)
    var pitch := -atan2(local.y,Vector2(local.x,local.z).length())
    target_eye=Vector2(yaw,pitch)+diversion
    _gaze_lid=.151*smoothstep(.03,.34,target_eye.y)

func eyelids(clock: float,blink: float) -> float:
    var u := clock-_shift
    if clock-_break_time<1.46:
        blink=.0
    var value := maxf(blink,.92*smoothstep(.0,.065,u)*(1.-smoothstep(.094,.207,u)))
    if value>.1:
        _blink=clock
    # The upper lid follows a downward glance and opens on return. The
    # blink still closes fully, including the synchronised tear margin.
    var cover:=maxf(_soft_close,_gaze_lid if _attentive else .0)
    return value+(1.-value)*cover

func accents(blink: float,dt: float,brow: float,smile: float) -> Vector4:
    # A few milliseconds of lead on one side, with identical closed limits.
    var rate:=(blink-_last_blink)/maxf(dt,.001)
    _last_blink=blink
    var limit:=minf(.084,minf(blink,1.-blink))
    var stagger:=clampf(rate*.0037*_side,-limit,limit)
    var lip:=minf(smile,1.-smile)
    var arch:=minf(brow,1.-brow)
    return Vector4(stagger,clampf(_lip_lead,-lip,lip),clampf(_brow_lead,-arch,arch),round_lips-.53*press)
