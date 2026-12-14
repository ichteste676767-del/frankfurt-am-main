extends Node3D
## A small, open game on the Sachsenhausen side of the Eiserner Steg.
## No mode change or input capture. Anyone can run through the ball or
## walk off mid-play. Only an advertised E starts a deliberate kick.
const Ball=preload("res://bolz/ball.gd")
const Ground=preload("res://bolz/platz.gd")
const Friend=preload("res://bolz/spieler.gd")
const Kick=preload("res://bolz/tritt.gd")
const Crowd=preload("res://bolz/publikum.gd")
const Sound=preload("res://bolz/ton.gd")
const Path=preload("res://bolz/gehweg.gd")
const Overlay=preload("res://bolz/anzeige.gd")
const ORIGIN:=Vector3(452.2381,.0,140.2003)
const YAW:=-2.727
const CENTRE:=Vector3(448.675,.0,132.105)
const SPOT:=Vector3(.0,.0,Ball.SPOT)
const HOME:=Vector3(.0,.0,Ball.LINE-.54)
const WING:=Vector3(2.83,.0,7.77)
const OFFER:="Passen  ·  für Schuss halten"
const RELEASE:="Zielen  ·  zum Schuss loslassen"
const TAP:=.18
const FULL:=.87
enum { WAIT, LOOSE, FEED, TRAP, RETURN, SHOT, OUT }
var game
var visible_actors: Array[Friend]=[]
var ground: Ground
var ball: Ball
var keeper: Friend
var mate: Friend
var sound: Sound
var crowd:=Crowd.new()
var overlay:=Overlay.new()
var _path:=Path.new()
var _pose:=Kick.new()
var _ray:=PhysicsRayQueryParameters3D.new()
var _clock:=.0
var _debt:=.0
var _player:=Vector3.ZERO
var _velocity:=Vector3.ZERO
var _eligible:=false
var _receiver: Friend
var _striker: Friend
var _state:=WAIT
var _time:=.0
var _opening:=.0
var _invited:=false
var _again:=.0
var _hold:=.0
var _last_nudge:=.0
var _touch:=.0
var _user_shot:=false
var _post:=false
var _tunnel:=false
var _aim_x:=.0
var _keeper_at:=.0
var _reach_x:=.0
var _idle:=.0
var _pass_to_user:=false
var _frame_hit:=.0
var _out_timer:=.0
var _fell:=false
var _splash:=false
var _result:=.0
var _actor: Node3D
var _rebound:=.0
var charging:=false
var playing:=.0
var goals:=0
var saves:=0
var passes:=0
var rounds:=0
var shots:=0
var power:=.0
var outcome:=""
var touches:=0

func setup(world) -> void:
    game=world
    position=ORIGIN
    rotation.y=YAW
    set_process(false)
    _ray.collision_mask=1
    # Reserve the actual goal and clear run-up before the first crowd tick
    # after fast travel, while leaving its flanks and the bridge accessible.
    _path.setup(game.leben.ways,ORIGIN,YAW)

func _open() -> void:
    ground=Ground.new()
    add_child(ground)
    ground.setup()
    _ray.exclude=[ground.frame.get_rid()]
    keeper=Friend.new()
    mate=Friend.new()
    add_child(keeper)
    add_child(mate)
    keeper.join(true,HOME)
    mate.join(false,WING)
    visible_actors.assign([keeper,mate])
    sound=Sound.new()
    add_child(sound)
    if game.klang._enabled: sound.setup(game.klang.mix.exterior)
    _start()

func _start() -> void:
    ball=Ball.new()
    _state=WAIT
    _time=.0
    _clock=.0
    _debt=.0
    _idle=7.6
    _actor=null
    _invited=false
    _opening=.0
    _receiver=null
    _striker=null
    _hold=.0
    _pass_to_user=false
    _again=.0
    _last_nudge=.0
    _touch=.0
    _user_shot=false
    _out_timer=.0
    _fell=false
    _splash=false
    ground.shade.show()
    _frame_hit=.0
    _result=.0
    _rebound=.0
    _eligible=false
    charging=false
    goals=0
    saves=0
    passes=0
    rounds=0
    shots=0
    power=.0
    outcome=""
    touches=0
    playing=.0
    overlay.clear()
    _pose.clear()
    keeper.position=HOME
    keeper.rotation.y=PI
    mate.position=WING
    mate.rotation.y=-2.35
    for actor in visible_actors:
        actor.cue_time=.0
        actor.velocity=Vector3.ZERO
        actor.kick.clear()
        if actor.hold: actor.hold.reset()
        if actor.stand: actor.stand.clear()
    ground.football.transparency=.0
    ground.age=1.
    ground.effect.hide()
    ground.update(ball,.0)

