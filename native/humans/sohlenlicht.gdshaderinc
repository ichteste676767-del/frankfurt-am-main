// The depth image includes the raised kerbs, rails and indoor floorboards.
// Project only onto the visible surface, with one depth read per fragment.
uniform sampler2D sole_depth : hint_depth_texture, filter_nearest, repeat_disable;
varying flat vec4 across;
varying flat vec4 along;
varying flat vec4 center;

float sole_square(float x) { return x*x; }

vec4 sole_quad(mat4 proj,vec2 corner,vec4 axis_x,vec4 axis_z,vec3 origin) {
    // Bound a short vertical interval around the floor. At grazing angles
    // a flat plane would clip the raised side of a step or float above it.
    vec3 reach=abs(axis_x.xyz)*(axis_x.w+.123)+abs(axis_z.xyz)*(axis_z.w+.123)
        +abs(cross(axis_z.xyz,axis_x.xyz))*.116;
    float dist=max(.03,-origin.z);
    float near_z=max(.03,dist-reach.z);
    vec2 ray=origin.xy/dist;
    vec2 half_size=reach.xy+abs(ray)*reach.z;
    vec4 clip=proj*vec4(ray*near_z+corner*half_size,-near_z,1.);
    return clip;
}

vec3 sole_surface(vec2 uv,mat4 inv) {
    float depth=textureLod(sole_depth,uv,0.).r;
    vec4 view=inv*vec4(uv*2.-1.,depth,1.);
    return view.xyz/max(.000001,view.w);
}

float sole_light(vec2 uv,mat4 inv,vec4 shoe) {
    vec3 hit=sole_surface(uv,inv)-center.xyz;
    vec3 q=vec3(dot(hit,across.xyz),dot(hit,cross(along.xyz,across.xyz)),dot(hit,along.xyz));
    float t=clamp(.5+.5*q.z/along.w,0.,1.);
    float pivot=center.w;
    float rear=mix(shoe.x,shoe.y,min(1.,t/pivot));
    float front=mix(shoe.y,shoe.z,max(0.,(t-pivot)/(1.-pivot)));
    float gap=(t<pivot ? rear : front)+clamp(q.x,-across.w,across.w)*(shoe.w+2.)-q.y;
    // Keep projection off the lifted sole itself and vertical step faces.
    // Avoid losing the contact pixel on a depth break at ground level.
    vec3 n=cross(dFdy(q),dFdx(q));
    float up=n.y*inversesqrt(max(dot(n,n),1e-20));
    float receiver=mix(1.,smoothstep(.36,.76,up),smoothstep(.004,.012,abs(q.y)));
    receiver*=(1.-smoothstep(.083,.114,abs(q.y)))*smoothstep(-.018,-.003,gap);
    // Flat heel, narrower waist, broad forefoot and a rounded front.
    float radius=across.w*mix(.79,1.,smoothstep(.30,.66,t));
    vec2 end=vec2(q.x,max(0.,abs(q.z)-along.w+radius*.48));
    float edge=max(.0,length(end)-radius*.91);
    float lift=max(.0,gap-.006);
    float strength=1./(1.+sole_square(lift*18.));
    float tight=.019+lift*.69;
    float soft=.068+lift*.58;
    float occlusion=.51/(1.+sole_square(edge/tight))+.25/(1.+sole_square(edge/soft));
    return receiver*strength*occlusion*(1.-smoothstep(.066,.113,edge));
}
