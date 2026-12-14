extends RefCounted
## Local x/z navigation on the parquet. A guest may leave the line, never
## step onto the runway, walk across a chair or block the entrance capsule.
const Guest=preload("res://club/parkett_gast.gd")
const Human=preload("res://humans/human.gd")
var people: Array[Guest]=[]
var friends:=preload("res://club/parkett_freunde.gd").new()
var club
var evening:=.0
var ripple:=-100.
var echo_from:=Vector3.ZERO
var _rings:=PackedVector3Array()
var _boxes: Array[Rect2]=[]
var _seats:=PackedFloat32Array()
var _lights: Array[OmniLight3D]=[]
var _visit:=0

func setup(room) -> void:
    club=room
    # The same shell which stops the player supplies stage, tables and chairs.
    for body in [club.hall.shell,club.hall.blockers]:
        for child in body.get_children():
            if child is not CollisionShape3D:
                continue
            var shape: Shape3D=child.shape
            var p: Vector3=child.position
            if shape is CylinderShape3D:
                if absf(p.x)<5.9:
                    _rings.append(Vector3(p.x,shape.radius,p.z))
            elif shape is BoxShape3D:
                var half: Vector3=shape.size*.5
                if p.y+half.y<.2 or p.y-half.y>1.8:
                    continue
                _boxes.append(Rect2(p.x-half.x,p.z-half.z,2.*half.x,2.*half.z))
    for i in Guest.People.CAST.size():
        var actor:=Guest.new()
        club.hall.add_child(actor)
        actor.dress(i,_mark(i))
        people.append(actor)
    _seats.resize(room.guests.size())
    # A soft bounce on faces and a coloured rim. Keep the wash off the
    # revue, architecture and furnishings by using only the character layers.
    for i in 2:
        var lamp:=OmniLight3D.new()
        lamp.light_bake_mode=Light3D.BAKE_DISABLED
        lamp.light_cull_mask=(1<<15)|(1<<10)|(1<<11)
        lamp.light_color=Color("ffdfc8") if i==0 else Color("968bff")
        lamp.omni_range=3.25
        lamp.light_energy=.0
        lamp.hide()
        club.hall.add_child(lamp)
        _lights.append(lamp)

func enter() -> void:
    friends.release(1.45)
    evening=.0
    ripple=-100.
    _visit+=1
    for person in people:
        person.take_place()
        person.position=_mark(person.number)
        person.corner=person.position
        person.rest=.0
        person.greeting=.0
        person.noticed=.0
        person.wave=.0
        person.aside=.0
        person.step_aside=.0
        person.reaction=.0
        person.rotation.y=-signf(person.position.x)*(.65 if person.number<2 else 1.38)
        person.play("dance" if (person.number+_visit)%3==1 else "dance2",.0,.96,true)
        person.seek(fposmod(_visit*.61+person.number*2.37,person.duration()))
        person.reset_physics_interpolation()
    for i in range(7,club.guests.size()):
        _seats[i]=.0
        club.guests[i].attention=Vector3.INF
        club.guests[i].smile=.24

func dim() -> void:
    for lamp in _lights:
        lamp.hide()
        lamp.light_energy=.0

func light(at: Vector3,towards: Vector3,colour: Color,strength: float,pulse: float) -> void:
    var key:=_lights[0]
    var rim:=_lights[1]
    var forward:=towards
    forward.y=.0
    forward=forward.normalized()
    var right:=forward.cross(Vector3.UP)
    key.position=at+forward*1.35+right*.57+Vector3.UP*2.16
    rim.position=at-forward*1.46-right*.41+Vector3.UP*2.29
    key.light_energy=strength*2.94
    rim.light_color=colour.lerp(Color("aba3ff"),.55)
    rim.light_energy=strength*(4.15+1.23*pulse)
    key.visible=strength>.01
    rim.visible=key.visible

# Two trios. While one steps back to chat or watch the show, another takes
# the front. Exchanges are staggered and leave a path down the middle.
func _mark(index: int) -> Vector3:
    var side:=1. if index%2==0 else -1.
    var time:=evening+(.0 if side>.0 else 6.7)
    var a:=Vector3(side*(1.22+.235*sin(time*.43)),.0,4.59+.47*sin(time*.37+.68))
    var b:=Vector3(side*(1.88+.34*sin(time*.41)),.0,2.77+.34*sin(time*.62+.4))
    var c:=Vector3(side*(2.91+.24*sin(time*.65)),.0,.98-3.54*smoothstep(-.82,.74,-cos(time*.27)))
    var cycle:=floori(time/15.)
    var passage:=smoothstep(11.7,14.58,fposmod(time,15.))
    var stations:=[a,b,c]
    var order:=[[0,1,2],[1,0,2],[2,0,1],[2,1,0],[1,2,0],[0,2,1]]
    var place:=index/2
    var prev: int=order[cycle%6][place]
    var next: int=order[(cycle+1)%6][place]
    var mark: Vector3=stations[prev].lerp(stations[next],passage)
    if prev!=next:
        mark.x+=side*signi(prev-next)*sin(passage*PI)*.57
    return mark