func _close() -> void:
    visible_actors.clear()
    sound.quiet()
    for node in [ground,keeper,mate,sound]: node.queue_free()
    sound=null
    ground=null
    keeper=null
    mate=null
    ball=null
    _receiver=null
    _striker=null
    _actor=null
    overlay.clear()
    _pose.clear()
    charging=false
    playing=.0

func reset() -> void:
    if ground:
        _cancel()
        sound.quiet()
        _start()
    if game and game.prompt in [OFFER,RELEASE]: game.prompt=""

func _exit_tree() -> void:
    _path.release()

func _can_play() -> bool:
    var player=game.player
    return game.screen=="play" and player.state=="foot" and absf(_player.y)<.31 and player.social_lock<=.0 \
        and player.is_on_floor() and player.parkour==null and not is_finite(player.view_yaw) \
        and not game.club.in_club and not game.fahren.active and not game.rad.active and not game.boot.active \
        and not game.handy.active and not game.linse.active and not game.lens_scope.engaged \
        and not game.sprueche.active and game.encounter.remaining<=.0 and not game.nachtleben.active \
        and game.streit.selected==game.streit.HANDS and not game.streit.aiming and game.ordnung.level()==0

func _aim() -> Vector3:
    var a: float=game.camera.yaw-YAW
    return Vector3(sin(a),.0,cos(a))

func _in_reach() -> bool:
    if _again>.0 or _state==OUT or ball.p.y>.64: return false
    var delta:=Ball.flat(ball.p-_player)
    var reach:=.984+.25*smoothstep(.35,2.4,_velocity.dot(delta.normalized()))
    if delta.length_squared()>reach*reach: return false
    # Nobody can play a ball through the net from behind.
    return _player.z<Ball.LINE+.01 or absf(_player.x)>Ball.W+.42

func use() -> bool:
    if not ground or game.prompt!=OFFER or charging: return false
    if not _can_play() or not _in_reach(): return false
    _release_npc()
    _change(LOOSE)
    _user_shot=false
    _actor=game.player.avatar
    set_process(true)
    charging=true
    _hold=.0
    power=.0
    playing=15.
    game.prompt=""
    return true

func _cancel() -> void:
    charging=false
    _pose.clear()
    set_process(false)
    if game.prompt==RELEASE: game.prompt=""

# A menu suspends physics. Releasing E over a map or pause menu must
# never fire a buffered kick on return to the street.
func _process(_dt: float) -> void:
    if game.screen!="play" or not charging: _cancel()

func _held() -> bool:
    if Input.is_key_pressed(KEY_E): return true
    for device in Input.get_connected_joypads():
        if Input.is_joy_button_pressed(device,JOY_BUTTON_X): return true
    return false

func _change(next: int) -> void:
    _state=next
    _time=.0

func _release_npc() -> void:
    if _striker: _striker.kick.held=.0
    _striker=null
    _receiver=null

func _say(actor: Friend,line: String,span:=2.25) -> void:
    if not _eligible or game.hud._caption_left>.0: return
    overlay.say(actor,line,span)
    actor.focus=_player+Vector3.UP*1.52
    actor.look_time=minf(span,1.35)

func _take_control() -> void:
    if _result>.0:
        # A quick follow-up after the third save starts the next game even
        # while the previous result is still being shown.
        _result=.0
        goals=0
        saves=0
        outcome=""
        overlay.clear()
    if playing<=.0 and not _invited:
        _say(mate,"Bis drei! Spiel ab, ich geb ihn dir wieder.",3.1)
    _release_npc()
    _user_shot=false
    _change(LOOSE)
    playing=16.
    _actor=game.player.avatar
    touches+=1

func _at_shoe(actor: Node3D,at: Vector3) -> Vector3:
    return actor.to_local(to_global(at))

