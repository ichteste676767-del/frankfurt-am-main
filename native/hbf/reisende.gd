extends Node3D
## Frankfurt (Main) Hbf • People in the station's continuous local space.
## Driven only by Hauptbahnhof. No world triggers, saves or physics bodies.
const Guest=preload("res://hbf/pendler/gast.gd")
const Station=preload("res://hbf/lage.gd")
const Roster=preload("res://hbf/pendler/fahrplan.gd")
const Paths=preload("res://hbf/pendler/wege.gd")
const Chat=preload("res://hbf/pendler/gespraech.gd")
const Contact=preload("res://hbf/pendler/kontakt.gd")
var game
var people: Array[Guest]=[]
var cast: Dictionary
var walk:=Paths.new()
var chat:=Chat.new()
var contact:=Contact.new()
var time:=.0
var sun:=.0
var wet:=.0
var approach:=-1.
var nose:=-77.5
var opening:=1.
var _front:=Vector2.LEFT
var _eye:=Vector2.ZERO
var _cam: Camera3D
var _last:=Vector2.INF
var _distant:=.0
var _gliding: Array[Guest]=[]
var _sheltered:=false
var _oblique:=false
var _posed_eye:=Vector2.INF
var _posed_front:=Vector2.ZERO
var _hug_clock:=-1.
var embraces:=0
var reunions:=0
var long_wait:=.0

func setup(owner_) -> void:
    if not people.is_empty():
        return
    game=owner_
    if game and "camera" in game:
        _cam=game.camera as Camera3D
    contact.name="Bodenkontakt"
    add_child(contact)
    contact.top_level=true
    contact.global_transform=Transform3D.IDENTITY
    var rise:=.0
    var hall:=get_parent().get_node_or_null("Empfang/Granit") if get_parent() else null
    if hall is Node3D:
        rise=clampf(hall.position.y,.0,.04)
    contact.enter(global_transform,rise)
    Roster.build(self)
    # A ride can be the very first thing the player sees. Allocate the
    # shared gait bank during loading, not on the first close pass of a
    # pedestrian in the moving view. Existing city users share this data.
    var first: Guest=cast.arne
    first.figure.locomotion(.016,Vector3.ZERO,.0,Vector3.ZERO,true)
    if first.figure.hold:
        first.figure.hold.reset()

func reset() -> void:
    chat.reset()
    _last=Vector2.INF
    walk._last=Vector2.INF
    approach=-1.
    _distant=.0
    _gliding.clear()
    for p in people:
        if _oblique:
            p.visible=true
        if p.in_coach or p.exiting:
            p.exiting=false
            p.in_coach=false
            p.pos=Vector2(p.door,1.02)
            p.start()
        p.first_pose=true
    _oblique=false

func use() -> bool:
    return chat.use(self)

func arrival() -> void:
    if people.is_empty():
        return
    chat.reset()
    _hug_clock=-1.
    approach=.0
    opening=.0
    nose=-212.
    # The player has just changed reference frame. Only the three people
    # involved in this arrival restart. Everyone else keeps their errand.
    var a: Guest=cast.mara
    a.companion=false
    a.start(0,true)
    for p: Guest in [cast.jule,cast.arne]:
        p.door=-86. if p.role=="jule" else -99.
        p.companion=false
        p.in_coach=true
        p.exiting=false
        p.pos=Vector2(nose+p.door-Station.STOP,3.01)
        p.start()
        p.facing=Vector2.UP
        p.rotation.y=PI
    if cast.kim.pos.x< -69.:
        cast.kim.stay=minf(4.76,cast.kim.stay)

