shader_type spatial;
render_mode world_vertex_coords, cull_disabled, depth_draw_never, ambient_light_disabled, specular_disabled, shadows_disabled, fog_disabled;
#include "res://fx/lichtraum.gdshaderinc"

uniform sampler2D roof : filter_nearest, repeat_disable;
uniform sampler2D outlying_roof : filter_nearest, repeat_disable;
uniform sampler2D local_roof : filter_nearest, repeat_disable;
uniform vec4 local_area;
uniform float local_size;
uniform vec4 bounds;
uniform vec4 buildings[10];
uniform vec4 eaves[10];
uniform vec4 canopies[8];
uniform vec4 beads[8];
uniform vec3 release_motion[8];
uniform vec4 head;
uniform int roofs;
uniform int people;
uniform vec4 lamps[13];
uniform vec4 tints[13];
uniform int lamp_count;
uniform float time_s;
uniform float rain;
uniform float sunlight;
uniform vec3 eye_motion;

varying flat vec4 scatter;
varying flat vec2 impact;

float roof_height(vec2 at) {
    vec2 cell=(at-local_area.xy)*8.;
    if(local_size>.0 && all(greaterThanEqual(cell,vec2(.0))) && all(lessThan(cell,vec2(local_size)))) {
        float y=texelFetch(local_roof,ivec2(cell+local_area.zw),0).r*255.;
        return y<199.5?y*.025:5.+y-200.;
    }
    vec2 uv=(at-bounds.xy)/bounds.zw;
    bool central=all(greaterThanEqual(uv,vec2(0.))) && all(lessThan(uv,vec2(1.)));
    vec2 region=(at+vec2(3264.,1216.))/vec2(4992.,6400.);
    float top=central?textureLod(roof,uv,0.).x*12.75:textureLod(outlying_roof,region,0.).r*255.;
    // Open cells of the outer survey include the Main and its lower banks.
    // Keep falling to the river there, never make a splash float above it.
    return top>.025 && all(greaterThanEqual(region,vec2(.0))) && all(lessThan(region,vec2(1.)))?top:-4.19;
}

float shelter(vec3 p) {
    float above=roof_height(p.xz);
    for(int i=0;i<roofs;i++) {
        vec4 footprint=buildings[i];
        vec2 delta=p.xz-footprint.xy;
        vec2 q=abs(vec2(dot(delta,vec2(footprint.w,-footprint.z)),dot(delta,footprint.zw)));
        if(all(lessThanEqual(q,eaves[i].xy))) above=max(above,eaves[i].z);
    }
    if(p.y<2.8) {
        for(int i=0;i<people;i++) {
            vec4 cap=canopies[i];
            vec2 d=p.xz-cap.xz;
            float radius=dot(d,d)/max(.0001,cap.w*cap.w);
            if(radius<1.)above=max(above,cap.y-.24*radius);
        }
        vec2 d=p.xz-head.xz;
        if(dot(d,d)<head.w*head.w)above=max(above,head.y);
    }
    return above;
}

// The drop sees the opening between facades and the spill of nearby neon.
// Local street, restaurant and vehicle lights scatter in light() below.
vec3 sky(vec3 p) {
    float open_sky=ffm_field(p).r;
    vec3 fill=mix(vec3(.245,.321,.448),vec3(.85,.962,1.08),sunlight)*(.62+.38*open_sky);
    if(ffm_direct.a<.0 && p.y<10. && p.x<960. && p.z<512.) {
        vec2 uv=(p.xz+vec2(1152.,960.))/vec2(2112.,1472.);
        fill+=textureLod(ffm_signs,uv,0.).rgb*(-ffm_direct.a)*.74;
    }
    return fill;
}

vec4 grain(float s) {
    vec4 r=fract(s*vec4(.1031,.1030,.0973,.1099));
    r+=dot(r,r.wzxy+33.33);
    return fract((r.xxzy+r.yzzw)*r.zywx);
}