func _trap(at: Vector3,speed: float,dt: float) -> void:
    var next:=ball.p.move_toward(at,dt*speed)
    var step:=next-ball.p
    if step.length_squared()>.00001:
        var axis:=Vector3.UP.cross(step)
        if axis.length_squared()>.00001:
            ball.orientation=(Basis(axis.normalized(),axis.length()/Ball.R)*ball.orientation).orthonormalized()
    ball.p=next
    ball.kick(Vector3.ZERO)

func _foot(at: Vector3,direction: Vector3) -> Vector3:
    return Ball.flat(at)+direction*.493+direction.cross(Vector3.UP)*.138+Vector3.UP*Ball.R

func shot_velocity() -> Vector3:
    # Mouse yaw is authoritative. Looking up adds loft, a late shot can
    # clear the crossbar. There is deliberately no snap to the goal.
    var lift:=clampf((game.camera.pitch+.081)*2.,-.53,.98)
    var speed:=lerpf(8.27,13.83,power)
    # Both feet aim at the same point about eight metres ahead. Without
    # this parallax correction the right boot biases every shot 30 cm.
    var focus:=Ball.flat(_player)+_aim()*8.05
    var direction:=Ball.flat(focus-ball.p).normalized()
    return direction*speed+Vector3.UP*clampf(.61+3.81*power+2.42*lift,.27,6.65)

func _prepare(dt: float) -> void:
    if not _eligible or _actor!=game.player.avatar or _player.distance_squared_to(ball.p)>2.7:
        _cancel()
        return
    _hold+=dt
    power=smoothstep(TAP,FULL,_hold)
    var facing:=_aim()
    if _velocity.length()<.86:
        game.player.turn_to(game.camera.yaw,dt,10.)
        game.player.avatar.rotation.y=game.player.yaw
    var foot:=_foot(_player,facing)+facing.cross(Vector3.UP)*.158
    _trap(foot,maxf(3.84,_velocity.length()+2.13),dt)
    var contact:=_at_shoe(_actor,ball.p)
    if _held():
        _pose.wind(contact,minf(1.,_hold/.26)*(.44+.56*power),-1.)
        return
    charging=false
    set_process(false)
    _take_control()
    _pose.start(contact,.5 if _hold<TAP else lerpf(.57,1.,power))
    _again=.235
    _touch=.0
    _last_nudge=.0
    _post=false
    _tunnel=false
    if _hold<TAP:
        _pass(mate.position,mate,2.04)
        _pass_to_user=true
        passes+=1
        if passes%3==1:
            _say(mate,"Lauf durch! Kommt zurück.",1.67)
            mate.gesture("nod",.43)
    else:
        _user_shot=true
        shots+=1
        _change(SHOT)
        crowd.look(self,ball.p)
        _keeper_at=keeper.position.x
        var velocity:=shot_velocity()
        var travel: float=clampf((HOME.z-ball.p.z)/maxf(.22,velocity.z),.0,1.7)
        _aim_x=ball.p.x+velocity.x*travel
        _reach_x=clampf(_aim_x,-1.23,1.23)
        ball.kick(velocity)
        sound.play(Sound.BOOT,ball.p,.74+.21*power,1.07-.14*power)

func _player_contact() -> void:
    if not _eligible or _again>.0 or ball.p.y>.52 or _state==OUT: return
    var delta:=Ball.flat(ball.p-_player)
    if delta.length_squared()>1.4*1.4: return
    if _state==RETURN and delta.length()<.794 and (ball.v.dot(delta)<=.0 or ball.v.length()<.96):
        _take_control()
        _again=.097
        _touch=.35
        ball.kick(Vector3.ZERO)
        _pose.start(_at_shoe(_actor,ball.p),.16)
        sound.play(Sound.BOOT,ball.p,.29,1.26)
        return
    var speed:=_velocity.length()
    if _touch>.0 and speed<1.6 and delta.length()<1.19 and ball.v.length()>speed+.48:
        # A check with the sole on stopping keeps the ball within reach.
        ball.kick(ball.v*.28)
    if delta.length_squared()>.584*.584 or _last_nudge>.0: return
    if speed<.36 and ball.v.length()<.6: return
    if delta.dot(_velocity-ball.v)<-.03: return
    _take_control()
    var direction:=_velocity.normalized()
    if speed<.36:
        direction=delta.normalized()
    else:
        direction=direction.lerp(delta.normalized(),.188).normalized()
    ball.kick(direction*clampf(speed+.51,1.42,6.59)+Vector3.UP*(.24+.066*speed))
    _last_nudge=.183
    _touch=.58
    _pose.start(_at_shoe(_actor,ball.p),.22)
    sound.play(Sound.BOOT,ball.p,.26+minf(.26,speed*.053),1.25)
    _user_shot=true
    _post=false
    _tunnel=false