func _clear_path(a: Vector3,b: Vector3,r: float) -> bool:
    var start:=Vector2(a.x,a.z)
    var end:=Vector2(b.x,b.z)
    for obstacle in _rings:
        var p:=Vector2(obstacle.x,obstacle.z)
        var closest:=Geometry2D.get_closest_point_to_segment(p,start,end)
        if p.distance_squared_to(closest)<(obstacle.y+r)*(obstacle.y+r):
            return false
    for box in _boxes:
        var area:=box.grow(r)
        if area.has_point(start) or area.has_point(end):
            return false
        if maxf(start.x,end.x)<area.position.x or minf(start.x,end.x)>area.end.x:
            continue
        if maxf(start.y,end.y)<area.position.y or minf(start.y,end.y)>area.end.y:
            continue
        var nw:=area.position
        var se:=area.end
        var ne:=Vector2(se.x,nw.y)
        var sw:=Vector2(nw.x,se.y)
        if Geometry2D.segment_intersects_segment(start,end,nw,ne)!=null or Geometry2D.segment_intersects_segment(start,end,ne,se)!=null:
            return false
        if Geometry2D.segment_intersects_segment(start,end,se,sw)!=null or Geometry2D.segment_intersects_segment(start,end,sw,nw)!=null:
            return false
    return true

func candidates(viewer: Vector3,heading: Vector3,last: Guest,skip: Guest=null) -> Guest:
    var best: Guest
    var score:=INF
    for g in people:
        if g.rest>.0 or g==skip:
            continue
        var delta:=g.position-viewer
        var size:=delta.length()
        if size>3.32 or size<.29:
            continue
        var facing:=delta.dot(heading)/size
        if facing<(.64 if club.game.camera.mode==2 else .06):
            continue
        var value:=size+2.35*(1.-facing)-(.21 if last==g else .0)
        if value>=score or not _clear_path(viewer,g.position,.215):
            continue
        best=g
        score=value
    return best

func line_to(g: Guest,origin: Vector3,look: Vector3) -> Vector3:
    var approach:=origin.direction_to(g.position)
    var direction:=approach.slerp(look,.91 if club.game.camera.mode==2 else .27)
    for axis: Vector3 in [direction,approach,approach.rotated(Vector3.UP,.27),approach.rotated(Vector3.UP,-.27)]:
        var near:=origin+axis*.81
        if _clear_path(g.position,near,.29) and _clear_path(origin,near,.232):
            return axis
    return Vector3.ZERO

func _apart(a: Vector3,b: Vector3,r: float) -> Vector3:
    var d:=a-b
    d.y=.0
    if d.length_squared()>=r*r:
        return a
    return Vector3(b.x,.0,b.z)+(d.normalized() if d.length_squared()>.00001 else Vector3.RIGHT)*r

# Read the approaching stride before it arrives. Commit to one side so a
# small mouse correction does not make the guest dodge back and forth.
func _make_room(g: Guest,viewer: Vector3) -> void:
    if g.step_aside>.0:
        return
    var travel: Vector3=club.game.player.velocity
    travel.y=.0
    var speed:=travel.length()
    if speed<.68:
        return
    var direction:=travel/speed
    var delta:=g.position-viewer
    var ahead:=delta.dot(direction)
    if ahead<.05 or ahead>minf(.65+.57*speed,3.54):
        return
    var side:=direction.cross(Vector3.UP)
    var across:=delta.dot(side)
    if absf(across)>.79:
        return
    if across<.0 or (absf(across)<.036 and g.number%2==1):
        side=-side
    for axis: Vector3 in [side,-side]:
        var goal:=g.position+axis*(1.07-delta.dot(axis))
        if not _clear_path(g.position,goal,.37):
            continue
        var occupied:=false
        for other in people:
            if other!=g and other.position.distance_squared_to(goal)<.68:
                occupied=true
                break
        if not occupied:
            g.refuge=goal
            g.step_aside=clampf(.62+ahead/speed,1.08,1.64)
            g.greeting=.0
            return