// The periodic volume stays fixed in world coordinates through a pan, sprint
// or stop. Only the streak during the exposure is relative to camera speed.
void vertex() {
    vec4 seed=INSTANCE_CUSTOM;
    vec2 corner=UV-.5;
    vec3 eye=CAMERA_POSITION_WORLD;
    vec3 anchor=eye+vec3(.0,2.8,.0);
    const vec3 span=vec3(28.,15.,28.);
    bool tip=seed.w<-63.;
    bool pool=!tip && seed.w<-2.5;
    bool drip=!pool && seed.w<.0;
    bool haze=false;
    vec3 lamp=vec3(.0);
    float reach=.0;
    vec3 p;
    vec3 fall;
    float alpha=1.;
    if(tip) {
        int i=int(-seed.w-64.);
        float age=time_s-beads[i].w;
        alpha=i<people && age>=.0 && age<.87?smoothstep(.0,.025,age):.0;
        age=clamp(age,.0,.87);
        vec3 velocity=release_motion[i];
        p=beads[i].xyz+age*(velocity-vec3(.0,4.905*age,.0));
        fall=velocity-vec3(.0,9.81*age,.0);
        seed=vec4(.74,.87,.96,.78);
    } else if(pool) {
        int i=int(-seed.w-3.);
        vec4 centre=lamps[i];
        vec4 tint=tints[i];
        float distance_to_light=length(centre.xyz-eye);
        float fade=1.-smoothstep(20.,31.,distance_to_light);
        float power=fade*tint.w*rain*mix(1.,.28,sunlight);
        if(i>=lamp_count)power=.0;
        // The source is in world space. Keep the same distribution when
        // lamps swap indices in the street's nearest-light pool.
        haze=seed.x<.5;
        seed=grain(seed.x+fract(centre.x*.313+centre.z*.73)*33.41);
        fall=vec3(.86+.44*seed.x,-mix(4.14,8.52,seed.w),.32+.24*seed.z);
        reach=max(.01,2.36*centre.w);
        vec3 local=mod(seed.xyz*reach*2.+time_s*fall,2.*reach)-reach;
        local.y-=.53;
        p=centre.xyz+local;
        float d2=dot(local,local);
        lamp=tint.rgb*(.54+1.24/(.71+d2));
        alpha=power*(1.-smoothstep(.19,1.,d2/(reach*reach)))*1.48;
        if(haze) {
            p=centre.xyz;
            alpha=power*.119*smoothstep(1.7,5.6,distance_to_light);
            lamp=tint.rgb;
        }
    } else if(drip) {
        // A persistent low point along an eave. Independent fills followed
        // by release under gravity. Never spawn the drop at the camera.
        float s=-1.-seed.w;
        float rate=.67+.69*s;
        float cycle=time_s*rate+31.7*s;
        float n=fract(floor(cycle)*.61803+s*17.27);
        float age=fract(cycle)/rate;
        vec3 wind=vec3(.12+.14*n,-.69-4.905*age,.065+.08*n);
        p=seed.xyz+age*wind;
        fall=wind-vec3(.0,4.905*age,.0);
        alpha=smoothstep(.0,.043,age)*step(n,rain);
        seed=fract(vec4(s*13.39,s*23.42,n,s*14.77));
    } else {
        vec2 gust=vec2(.38*sin(.81*time_s),.21*sin(1.17*time_s));
        fall=vec3(.86+.44*seed.x,-mix(4.14,8.52,seed.w),.32+.24*seed.z);
        p=anchor+mod(seed.xyz*span+time_s*fall+vec3(gust.x,.0,gust.y)-anchor+.5*span,span)-.5*span;
        fall.xz+=vec2(.308*cos(.81*time_s),.246*cos(1.17*time_s));
    }
    vec3 ray=p-eye;
    float dist=length(ray);
    if(!pool)alpha*=1.-smoothstep(8.7,13.8,length(ray.xz));
    alpha*=smoothstep(.72,2.25,dist);
    alpha*=smoothstep(-4.65,-3.3,ray.y)*(1.-smoothstep(8.1,10.18,ray.y));
    impact=vec2(-1.,seed.x);
    vec3 pos=eye;
    scatter=vec4(.0);
    if(haze && alpha>.001) {
        pos=p+mat3(INV_VIEW_MATRIX)*vec3(corner*(2.*reach),.0);
        impact.x=-2.;
        scatter=vec4(lamp,alpha);
    } else if(alpha>.001) {
        float top=shelter(p);
        float d=p.y-top;
        // A single instance carries a streak all the way to its impact.
        // Rewind its horizontal velocity to pin the spray to the stone.
        float age=-d/max(.01,-fall.y);
        if(d<=.0 && age<.139 && top>=-.01 && top<3.96) {
            vec3 hit=p-fall*age;
            hit.y=top+.006;
            float life=age/.139;
            float scale=(.57+.49*seed.z)*(drip?1.41:1.);
            float width=(.033+.061*life)*scale;
            vec3 right=normalize(vec3(ray.z,.0,-ray.x)+vec3(.00001));
            pos=hit+right*(width*corner.x)+vec3(.0,(corner.y+.5)*.043*scale,.0);
            impact.x=life;
            alpha*=mix(.092,.293,seed.w)*(1.-smoothstep(.32,1.,life));
        } else if(d>.0) {
            float exposure=(.012+.009*seed.y)*(drip?1.34:1.);
            vec3 shutter=(fall-eye_motion)*exposure;
            vec3 across=cross(shutter,ray);
            across*=inversesqrt(max(.0000001,dot(across,across)));
            float width=(.0028+.00163*dist)*(.79+.33*seed.w)*(drip?1.32:1.);
            pos=p+across*width*corner.x+shutter*corner.y;
            alpha*=mix(.073,.22,seed.z)*mix(.63,1.,rain)*smoothstep(.0,.081,d);
            alpha*=mix(1.34,1.,sunlight);
            alpha*=drip?1.48:1.;
        } else {
            alpha=.0;
        }
        if(alpha>.001)scatter=vec4(sky(p)+lamp,alpha);
    }
    VERTEX=pos;
    POSITION=alpha>.001?PROJECTION_MATRIX*VIEW_MATRIX*vec4(pos,1.):vec4(2.,2.,2.,1.);
}