func _train(dt: float) -> void:
    if approach<.0:
        return
    approach+=dt
    if game and "hbf" in game and game.hbf and game.hbf.train:
        nose=to_local(game.hbf.train.global_position).x
        opening=game.hbf.opening
    else:
        # Standalone motion tests can run before the train is installed.
        nose=lerpf(-212.,Station.STOP,1.-pow(1.-clampf(approach/22.,.0,1.),2.))
        opening=smoothstep(22.67,24.19,approach)
    var done:=true
    for p: Guest in [cast.jule,cast.arne]:
        if not p.in_coach:
            continue
        p.pos.x=nose+p.door-Station.STOP
        p.position=Vector3(p.pos.x,Station.PLATFORM,p.pos.y)
        var wait:=24.14 if p.role=="jule" else 24.91
        if opening<.965 or absf(nose-Station.STOP)>.052 or approach<wait:
            done=false
            continue
        var clear:=absf(walk.player.x-p.door)>.89 or walk.player.y<.46 or walk.player.y>3.74
        for other in people:
            if other==p or other.in_coach:
                continue
            if absf(other.pos.x-p.door)<.82 and other.pos.y>.62:
                clear=false
        if clear:
            p.in_coach=false
            p.exiting=true
        else:
            done=false
    if done and approach>41.:
        approach=-1.

func _story(p: Guest,dt: float) -> void:
    var friend: Guest=p.partner
    if not friend or p.stay<=.0 or p.seat:
        return
    var meet:=p.task in ["flowers","meet","hello"]
    var married:=p.role=="erwin" or p.role=="ruth"
    var d:=friend.pos.distance_to(p.pos)
    if friend.in_coach or friend.exiting or friend.stay<=.0 or friend.leg!=p.leg:
        if p.together>.0 and friend.leg!=p.leg:
            p.stay=.0
            return
        if p.leg>0 and friend.leg>p.leg and p.laps==friend.laps and p.beat>3.:
            p.stay=.0
            return
        if meet or p.task in ["map","chat"]:
            p.stay=maxf(p.stay,4.7)
            if d<6.4 and not friend.in_coach:
                p.facing=p.pos.direction_to(friend.pos)
                p.shared_attention=friend.global_position+Vector3.UP*(friend.figure.height*.92)
                if meet and d>2.48 and d<5.6:
                    p.recognition=1.
                    p.idle="listen"
                    p.happy=.76
        return
    if d>4.5 or not (meet or p.task in ["map","chat"]):
        return
    p.together+=dt
    if p.together<=dt*1.1:
        p.stay=8.6 if meet else p.stops[p.leg].time
        if meet and not p.follows:
            reunions+=1
    p.exchange(p.together,true)
    if married:
        if p.role=="erwin":
            p.idle="listen"
            if p.together<5.7 and p.listen<=.0:
                p.gaze.y=.4
                p.shared_attention=Vector3.INF
        elif p.together>3.4 and p.together<5.92:
            p.aiming=to_global(Vector3(-74.,4.,.0))
            p.gesture=1.
            p.shared_attention=p.aiming
            p.facing=p.pos.direction_to(Vector2(-74.,.0))
        return
    if meet:
        p.companion=true
        p.happy=.74
        if p.task=="hello":
            p.recognition=1. if p.together<1.38 and p.follows else .0
            p.idle="laugh" if p.together<3.12 else p.idle
        else:
            var a: Guest=cast.mara
            var b: Guest=cast.jule
            var midpoint:=Vector2(-83.065,.923)
            if p.together<1.51:
                p.recognition=1. if p.follows and p.together<1.05 else .0
                p.idle="listen" if p.follows else "laugh"
            if p.together>1.14 and p.together<5.88 and walk.player.distance_squared_to(midpoint)>1.05:
                if d<1.82:
                    p.hug=1.
                    p.shared_attention=Vector3.INF
                    p.gaze=Vector2(.11,.054)
                    p.idle="stand"
                    p.talking=.0
                    p.mark=midpoint+Vector2(-.189 if p.follows else .189,.0)
                    if a.pos.distance_to(b.pos)<.58 and _hug_clock<.0:
                        _hug_clock=time
                        embraces+=1
            else:
                p.mark=p.stops[p.leg].at
                if p.together>6.:
                    _hug_clock=-1.
    if p.task=="chat" and p.stay<.36 and p.leg>4:
        p.companion=false

