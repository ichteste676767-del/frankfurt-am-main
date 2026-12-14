extends RefCounted

## Horizontal continuous collision at the rub rails. Jolt still owns the
## swimmer, camera and shore. The two vessels can both move between physics
## snapshots, so test the relative sweep using the actual fairway poses.
const MONA:=[Vector2(.92,-3.12),Vector2(1.09,-1.7),Vector2(1.14,-.38),
    Vector2(1.13,.77),Vector2(1.04,1.58),Vector2(.82,2.2),Vector2(.48,2.7),
    Vector2(.034,3.105),Vector2(-.034,3.105),Vector2(-.48,2.7),Vector2(-.82,2.2),
    Vector2(-1.04,1.58),Vector2(-1.13,.77),Vector2(-1.14,-.38),
    Vector2(-1.09,-1.7),Vector2(-.92,-3.12)]
const SKIN:=.035

class Hit:
    var index:=-1 # Moorings have no engine or crew.
    var title: String
    var fraction:=.0
    var depth:=.0
    var normal:=Vector2.ZERO # other vessel -> MONA
    var point:=Vector2.ZERO
    var velocity:=Vector2.ZERO

class Mooring:
    var title: String
    var centre: Vector2
    var radius:=.0
    var outline: PackedVector2Array

# Uferpark already ships surveyed collision triangles for the Mainperle
# and four skiffs. Split the disjoint decks before taking each waterline.
# The dock, ramp and cabin boxes stay with the ordinary shore query.
static func moorings(shape: CollisionShape3D,title: String) -> Array[Mooring]:
    var result: Array[Mooring]=[]
    var surface:=shape.shape as ConcavePolygonShape3D
    var faces:=surface.get_faces()
    var links:={}
    for i in range(0,faces.size(),3):
        for j in 3:
            var a:=shape.global_transform*faces[i+j]
            var b:=shape.global_transform*faces[i+(j+1)%3]
            var p:=Vector2(a.x,a.z)
            if not links.has(p):
                links[p]=[]
            links[p].append(Vector2(b.x,b.z))
    while not links.is_empty():
        var pending: Array[Vector2]=[links.keys()[0]]
        var points:=PackedVector2Array()
        while not pending.is_empty():
            var point: Vector2=pending.pop_back()
            if links.has(point):
                points.append(point)
                pending.append_array(links[point])
                links.erase(point)
        var outline:=Geometry2D.convex_hull(points)
        if outline.size()<4:
            return []
        outline.resize(outline.size()-1)
        var boat:=Mooring.new()
        boat.title=title
        for p in outline:
            boat.centre+=p
        boat.centre/=outline.size()
        for p in outline:
            var r:=p-boat.centre
            boat.radius=maxf(boat.radius,r.length())
            boat.outline.append(r)
        result.append(boat)
    return result

# Same surveyed sliding fender as the convex swimmer body. Both hulls run
# counterclockwise in local XZ, from the right corner of the transom.
static func polygon(sections: Array) -> PackedVector2Array:
    var p:=PackedVector2Array()
    p.resize(sections.size()*2)
    for i in sections.size():
        var z: float=sections[i][0]
        var x: float=sections[i][1]*1.031+.049
        p[i]=Vector2(x,z)
        p[p.size()-i-1]=Vector2(-x,z)
    return p

static func frame(axis: Vector2,at:=Vector2.ZERO) -> Transform2D:
    return Transform2D(axis.orthogonal(),axis,at)

# Intersect the interval of overlap for every face normal. If a turn
# already put a corner across a rail, recover along the shallowest axis.
# Work relative to the ship to keep centimetre precision at the Osthafen.
static func sweep(a: PackedVector2Array,b: PackedVector2Array,travel: Vector2) -> Hit:
    var enter:=.0
    var leave:=1.
    var closest:=-INF
    var normal:=Vector2.ZERO
    for pass_id in 2:
        var hull:=a if pass_id==0 else b
        var other:=b if pass_id==0 else a
        var tail:=hull[-1]
        for head in hull:
            var axis:=(head-tail).orthogonal().normalized()
            tail=head
            var near:=INF
            for point in other:
                near=minf(near,point.dot(axis))
            var gap:=near-head.dot(axis)-SKIN
            var n:=axis if pass_id==0 else -axis
            var delta:=travel.dot(n)
            if gap>.0:
                if gap+delta>.0:
                    return null
                var arrival:=-gap/delta
                if arrival>enter:
                    normal=n
                    enter=arrival
            else:
                if enter==.0 and gap>closest:
                    closest=gap
                    normal=n
                if delta>.0:
                    leave=minf(leave,-gap/delta)
            if enter>leave:
                return null
    var hit:=Hit.new()
    hit.fraction=enter
    hit.depth=-closest if enter==.0 else .0
    hit.normal=normal
    # Centre of the clipped patch, including a flat transom against a
    # flat side. Picking an arbitrary corner would spin a square strike.
    var tangent:=normal.orthogonal()
    var plane:=-INF
    for p in a:
        plane=maxf(plane,p.dot(normal))
    var lo:=-INF
    var hi:=INF
    for pass_id in 2:
        var left:=INF
        var right:=-INF
        var shape:=a if pass_id==0 else b
        var offset:=Vector2.ZERO if pass_id==0 else travel*enter+normal*(hit.depth-SKIN)
        for p in shape:
            var q:=p+offset
            if absf(q.dot(normal)-plane)<.026:
                var edge:=q.dot(tangent)
                left=minf(left,edge)
                right=maxf(right,edge)
        lo=maxf(lo,left)
        hi=minf(hi,right)
    hit.point=normal*plane+tangent*((lo+hi)*.5)
    return hit