func _pass(target: Vector3,receiver: Friend,finish: float) -> void:
    var offset:=Ball.flat(target-ball.p)
    ball.kick(offset.normalized()*Ball.pass_speed(offset.length(),ball.wet,finish))
    _receiver=receiver
    _change(FEED if receiver else RETURN)
    sound.play(Sound.BOOT,ball.p,.59,1.09)

func _available() -> bool:
    return _eligible and _player.z>.24 and _player.z<Ball.LINE-.94 and _player.x>-3.06 and _player.x<5.7

func _give_target() -> Vector3:
    if not _pass_to_user or not _available(): return SPOT
    var point:=_foot(_player,_aim())+_velocity*.36
    return Vector3(clampf(point.x,-2.62,5.2),.0,clampf(point.z,.38,Ball.LINE-.47))

func _collect(actor: Friend,offer: bool) -> void:
    _striker=actor
    _receiver=null
    _user_shot=false
    _pass_to_user=offer
    _change(TRAP)
    actor.cue_time=.0
    ball.kick(Vector3.ZERO)
    sound.play(Sound.BOOT,ball.p,.24,1.27)

func _npc_touch(dt: float) -> void:
    var target:=_give_target()
    var next: Friend
    if not _pass_to_user:
        if _striker==mate and _idle<=.0:
            next=keeper
            target=keeper.position
        elif _striker==keeper:
            next=mate
            target=mate.position
            _idle=8.7
    var direction:=Ball.flat(target-_striker.position).normalized()
    _trap(_foot(_striker.position,direction),3.7,dt)
    var local:=_at_shoe(_striker,ball.p)
    var wait:=.39 if _striker==mate else .57
    if _time<wait:
        _striker.kick.wind(local,.56*smoothstep(.09,wait,_time))
        return
    _striker.kick.start(local,.56)
    _striker=null
    _pass(target,next,1.45 if next else .97)
    if not next:
        if _pass_to_user and _available() and playing>.0: playing=16.
    else:
        _pass_to_user=false

func _score(goal: bool) -> void:
    if _result>.0: return
    _user_shot=false
    playing=16.
    if goal:
        goals+=1
        outcome="PFOSTEN REIN" if _post else "TUNNEL" if _tunnel else "TOR"
        mate.gesture("cheer" if goals==3 else "clap",1.77)
        keeper.gesture("shrug",.74)
        sound.play(Sound.CLAP,mate.position+Vector3.UP*1.25,.67)
        crowd.look(self,HOME,true)
        if goals==3:
            _say(mate,"Drei! So, jetzt Revanche.",2.75)
        elif _tunnel:
            _say(keeper,"Ei, durch die Beine! Das zählt nur einfach.")
        elif _post:
            _say(mate,"Alu und rein! Genauso war’s geplant.")
        else:
            _say(mate,["Sauber! Noch zwei.","Einer fehlt. Komm, den machste!"][goals-1])
    else:
        saves+=1
        outcome="GEHALTEN"
        keeper.gesture("nod" if saves<3 else "cheer",.84)
        if saves==3:
            _say(keeper,"Drei gehalten! Noch ’ne Runde?",2.7)
        else:
            _say(keeper,["Hab ich! Probier’s mal ins Eck.","Zwei gehalten. Einer fehlt mir noch."][saves-1])
    _rebound=.7
    if goals>=3 or saves>=3:
        rounds+=1
        _result=3.15
    overlay.mark(outcome,goals,saves,_result>.0)