func _portrait(p: Guest,dt: float) -> void:
    var lens: Guest=cast.sven if p.leg<3 else cast.saskia
    var first: Guest=cast.saskia if p.leg<3 else cast.sven
    var other: Guest=cast.yusuf
    if p.together<=.0:
        if lens.task!=p.task or first.task!=p.task or other.task!=p.task:
            p.stay=maxf(p.stay,4.2)
            p.idle="listen"
            if p==lens:
                p.gaze.y=.28
            return
        p.stay=p.stops[p.leg].time
    p.together+=dt
    var moment:=p.together
    var looking:=lens.pos if p!=lens else first.pos.lerp(other.pos,.5)
    p.facing=p.pos.direction_to(looking)
    if p.task=="proof":
        p.idle="text" if p==lens else "laugh" if moment>3.32 else "listen"
        p.happy=.74
        if p!=lens:
            p.shared_attention=lens.global_position+Vector3.UP*1.22
    elif p==lens:
        p.talking=.7 if moment<1.6 else .0
        p.idle="photo" if moment>1.3 and moment<9.5 else "talk2"
    else:
        p.idle="hands_hips" if p==other else "stand"
        if p==first and moment>3.42 and moment<5.55:
            p.recognition=1.
        p.happy=.86 if moment>2.42 else .28
        p.shared_attention=lens.global_position+Vector3.UP*1.54

