extends RefCounted
## Social dancing is a separate, optional floor action. The revue, Battle,
## booking, bar and all payments remain with the original club programme.
const Crowd=preload("res://club/parkett_saal.gd")
const Guest=preload("res://club/parkett_gast.gd")
const People=preload("res://club/parkett_leute.gd")
const Pair=preload("res://club/parkett_paar.gd")
const Beat=preload("res://club/parkett.gd")
const Strip=preload("res://club/parkett_anzeige.gd")
const GAP:=.81
const LIMIT:=64.
var crowd:=Crowd.new()
var pair:=Pair.new()
var foley:=preload("res://club/parkett_schritt.gd").new()
var club
var game
var partner: Guest
var picked: Guest
var offer: Guest
var ready:=false
var action:=0
var choice:=0
var beat:=.0
var pulse:=.0
var progress:=.0
var invited:=false
var boundary:=false
var streak:=0
var response:=""
var line:=""
var speaker:=""
var partner_name:=""
var memory:={}
var age:=.0
var cue:=0
var _actor:=""
var _axis:=Vector3.ZERO
var _origin:=Vector3.ZERO
var _on_floor:=.0
var _idle:=.0
var _length:=4.
var _at:=.0
var _hit:=false
var _next_hit:=false
var _move:=.0
var _committed:=false
var _talk:=.0
var _defer:=.0
var _reply:=.0
var _response_left:=.0
var _last:=0
var _moves:=0
var _repeat:=0
var _wave_sent:=false
var _done:=false
var _final:=.0
var _seen: Dictionary
var _suggested:=false
var _look:=Vector3.ZERO
var _victory:=false
var _both:=false
var _reverse:=false
var _end_at:=LIMIT
var _frame_axis:=Vector3.ZERO
var _secret:=.0
var _whisper:=.0
var _heard:=false
var can_whisper: bool:
    get: return action==Pair.SLOW and not _heard and progress>=.20 and progress<.66 and not _done

func setup(room) -> void:
    club=room
    game=room.game
    crowd.setup(room)

func enter() -> void:
    crowd.enter()
    picked=null

func leave() -> void:
    cancel()
    picked=null
    crowd.friends.release(2.)
    crowd.dim()

func _can_ask() -> bool:
    if not club.in_club or club.in_solo or club._dance or club.programme.booking or club.programme.star>=0:
        return false
    var p=game.player
    if p.state!="foot" or p.social_lock>.0 or club._lock>.0 or club._cooldown>.0 or club.programme._answer_to>=0:
        return false
    var here: Vector3=p.global_position-club.ORIGIN
    return absf(here.y)<.105 and absf(here.x)<4.1 and here.z<6.99 and here.z> -3.94 and club._context() in ["","dance","clap","host"]

func _candidate() -> Guest:
    if not _can_ask():
        return null
    _look=Vector3(sin(game.camera.yaw),.0,cos(game.camera.yaw))
    var here: Vector3=game.player.global_position-club.ORIGIN
    here.y=.0
    return crowd.candidates(here,_look,picked)

func _start(g: Guest) -> bool:
    var player=game.player
    _origin=player.global_position-club.ORIGIN
    _origin.y=.0
    _axis=crowd.line_to(g,_origin,_look)
    if _axis.is_zero_approx():
        return false
    if crowd.friends.involved(g):
        crowd.friends.release(3.)
    partner=g
    foley.begin(club)
    picked=null
    offer=null
    partner_name=g.bio.name
    _actor=player.subject
    var tag:=_actor+"/"+partner_name
    if not memory.has(tag):
        memory[tag]={"meet":0,"closed":false,"close":0,"wave":0,"secret":false}
    _seen=memory[tag]
    _seen.meet+=1
    _end_at=LIMIT-4.*(partner.number%3)
    _frame_axis=Vector3.ZERO
    age=.0
    _on_floor=.0
    _idle=.0
    _at=.0
    _move=.0
    _talk=.0
    _reply=.0
    _last=0
    _repeat=0
    _moves=0
    _committed=player._intent.length_squared()<.04
    _suggested=false
    _secret=.0
    _whisper=.0
    _heard=false
    _victory=false
    _both=false
    _reverse=false
    _done=false
    _final=.0
    _defer=clampf(game.hud._caption_left,.18,4.2)
    progress=.0
    choice=0
    action=0
    cue=0
    streak=0
    response=""
    line=""
    speaker=""
    ready=false
    invited=false
    boundary=_seen.closed
    pair.joined=.0
    player.velocity=Vector3.ZERO
    player.play_event("nod",.36)
    partner.step_aside=.0
    partner.aside=.0
    partner.reaction=.0
    partner.smile=.82
    partner.greeting=.0
    partner.set_detail(0)
    partner.play("wave",.2,1.26,true)
    club.programme._banter=maxf(4.,club.programme._banter)
    return true