func _deflection(was: Vector3) -> void:
    if not _user_shot or ball.v.z<.0: return
    var line:=keeper.position.z-.215
    if was.z>line or ball.p.z<line: return
    var sample:=was.lerp(ball.p,clampf((line-was.z)/maxf(.0001,ball.p.z-was.z),.0,1.))
    var dx:=sample.x-keeper.position.x
    if sample.y<.166 and absf(dx)<.078 and ball.v.z>5.3 and keeper.kick.guard>.72:
        _tunnel=true
        return
    var reach:=.391+(.193 if sample.y<.48 else .233)*keeper.kick.guard
    if absf(dx)>reach or sample.y>1.61: return
    if keeper.position.z<Ball.LINE-2.4: return
    keeper.kick.block=1.
    keeper.kick.reach=_at_shoe(keeper,sample)
    keeper.kick.reach.z=.36
    ball.p=sample
    ball.kick(Vector3(clampf(dx*4.25,-2.1,2.1),1.45,-minf(4.5,ball.v.length()*.42)))
    sound.play(Sound.BOOT,ball.p,.78,.85)
    _score(false)
    _change(LOOSE)

func _over_edge(dt: float) -> bool:
    # A high miss can roll off the quay. The bridge above the same water
    # stays solid, so check for the actual deck before leaving the pavement.
    if not _fell:
        if ball.p.z<18.6: return false
        var point:=to_global(ball.p)
        if not game.city.river.water_at(point): return false
        _ray.from=Vector3(point.x,.58,point.z)
        _ray.to=_ray.from-Vector3.UP*1.6
        if not get_world_3d().direct_space_state.intersect_ray(_ray).is_empty(): return false
        _fell=true
        ground.shade.hide()
    ball.p+=ball.v*dt-Vector3.UP*(.5*Ball.GRAVITY*dt*dt)
    ball.v.y-=Ball.GRAVITY*dt
    var where:=to_global(ball.p)
    var level: float=game.city.river.surface_at(where)
    if ball.p.y<level+.025:
        if not _splash and game.klang._enabled:
            game.klang.mix.play("sprung",.094,1.52,where)
        _splash=true
        ball.p.y=level+.025
        ball.v=Ball.flat(ball.v)*exp(-dt*9.7)
    return true

func _flight(dt: float) -> void:
    if _state==OUT and _over_edge(dt): return
    var last:=ball.p
    ball.step(dt)
    if ball.hits&Ball.BOUNCE:
        sound.play(Sound.STONE,ball.p,minf(.68,ball.force*.135),1.22-ball.force*.04)
    if ball.hits&Ball.FRAME:
        _post=true
        if _frame_hit<=.0:
            sound.play(Sound.PIPE,ball.p,.91)
            _frame_hit=.21
    if ball.hits&Ball.NET: sound.play(Sound.CORD,ball.p,.67)
    if _user_shot: _deflection(last)
    if ball.hits&Ball.GOAL:
        if _user_shot: _score(true)
        _change(LOOSE)
    if ball.v.length_squared()>.09 and (ball.p.x<-.92 or absf(ball.p.x)>4. or ball.p.z>14.27 or ball.p.z<2.8):
        _obstacle(last)
    if _state==OUT: return
    if _state in [LOOSE,SHOT] and crowd.rebound(self,ball):
        sound.play(Sound.BOOT,ball.p,.42,1.08)
        _user_shot=false
        _change(LOOSE)
    if ball.p.x<-3.42 or ball.p.x>7.72 or ball.p.z<-.45 or ball.p.z>18.6:
        _change(OUT)
        _out_timer=1.49
        _release_npc()
        _user_shot=false
        if playing>.0: _say(mate,"Aus! Nimm den zweiten.",1.59)
    if _state==SHOT and (ball.p.z>Ball.LINE+Ball.R or _time>1.57 or ball.v.z<.0):
        _user_shot=false
        _change(LOOSE)
        if _post:
            _say(mate,"Der Pfosten wackelt noch.",1.88)
        elif ball.p.z>Ball.LINE+Ball.R and playing>.0:
            _say(keeper,"Der Main zählt nicht!",1.72)

func _obstacle(last: Vector3) -> void:
    var dir:=(ball.p-last).normalized()
    if dir.length_squared()<.1: return
    _ray.from=to_global(last)
    _ray.to=to_global(ball.p+dir*Ball.R)
    var hit:=get_world_3d().direct_space_state.intersect_ray(_ray)
    if hit.is_empty() or hit.normal.y>.65: return
    var n: Vector3=global_basis.inverse()*hit.normal
    if n.dot(ball.v)>=.0: return
    ball.p=to_local(hit.position)+n*(Ball.R+.007)
    ball.kick(ball.v.bounce(n)*.62)
    sound.play(Sound.STONE,ball.p,.58,.91)