func _guide(p: Guest,dt: float) -> void:
    p.shared_attention=Vector3.INF
    p.greeting=maxf(.0,p.greeting-dt)
    p.listen=maxf(.0,p.listen-dt)
    p.routine(time,sun)
    p.held_for_arrival=false
    p.wish=Vector2.ZERO
    if p.in_coach:
        p.idle="stand" if p.role=="jule" else "listen"
        p.gaze.x=sin(time*1.23+p.phase)*.24
        return
    if p.listen>.0:
        p.idle="talk2" if p.figure.prop in ["roll","business","flower"] else "talk"
        if p.figure.prop=="coffee":
            p.idle="nod"
        p.facing=p.pos.direction_to(walk.player)
        p.talking=.76 if p.listen>.58 else .0
        p.happy=.38
        p.shared_attention=to_global(Vector3(walk.player.x,Station.floor_y(walk.player.x)+1.62,walk.player.y))
        return
    if p.stay>.0:
        p.beat+=dt
        p.stay-=dt
        if p.task in ["group","proof"]:
            _portrait(p,dt)
        else:
            _story(p,dt)
        if p.stay<=.0:
            p.depart()
    if p.stay<=.0 and not p.seat:
        var delta:=p.mark-p.pos
        var length:=delta.length()
        var dest:=p.stops[p.leg]
        var through:=dest.time<=.0
        var reach:=.35 if through else .144
        if p.stalled>1.56 and length<1.36:
            reach=1.36
        if not p.exiting and length<=reach:
            p.begin_stop()
            if p.stay<=.0:
                delta=p.mark-p.pos
                length=delta.length()
                through=p.stops[p.leg].time<=.0
        if p.stay<=.0:
            var pace:=p.speed
            if through and p.pos.x>2.38:
                pace*=1.+wet*.23
            if p.companion and p.partner and p.leg==p.partner.leg:
                var lead: float=p.partner.pos.distance_to(p.partner.mark)-length
                pace*=clampf(1.-lead*.35,.43,1.23)
            if p.role in ["jule","amir"] and p.leg==0 and length>3.2 and length<8.9 and not p.exiting:
                pace=2.21
                p.gait="jog"
            if p.role=="eilig" and p.pos.x> -56. and p.leg in [1,2,3] and length>1.2:
                p.gait="jog"
                pace=2.41
            if not through:
                pace=minf(pace,sqrt(maxf(.0,5.62*(length-.064))))
            p.wish=delta.normalized()*pace
    # Stand back from the two unloading doors. Walkers already in the
    # gap continue on. Those approaching glance up, make room for the first
    # disembarking passengers, then move off at different times.
    if p.platform and approach>13.7+p.phase*.4 and approach<34.17+p.phase and p.stay<=.0 and absf(p.pos.y)<1.86:
        var upstream:=p.pos.x> -94. and p.pos.x< -88.6 and p.wish.x>.3
        var downstream:=p.pos.x> -78. and p.pos.x< -74.4 and p.wish.x<-.3
        if upstream or downstream:
            p.wish=Vector2.ZERO
            p.held_for_arrival=true
            p.facing=p.pos.direction_to(Vector2(-86.,3.2))
            p.idle="listen" if p.figure.prop!="" else "arms_crossed"
            p.shared_attention=to_global(Vector3(-86.,2.46,3.2))
    if p.seat:
        p.facing=Vector2(.0,signf(p.stops[0].look.y-p.pos.y))
    # A moving nose triggers staggered glances, followed by the head and
    # torso. Once parked, subjects look at the door or return to their task.
    var train_distance:=nose-p.pos.x
    var passing:=approach>=.0 and approach<23.88 and p.pos.x< -66. and absf(p.pos.y)<4.4 and train_distance> -32.+p.phase and train_distance<18.+p.phase
    if passing and not p.in_coach and p.hug<=.0:
        var sight:=Vector2(minf(nose,p.pos.x+7.82),3.12)
        if p.role=="kim":
            p.idle="photo"
        elif not p.seat and p.stay>.0 and p.figure.prop!="coffee":
            p.idle="listen"
        if p.stay>.0 and not p.seat:
            p.facing=p.pos.direction_to(sight)
        var head:=angle_difference(p.rotation.y,atan2(sight.x-p.pos.x,sight.y-p.pos.y))
        p.gaze.x=clampf(head,-.92,.92)
        if absf(head)<1.9 and p.idle!="photo":
            p.shared_attention=to_global(Vector3(sight.x,2.81,sight.y))
    elif not p.seat and p.stay>.0 and p.idle=="photo":
        p.gaze.y=-.086
    var to_player:=walk.player-p.pos
    p.next_glance-=dt
    p.glance-=dt
    if p.next_glance<=.0 and to_player.length_squared()<11.56 and to_player.dot(p.facing)>.02:
        p.glance=.37+.41*absf(sin(p.phase+time))
        p.next_glance=3.46+2.37*absf(cos(time+p.phase))
    if (p.glance>.0 or p.passing>.46) and p.hug<=.0 and not p.idle in ["photo","text","phone"] and not p.gait in ["phonewalk","textwalk"]:
        p.shared_attention=to_global(Vector3(walk.player.x,Station.floor_y(walk.player.x)+1.62,walk.player.y))
        if p.passing>.41:
            p.happy=.0
            p.gaze.x=signf(to_player.cross(p.facing))*.67
        else:
            p.happy+=.13

func _observer(local: Vector3) -> void:
    if _cam:
        var at:=to_local(_cam.global_position)
        var ahead:=global_basis.inverse()*(-_cam.global_basis.z)
        _eye=Vector2(at.x,at.z)
        _front=Vector2(ahead.x,ahead.z).normalized()
        contact.eye=_cam.global_position
        contact.sight=-_cam.global_basis.z
    else:
        _eye=Vector2(local.x,local.z)
        contact.eye=to_global(local+Vector3.UP*1.62)
        contact.sight=global_basis*Vector3.LEFT

func shelter(covered: bool) -> void:
    _sheltered=covered
    for p in people:
        p.shelter(covered and p.pos.x< -5.)