func cancel(goodbye:=false) -> void:
    if not partner:
        return
    var player=game.player
    if ready:
        Pair.release_pose(partner)
        if _actor==player.subject:
            Pair.release_pose(player.avatar)
    if _actor==player.subject:
        player.avatar.attention=Vector3.INF
        player.avatar.smile=.0
        player.avatar.speak=.0
        if player.state=="foot":
            player.social_lock=.0
            player.avatar.play("stand",.27)
    partner.speak=.0
    partner.attention=Vector3.INF
    partner.take_place()
    partner.rest=13. if goodbye else 2.7
    partner.play("nod" if goodbye else "listen",.28,1.,true)
    partner.noticed=1.84
    if line!="" and game.hud._words==line and game.hud._speaker==speaker:
        game.hud.caption("","",.0)
    game.camera.conversation(Vector3.INF)
    foley.stop()
    partner=null
    picked=null
    offer=null
    ready=false
    action=0
    choice=0
    invited=false
    _reply=.0
    pair.joined=.0
    crowd.dim()

func key(k: Key) -> bool:
    if not partner:
        if k!=KEY_7:
            return false
        var target:=_candidate()
        return target!=null and _start(target)
    if k==KEY_7 and offer:
        var next:=offer
        if crowd.line_to(next,_origin,_look).is_zero_approx():
            return true
        var previous:=partner
        cancel()
        if _start(next):
            previous.aside=2.53
            line=People.CHEER[(previous.number+int(_seen.meet))%People.CHEER.size()]%partner_name
            speaker=previous.bio.name
            _defer=previous.aside
            game.hud.caption(speaker,line,previous.aside)
            _feedback("Partnerwechsel")
        return true
    if k==KEY_E:
        cancel()
        return true
    if k in [KEY_J,KEY_O,KEY_B,KEY_G,KEY_Q,KEY_SPACE] or (k in [KEY_R,KEY_T] and club._context()=="clap"):
        cancel()
        return false
    if k not in [KEY_1,KEY_2,KEY_3,KEY_4]:
        return k==KEY_7
    if _done:
        return true
    var press:=int(k-KEY_1)+1
    if press==Pair.FLIRT:
        if can_whisper:
            _heard=true
            _say(People.SECRET[partner_name][0],true,2.24)
            _secret=_talk
            return true
        if boundary or action==Pair.SLOW or _reply>.0 or choice==Pair.FLIRT:
            return true
        if invited:
            press=Pair.SLOW
    # Buffer one deliberate choice so input during a turn or the approach
    # is useful. A follow-up never cuts a spin off halfway.
    choice=press
    _next_hit=absf(beat-roundf(beat))<.266
    if action==Pair.SLOW and press!=Pair.SLOW:
        _secret=.0
        _at=minf(_at,beat-_length*.75)
    if ready and action==0:
        _begin()
    return true

func _say(words: String,me:=false,hold:=.0) -> void:
    line=words
    speaker=_actor.capitalize() if me else partner_name
    _talk=hold if hold>.0 else clampf(words.length()*.049,2.4,4.45)
    game.hud.caption(speaker,line,_talk)
    _defer=.0