void fragment() {
    vec2 f=abs(2.*UV-1.);
    float a=(1.-f.x*f.x)*(1.-smoothstep(.18,1.,f.y));
    if(impact.x<-1.5) {
        float r2=dot(f,f);
        a=(.77*exp(-r2*21.)+.23*exp(-r2*4.))*(1.-smoothstep(.47,1.,r2));
    } else if(impact.x>=.0) {
        // The short central jet collapses first. Split the crest into
        // smaller glints that move apart on separate ballistic arcs.
        float t=impact.x;
        float shell=4.*t*(1.-t);
        vec2 q=vec2(UV.x*2.-1.,UV.y);
        float r=.36+.43*impact.y;
        float split=fract(impact.y*17.64);
        vec2 left=q-vec2(-.29-.42*split,.12+shell*r);
        vec2 right=q-vec2(.41+.29*fract(split*8.17),.13+shell*(1.-.53*r));
        float jet=1.-smoothstep(.0,.28,abs(q.x)+.29*q.y);
        float l=(1.-smoothstep(.006,.096,dot(left,left)))*smoothstep(.0,.61,split);
        float b=(1.-smoothstep(.007,.082,dot(right,right)))*(1.-smoothstep(.36,1.,split));
        a=jet*(1.-smoothstep(.13,.74,t))+l+b;
    }
    ALBEDO=vec3(impact.x<-1.5?.0:1.);
    EMISSION=scatter.rgb;
    ALPHA=a*scatter.a;
}

void light() {
    // Mie forward scattering peaks when the lamp is behind the drop.
    // Keep individual highlights bounded when passing a headlight.
    float forward=max(.0,-dot(LIGHT,VIEW));
    float lobe=forward*forward;
    float phase=.236+.76*lobe*lobe;
    if(LIGHT_IS_DIRECTIONAL)phase*=.135;
    vec3 energy=LIGHT_COLOR*ATTENUATION*phase;
    DIFFUSE_LIGHT+=energy/(1.+energy*.23);
}