func _restart(dt: float) -> void:
    _out_timer-=dt
    var fade:=smoothstep(1.34,1.49,_time) if _fell else smoothstep(.59,1.31,_time)
    ground.football.transparency=fade
    if _out_timer>.0: return
    if mate.position.distance_to(Ground.BAG)>.79 and _time<3.6: return
    ground.football.transparency=.0
    ground.shade.show()
    _fell=false
    _splash=false
    ball=Ball.new()
    ball.p=Ground.BAG+Vector3.UP*.378
    _collect(mate,playing>.0)

func _retriever() -> Friend:
    if charging or _state in [SHOT,OUT] or _rebound>.0: return null
    if _state==TRAP: return _striker
    if _state==FEED: return _receiver
    if _state==WAIT:
        if _idle>.0 or _player.distance_squared_to(SPOT)<3.54*3.54: return null
        return mate
    if _state==RETURN and ball.v.length_squared()>.12: return null
    if _time<.51 or ball.p.y>.65 or _touch>.0: return null
    var close:=Ball.flat(ball.p-_player).length()
    if _available() and close<1.46 and _time<10.: return null
    if _state==RETURN and not _available() and ball.v.length_squared()<.15:
        _change(WAIT)
        _idle=5.1
        return null
    if ball.p.z>10.9 or ball.in_net: return keeper
    return mate

func _movement(dt: float) -> void:
    var field:=_retriever()
    var centre:=HOME
    var side:=WING
    var front:=Ball.flat(ball.p)
    var guard:=.0
    var toward:=front
    var wing_look:=front
    var lean:=_state==SHOT
    var defending:=field!=keeper and _state!=FEED and _state!=OUT
    if defending:
        var shift:=.245*sin(2.17*_clock)+.117*sin(3.41*_clock)
        centre.x=clampf(ball.p.x*.23+shift,-.9,.9)
        guard=.88 if _available() or _state==SHOT else .41
        if lean:
            var delay:=.268+.067*sin(2.17*shots)
            centre.x=_keeper_at if _time<delay else _reach_x
            guard=1.
            toward=Vector3(.0,.0,keeper.position.z-4.)
            var crossing: float=(keeper.position.z-.215-ball.p.z)/maxf(.01,ball.v.z)
            if crossing<.165 and crossing>-.01 and absf(_aim_x)<1.86:
                keeper.kick.block=maxf(keeper.kick.block,1.-smoothstep(.0,.165,crossing))
                keeper.kick.reach=_at_shoe(keeper,Vector3(_aim_x,ball.p.y+ball.v.y*crossing,HOME.z-.21))
        if _available() and _state==WAIT: toward=_player
    if playing>.0:
        side.z+=clampf((_player.z-Ball.SPOT)*.36,-1.44,1.27)+sin(_clock*1.43)*.49
        side.x+=.326*sin(_clock*1.22)
        if _player.x>1.42: side.x+=1.02
    if _state==OUT:
        side=Ground.BAG-Vector3(.38,.0,-.32)
        wing_look=Ground.BAG
        if mate.position.distance_to(side)<.43 and mate.cue!="crouch":
            mate.gesture("crouch",.63)
    elif mate.cue_time>.0 and field!=mate:
        side=mate.position
        wing_look=_player
    if keeper.cue_time>.0 and not lean and field!=keeper:
        centre=keeper.position
        toward=_player
    if field:
        var point:=front
        if _state==TRAP:
            point=field.position
            if field==keeper: toward=_give_target() if _pass_to_user else mate.position
            else: wing_look=_give_target() if _pass_to_user or _idle>.0 else keeper.position
        elif _state==FEED:
            # Stay open for the pass. Do not sprint into one's own return.
            point=field.position
        else:
            var behind:=front.direction_to(SPOT)
            if _available(): behind=front.direction_to(Ball.flat(_player))
            var lead:=Ball.flat(ball.v)*.175
            point=front+lead-behind*.39
            if absf(point.x)<Ball.W+.28 and point.z>Ball.LINE-.16:
                point.z=Ball.LINE+.08
                if front.z>Ball.LINE+Ball.DEPTH+.09:
                    point.z=front.z+.2
        if field==keeper: centre=point
        else: side=point
    _around_goal(keeper,centre,dt,toward,1.79 if lean else 4.7 if field==keeper else 3.18,lean)
    _around_goal(mate,side,dt,wing_look,4.92 if field==mate else 3.45,false)
    if field and _state!=TRAP:
        var dist:=Ball.flat(field.position-ball.p).length()
        if dist<.69 and ball.p.y<.6:
            _collect(field,_pass_to_user if _state==FEED else playing>.0 or _available() and _invited)
        elif _state==FEED and (_time>3.1 or ball.v.length_squared()<.1):
            _change(LOOSE)
        elif _state in [LOOSE,RETURN] and _time>7. and dist>1.5:
            _change(OUT)
            _out_timer=1.31
            _user_shot=false
            _release_npc()
    if keeper.footstep: sound.play(Sound.STEP,keeper.position,.147)
    if mate.footstep: sound.play(Sound.STEP,mate.position,.169,1.14)
    var wet: float=game.city.weather.rain
    keeper.perform(dt,ball.p,_player,wet,guard)
    mate.perform(dt,ball.p,_player,wet,.0)