func _feedback(words: String) -> void:
    response=words
    _response_left=1.55

func _begin() -> void:
    if choice==0:
        return
    action=choice
    choice=0
    _at=beat
    _length=12. if action==Pair.SLOW else 4.
    progress=.0
    _idle=.0
    _hit=_next_hit
    _wave_sent=false
    _repeat=_repeat+1 if action==_last else 0
    _moves+=1
    var follows:=action==cue
    if action<4:
        if (_hit or follows) and action!=_last:
            streak+=1
        elif not _hit or _repeat>=2:
            streak=0
        if _repeat>=2:
            _feedback("Mal was anderes?")
            if _talk<.4:
                _say(People.REPEAT[action-1])
        elif follows:
            _feedback("Wie verabredet!")
        elif _hit:
            _feedback("Im Takt" if streak<=1 else "%d im Takt"%streak)
        else:
            _feedback(People.NAMES[action])
    if follows:
        _hit=true
    cue=0
    _suggested=false
    if action==Pair.FLIRT:
        var words: String=partner.bio.flirt
        if partner_name=="Mona" and (_defer>.0 or _seen.meet>1):
            words="Ich wette zehn Euro, du stehst auf mich."
        _say(words,true,clampf(words.length()*.051,1.83,2.64))
        _reply=_talk
    elif action==Pair.SLOW:
        _seen.close+=1
        _say(partner.bio.close)
        invited=false
        boundary=true
    elif invited:
        invited=false
        boundary=true
        _feedback("Mit Abstand")
    elif _moves>1 and action in [1,2] and _talk<=.0:
        _say(People.TEASE[(_moves+partner.number+int(_seen.meet))%People.TEASE.size()])
    _both=action in [Pair.TURN,Pair.FOLLOW] and _last in [Pair.TURN,Pair.FOLLOW] and action!=_last and _hit
    _reverse=action in [Pair.TURN,Pair.FOLLOW] and _repeat%2==1
    if _both:
        _feedback("Doppeldrehung!")
    elif _reverse:
        _feedback("Andersrum!")
    _last=action
    if action==Pair.SLOW:
        partner.play("listen",.44)
        game.player.avatar.play("listen",.44)
    elif action==Pair.FLIRT:
        partner.play("nod",.34)
        game.player.avatar.play("talk",.34)
    else:
        _duet_clips()

func _duet_clips() -> void:
    var tempo:=.975
    game.player.avatar.play("dance2",.32,tempo)
    partner.play("dance2",.33,tempo*(1.015 if partner.number%2 else .983))

func _applause() -> void:
    var at:=_origin+_axis*.38
    crowd.start_wave(at)
    club.programme.petals.burst(club.ORIGIN+at,1.32)
    club._effects.beifall.play()
    _seen.wave+=1
    _victory=true
    _feedback("Der Saal macht mit!")
    if _talk<.52 and _reply<=.0:
        _say(partner.bio.echo)

