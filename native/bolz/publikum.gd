extends RefCounted
## Existing walkers can glance over, smile or turn a loose ball with a foot.
## Use only the ordinary temporary gaze target. Nobody loses their route,
## receives an event lock, or gets pulled out of a conversation.
const Ball=preload("res://bolz/ball.gd")
const Person=preload("res://street/leben_person.gd")
var viewers:=0
var rebounds:=0

func free_to_watch(walker: Person) -> bool:
    return walker.quality<2 and not walker.busy and not walker.partner and not walker.follows \
        and not walker.conversing and walker.crossing<=.0 and walker.flee_time<=.0 \
        and walker.glance<=.0 and walker.avatar.clip not in ["phone","text","phonewalk","textwalk","photo","sit","sit2"]

func look(court,at: Vector3,scored:=false) -> void:
    var world: Vector3=court.to_global(at)
    var spot:=Vector2(world.x,world.z)
    var count:=0
    for person: Person in court.game.leben.nearby(world,10.2 if scored else 7.6):
        if not free_to_watch(person): continue
        if person.facing.dot(person.pos.direction_to(spot))<.17: continue
        person.interest_at=spot
        person.interest=maxf(person.interest,1.56 if scored else .89)
        if scored: person.happy=maxf(person.happy,.63)
        count+=1
        viewers+=1
        if count>=3: break

func rebound(court,ball: Ball) -> bool:
    if ball.p.y>.72 or ball.v.length_squared()<.46: return false
    # The chalk arc is clear. Only foot traffic on the surrounding promenade
    # needs a check, and only on a loose ball, never during a held shot.
    if absf(ball.p.x)<1.76 and ball.p.z>2.42 and ball.p.z<Ball.LINE+.93: return false
    var where: Vector3=court.to_global(ball.p)
    for person: Person in court.game.leben.people:
        if person.global_position.distance_squared_to(where)>.79 or person.down or not person.visible: continue
        var center: Vector3=court.to_local(person.global_position)
        var toward:=Ball.flat(ball.p-center)
        if toward.length_squared()>.298*.298: continue
        var normal:=toward.normalized()
        var pace: Vector3=court.global_basis.inverse()*Vector3(person.motion.x,.0,person.motion.y)
        var approach: float=(ball.v-pace).dot(normal)
        if approach>-.17: continue
        ball.p=Ball.flat(center)+normal*.299+Vector3.UP*ball.p.y
        ball.kick((ball.v-normal*(1.46*approach))*.77)
        if free_to_watch(person):
            person.interest_at=Vector2(where.x,where.z)
            person.interest=maxf(.75,person.interest)
        rebounds+=1
        return true
    return false