func _avoid(g: Guest,viewer: Vector3,other: Guest,dt: float) -> void:
    var p:=g.position
    for peer in people:
        if peer==g:
            continue
        var wanted:=.98 if peer==other else .815
        var space:=_apart(p,peer.position,wanted)
        if p!=space:
            p=p.move_toward(space,dt*1.28)
            if peer==other:
                p=_apart(p,peer.position,.58)
    var size:=.825 if other else .66
    p=p.move_toward(_apart(p,viewer,size+.19),dt*1.74)
    p=_apart(p,viewer,size-.08)
    for ring in _rings:
        p=_apart(p,ring,ring.y+.345)
    for box in _boxes:
        var area:=box.grow(.34)
        var pos:=Vector2(p.x,p.z)
        if area.has_point(pos):
            var delta:=pos-area.get_center()
            var extent:=area.size*.5
            if extent.x-absf(delta.x)<extent.y-absf(delta.y):
                p.x=area.get_center().x+signf(delta.x)*extent.x
            else:
                p.z=area.get_center().y+signf(delta.y)*extent.y
    g.position=p

func start_wave(point: Vector3) -> void:
    ripple=.0
    echo_from=point

func tick(dt: float,beat: float,viewer: Vector3,picked: Guest,dancing: Guest,pulse: float) -> void:
    evening+=dt
    if ripple>=.0:
        ripple+=dt
        if ripple>5.8:
            ripple=-100.
    var busy: bool=club._dance or club.programme.star>=0 or club.programme.booking
    var eye: Vector3=club.game.camera.global_position-club.ORIGIN
    friends.tick(self,dt,beat,viewer,picked,dancing,pulse,busy)
    for g in people:
        g.timers(dt)
        if g==dancing or friends.involved(g):
            continue
        var near:=g.position.distance_squared_to(viewer)<4.
        if picked==g and g.noticed<=.0:
            g.greeting=1.48
            g.noticed=11.2
        if ripple>=.0:
            var delay:=.08+echo_from.distance_to(g.position)*.105
            if ripple>=delay and ripple-dt<delay:
                g.wave=2.18+.1*g.number
        var companion: Guest=people[g.number+2 if g.number<4 else g.number-2]
        g.corner=_mark(g.number)
        if not _clear_path(g.position,g.corner,.22):
            g.corner=Vector3(signf(g.position.x)*1.5,.0,3.54)
        if not dancing:
            _make_room(g,viewer)
        g.corner=_apart(g.corner,viewer,.89)
        var watch:=picked==g and (g.noticed>7.5 or near)
        g.set_detail(0 if g.position.distance_squared_to(eye)<27. or watch else 1)
        g.social(dt,beat,companion,viewer,watch,club._dance or ripple>.0,club._encore>.0 and not busy and not dancing)
        _avoid(g,viewer,dancing,dt)
        g.bracelet(pulse,picked==g)
    if picked and not dancing and not busy:
        light(picked.position,eye-picked.position,picked.colour,.31+.19*smoothstep(.0,.63,picked.greeting),pulse)
    elif not dancing:
        dim()

# A ripple reaches the tables a little later. Borrow only the upper body
# of the standing applause take. The seat, hips and feet stay put.
func audience(h: Human,index: int,dt: float) -> void:
    if ripple<.0 and _seats[index]<=.0:
        return
    var t:=ripple-.125*echo_from.distance_to(h.position)-.075*(index%4)
    var watching:=t>.0 and t<3.2
    var received:=watching and (index+_visit)%3!=0
    var w:=move_toward(_seats[index],1. if received else .0,dt*3.1)
    _seats[index]=w
    h.attention=echo_from+club.ORIGIN+Vector3.UP*1.42 if watching else Vector3.INF
    h.smile=.24+.62*w
    if w<.001:
        return
    var take: Dictionary=h.model.clips.clap
    var n: int=take.count
    var count:=h.model.bones.size()
    var k:=fposmod(maxf(.0,t)*1.16+.31*index,take.duration)/float(take.duration)*n
    var frame:=floori(k)
    var start:=frame*count
    var finish:=((frame+1)%n)*count
    var u:=k-frame
    var p: PackedVector3Array=take.p
    var q: PackedVector4Array=take.q
    var pivot: Vector3=p[start+3].lerp(p[finish+3],u)
    for j in range(6,h.slots.LeftUpLeg):
        var a:=q[start+j]
        var b:=q[finish+j]
        var v:=a.lerp(-b if a.dot(b)<.0 else b,u).normalized()
        var dest:=Transform3D(Basis(Quaternion(v.x,v.y,v.z,v.w)),h.matrices[3].origin+p[start+j].lerp(p[finish+j],u)-pivot)
        h.matrices[j]=h.matrices[j].interpolate_with(dest,smoothstep(.0,1.,w))
        RenderingServer.skeleton_bone_set_transform(h.skeleton,j,h.matrices[j]*h.model.inverse[j])