func _tick_scene(dt: float) -> void:
    age+=dt
    _talk=maxf(.0,_talk-dt)
    _response_left=maxf(.0,_response_left-dt)
    if _response_left<=.0:
        response=""
    if _defer>.0:
        _defer-=dt
        if _defer<=.0 and _talk<=.0:
            if _seen.secret:
                _say(People.SECRET[partner_name][2])
            elif _seen.close>0:
                _say("Du wieder. Erst mal ganz langsam, ja?")
            elif _seen.wave>0:
                _say("Ich hab immer noch Konfetti im Kragen. Noch mal?")
            else:
                _say(partner.bio.hello if _seen.meet==1 else partner.bio.again)
    if _secret>.0:
        _secret-=dt
        if _secret<=.0:
            _say(People.SECRET[partner_name][1])
            _seen.secret=true
    var leaning:=.0
    if action==Pair.SLOW and _heard and choice==0:
        if _secret>.0:
            leaning=smoothstep(.0,.48,_secret)
        elif _talk>.0 and _seen.secret:
            leaning=-smoothstep(.0,.55,_talk)
    _whisper=move_toward(_whisper,leaning,dt*2.6)
    if _reply>.0:
        _reply-=dt
        if _reply<=.0:
            invited=partner.bio.has("invite")
            if invited:
                _say(partner.bio.invite)
                cue=Pair.SLOW
            else:
                boundary=true
                _seen.closed=true
                _say(partner.bio.no)
    if not ready:
        return
    _on_floor+=dt
    if _done:
        _final-=dt
        if _final<=.0:
            cancel(true)
        return
    if action!=0:
        if action==Pair.SLOW and progress>=.51 and _heard and choice==0 and _talk>.48:
            # Let the answer finish before the step apart, unless the
            # player has already chosen to lead back into an open figure.
            _at+=dt/Beat.BEAT
        progress=clampf((beat-_at)/_length,.0,1.)
        if not _wave_sent and progress>=.275:
            _wave_sent=true
            if action==Pair.WAVE:
                if (_hit or (_moves>1 and _repeat==0)) and crowd.ripple<.0:
                    _applause()
                elif crowd.ripple<.0:
                    _feedback("Auf den goldenen Puls")
                    if _talk<=.0:
                        _say(People.MISS[_moves%People.MISS.size()])
            elif streak>=3 and not _victory and crowd.ripple<.0:
                _applause()
        if progress>=1.:
            action=0
            progress=.0
            _both=false
            _duet_clips()
    if action!=0:
        return
    if age>=_end_at and _reply<=.0:
        _say(partner.bio.out)
        _done=true
        _final=_talk
        return
    if choice!=0:
        _begin()
        return
    _idle+=dt
    if _idle>4. and _talk<=.0 and not _suggested and not invited:
        cue=partner.bio.wish
        _suggested=true
        _say(partner.bio.dare if cue==Pair.WAVE else partner.bio.lead if cue==Pair.FOLLOW else "Noch mal! Dreh mich, bevor der Bass aussetzt.")
    if _idle>8.8 and _talk<=.0 and _reply<=.0:
        if invited:
            invited=false
            boundary=true
        # Left to themselves, partners improvise. They can initiate an open
        # footwork figure, never consent to a closer hold on the player's behalf.
        choice=Pair.TURN if (_moves+partner.number)%2==0 else Pair.FOLLOW
        _next_hit=false
        _begin()

func _frame(dt: float,close: float) -> void:
    var cam=game.camera
    cam.conversation(Vector3.INF,partner.global_position)
    if cam.mode>1 or cam._released or cam.movement_amount<=.0:
        return
    if _frame_axis==Vector3.ZERO:
        var eye: Vector3=cam.global_position-game.player.global_position
        var side:=_axis.cross(Vector3.UP)
        var at: Vector3=game.player.global_position+_axis*.4+Vector3.UP*.99
        var best:=-INF
        for sign_: float in [-1.,1.]:
            var offset:=side*sign_*2.78-_axis*1.08+Vector3.UP*.49
            var value: float=cam._clearance(at,at+offset)+.62*offset.normalized().dot(eye.normalized())
            if value>best:
                _frame_axis=offset
                best=value
        if cam._duet_axis==Vector3.ZERO:
            cam._centre=at
    var soften:=.04*cos(_on_floor*.54)
    var target:=_frame_axis.rotated(Vector3.UP,soften)*(1.-.44*close)
    cam._duet_axis=cam._duet_axis.lerp(target,1.-exp(-dt*5.7)) if cam._duet_axis!=Vector3.ZERO else target
    cam._centre.y+=dt*(-.08+1.93*close)