func _around_goal(actor: Friend,target: Vector3,dt: float,where: Vector3,pace: float,strafe: bool) -> void:
    # Leave space for the handles at either end of the pop-up net. When
    # retrieving a miss, go round the nearer post in both directions.
    var p:=actor.position
    var far_side:=p.z>Ball.LINE+.39
    if far_side!=(target.z>Ball.LINE+.39) and absf(p.x)<Ball.W+.37:
        var x:=1. if p.x+target.x>=.0 else -1.
        target=Vector3(x*(Ball.W+.68),.0,Ball.LINE+(1.42 if far_side else -.51))
    elif far_side!=(target.z>Ball.LINE+.39) and absf(p.z-Ball.LINE-.39)<1.03:
        target.x=signf(p.x)*(Ball.W+.53)
    target.x=clampf(target.x,-2.73,8.)
    target.z=clampf(target.z,.05,19.5)
    actor.dash(dt,target,where,pace,_player,strafe)

func _invite(dt: float) -> void:
    var d:=_player.distance_to(SPOT)
    if d>12.:
        _opening=.0
        _invited=false
    if not _eligible or d>5.85 or _invited: return
    _opening+=dt
    if _opening<.077: return
    _invited=true
    _idle=maxf(_idle,7.4)
    if playing<=.0 and _state in [WAIT,RETURN]:
        mate.gesture("wave",1.39)
        _say(mate,"Ei, komm! Drei Tore gegen drei Paraden.",2.89)
        keeper.gesture("hands_hips",.85)

func _bookkeeping(dt: float) -> void:
    _clock+=dt
    _time+=dt
    playing=maxf(.0,playing-dt)
    _touch-=dt
    _again-=dt
    _last_nudge-=dt
    _idle-=dt
    _frame_hit-=dt
    _rebound-=dt
    if _result>.0:
        _result-=dt
        if _result<=.0:
            goals=0
            saves=0
            outcome=""
    overlay.tick(dt)
    _pose.advance(dt)

func tick(dt: float) -> void:
    var at: Vector3=game.player.global_position
    var distance:=at.distance_squared_to(CENTRE)
    if not ground:
        if distance>48.*48.: return
        _open()
    elif distance>55.*55.:
        _close()
        return
    _debt+=dt
    if distance>25.*25. and _debt<.089: return
    dt=minf(.124,_debt)
    _debt=.0
    _player=to_local(at)
    _velocity=Ball.flat(global_basis.inverse()*game.player.velocity)
    _eligible=_can_play()
    _bookkeeping(dt)
    sound.ear=_player
    ball.wet=clampf(game.city.sectors.boden._wet,.0,1.)
    _invite(dt)
    ball.hits=0
    if charging:
        _prepare(dt)
    else:
        if _state==TRAP: _npc_touch(dt)
        else: _flight(dt)
        if _state==OUT: _restart(dt)
        else: _player_contact()
    _movement(dt)
    if _eligible and _actor==game.player.avatar:
        _pose.apply(_actor,true)
    else:
        _pose.clear()
    if _eligible and game.prompt=="":
        if charging: game.prompt=RELEASE
        elif _in_reach(): game.prompt=OFFER
    ground.update(ball,dt)
    ground.illuminate(game.city.weather.daylight)

func draw(display) -> void:
    if not ground or not _eligible or game.screen!="play": return
    overlay.draw(self,display)