func _draw_people(dt: float,across_square:=false) -> void:
    contact.count=0
    _gliding.clear()
    # From a side street a character can be in the camera frustum but
    # entirely behind masonry. Test against the line through the outside
    # jamb. Expand both the lens path and the traveller with their luggage.
    # Keep walking, posing and requesting doors even behind the wall.
    var oblique:=_eye.x>2. and absf(_eye.y)>14.4
    var slope:=(absf(_eye.y)-14.4)/(_eye.x+2.) if oblique else .0
    var side:=signf(_eye.y)
    for p in people:
        var offset:=p.pos-_eye
        var d:=offset.length()
        var hidden:=oblique and d>17. and p.pos.x< -2. and side*p.pos.y-(p.pos.x+1.6)*slope>14.1
        if (oblique or _oblique) and p.visible==hidden:
            p.visible=not hidden
        p.camera_distance=d
        p.distance=p.pos.distance_to(walk.player)
        var on_screen:=not _cam or d<4.2 or offset.dot(_front)>d*.436-1.56
        var level:=3
        if d<85. and (on_screen or d<10.):
            level=0 if d<(8.71 if p.quality==0 else 7.8) else 1 if d<(17.18 if p.quality==1 else 15.6) else 2
        # A turn away used to wake up the entire shed, even people beyond
        # the 85 m cut. Retain the nearby off-axis silhouettes and shadows.
        if not on_screen and d>6.62 and d<85.:
            level=2
        p.show_pose(dt,level,on_screen,wet)
        if _sheltered and level==2:
            p.shelter(p.pos.x< -5.)
        if across_square and level<3 and on_screen and not p.seat and p.motion.length_squared()>.0025:
            _gliding.append(p)
        if level<3 and d<38. and not hidden:
            contact.person(p.global_position,p.figure)
            if p.figure.prop=="roll" and d<19.1:
                var at:=p.figure.item.global_position
                at.y=p.global_position.y+.011+contact.floor_offset
                contact._stamp(at,global_rotation.y+p.rotation.y,.54,.67,.67,.0)
    contact.multimesh.visible_instance_count=contact.count
    _oblique=oblique
    _posed_eye=_eye
    _posed_front=_front

func tick(dt: float,local_player: Vector3,daylight: float,rain: float) -> void:
    if people.is_empty():
        return
    sun=daylight
    wet=rain
    _observer(local_player)
    var player:=Vector2(local_player.x,local_player.z)
    # A shoulder switch or a fast pan can uncover a side aisle before
    # the next distant step, even with the player perfectly stationary.
    var jump:=player.distance_squared_to(_last)>64. or _eye.distance_squared_to(_posed_eye)>2.25 or _front.dot(_posed_front)<.96
    _last=player
    walk.eye=_eye if _cam else player
    _distant+=dt
    # Away from the pedestrian paths, solve one short step per update
    # instead of a burst of three every 100 ms. Keep pose clocks independent
    # so a whole group of skeletons doesn't update on the same step as
    # avoidance. Path planning, spacing and doors use p.pos.
    var across_square:=approach<.0 and (player.x>19. or absf(player.y)>33.)
    var period:=.05 if player.x>34. or absf(player.y)>35. else 1./30.
    if not jump and across_square and _distant+.000001<period:
        for p in _gliding:
            var pos:=p.pos+p.motion*_distant
            p.position=Vector3(pos.x,Station.floor_y(pos.x),pos.y)
        for p in people:
            if p.quality<3:
                p.show_pose(dt,p.quality,p.in_view,wet)
        return
    var elapsed:=minf(.18,_distant)
    _distant=.0
    var substeps:=maxi(1,ceili(elapsed/(.05001 if across_square else .047)))
    var step:=maxf(.00001,elapsed/substeps)
    for i in substeps:
        time+=step
        walk.scan(step,local_player,people)
        _train(step)
        for p in people:
            _guide(p,step)
        for p in people:
            walk.move(p,step)
            long_wait=maxf(long_wait,p.stalled)
    var gate=game.hbf.tor if game and "hbf" in game and game.hbf else null
    if gate:
        for p in people:
            if absf(p.pos.x)<4.:
                gate.request(p.position)
    chat.scan(self,elapsed,player,_front)
    _draw_people(minf(dt,elapsed),across_square)