func _step_pair(dt: float,viewer: Vector3) -> void:
    var p=game.player
    if p.state!="foot" or p.subject!=_actor or p.social_lock<=.0 or club._dance or club.in_solo or club.programme.booking or club.programme.star>=0 or viewer.distance_to(_origin)>.29:
        cancel()
        return
    if p._intent.length_squared()<.048:
        _committed=true
        _move=.0
    else:
        _move+=dt
        if _move>(.113 if _committed else .55):
            cancel()
            return
    _tick_scene(dt)
    if not partner:
        return
    var avatar=p.avatar
    p.social_lock=.36
    var spot:=viewer+_axis*GAP
    var yaw:=atan2(_axis.x,_axis.z)
    var me_talking:=speaker==_actor.capitalize() and _talk>.0
    var voice:=.62+.23*sin(age*16.6)*cos(age*5.37)
    partner.smile=.65+.22*sin(age*3.)+.11*pulse
    partner.speak=voice if _talk>.0 and not me_talking else .0
    avatar.speak=voice if me_talking else .0
    avatar.smile=.52+.28*cos(age*2.7)
    avatar.attention=partner.eyes_world()
    partner.attention=avatar.eyes_world()
    if not ready:
        partner.walk_to(dt,spot,viewer,true)
        p.turn_to(yaw,dt)
        avatar.rotation.y=p.yaw
        if spot.distance_to(partner.position)<.045 and age>.42:
            partner.take_place()
            ready=true
            _duet_clips()
        elif age>4.:
            cancel()
            return
    var close:=Pair.envelope(progress,.0,.24,.70,1.) if action==Pair.SLOW else .0
    if ready:
        var advance:=smoothstep(.0,.48,_on_floor)
        var spin:=Pair.turn(progress)*(-1. if _reverse else 1.)
        var turn:=spin if action==Pair.TURN or _both else .0
        var follow:=-spin if action==Pair.FOLLOW or _both else .0
        var sway:=.046*sin(beat*PI*.5)
        var them:=yaw+PI+turn+sway
        p.yaw=lerp_angle(p.yaw,yaw+follow+sway,advance)
        avatar.rotation.y=p.yaw
        partner.rotation.y=lerp_angle(partner.rotation.y,them,maxf(advance,1.-exp(-dt*14.)))
        partner.position=spot-_axis*(.251*close)+Vector3.UP.cross(_axis)*(.042*close)
        if (action==Pair.TURN or _both) and progress>.22 and progress<.76:
            partner.attention=Vector3.INF
        if (action==Pair.FOLLOW or _both) and progress>.22 and progress<.76:
            avatar.attention=Vector3.INF
    partner.advance(dt,true)
    if ready:
        pair.pose(avatar,partner,beat,smoothstep(.04,.55,_on_floor),action,progress,_both and action!=0,_whisper)
        foley.move(avatar,partner,beat,action,progress)
        _frame(dt,close)
    partner.bracelet(pulse,true)
    var center:=viewer.lerp(partner.position,.5)
    crowd.light(center,game.camera.global_position-club.ORIGIN-center,partner.colour,smoothstep(.0,.67,age),pulse)

func tick(dt: float) -> void:
    var viewer: Vector3=game.player.global_position-club.ORIGIN
    viewer.y=.0
    var now: float=club.programme._rhythm/Beat.BEAT
    if partner:
        # Keep a continuous clock even if a driver reports the same audio
        # block twice or playback resumes after the pause menu.
        beat+=dt/Beat.BEAT
        beat+=clampf(now-beat,-dt*.32,dt*.32)
    else:
        beat=now
    pulse=1.-smoothstep(.02,.31,absf(beat-roundf(beat)))
    if partner:
        club.programme._banter=maxf(4.,club.programme._banter)
        _step_pair(dt,viewer)
        if partner and ready and _victory and not invited and action not in [Pair.FLIRT,Pair.SLOW] and not _done:
            var invitation:=crowd.candidates(viewer,_look,offer,partner)
            if invitation and invitation!=offer:
                invitation.greeting=1.57
            offer=invitation
        else:
            offer=null
    else:
        picked=_candidate()
    crowd.tick(dt,beat,viewer,picked,partner,pulse)

func stamp(contacts) -> void:
    for g in crowd.people:
        contacts.actor(g,g.global_position)

func draw(d) -> void:
    Strip.draw(self,d)

