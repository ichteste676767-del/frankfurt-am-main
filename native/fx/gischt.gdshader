shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://fx/lichtraum.gdshaderinc"

uniform float lifetime;
uniform float period;
uniform float time_s;
uniform float daylight;
uniform vec3 eye_motion;
uniform vec4 sun;
uniform int light_count;
uniform vec4 lamps[3];
uniform vec3 axes[3];

varying vec2 disc;
varying flat vec4 scatter;
varying flat float mist;

// Independent of the render frame and of the slot used by the pool.
vec4 grains(float seed) {
    vec4 h=fract(seed*vec4(.1031,.11369,.13787,.1099));
    h+=dot(h,h.wzxy+33.33);
    return fract((h.xxzy+h.yzzw)*h.zywx);
}

vec3 incident(vec3 point,vec3 ray,float rear) {
    vec4 sky=ffm_field(point);
    float open_sky=.61+.39*sky.r;
    vec3 fill=mix(vec3(.061,.083,.122),vec3(.62,.736,.83),daylight)*open_sky;
    float glint=max(0.,dot(sun.xyz,ray));
    glint*=glint;
    fill+=vec3(1.,.876,.69)*sun.w*sky.r*(.026+.30*glint*glint);
    // Warm light from the tail lamps remains close to the departing car.
    fill+=vec3(.77,.029,.009)*rear;
    // The same limited set of active low beams used to light the road.
    for(int i=0;i<light_count;i++) {
        vec3 delta=point-lamps[i].xyz;
        float d2=max(.01,dot(delta,delta));
        vec3 along=delta*inversesqrt(d2);
        float beam=smoothstep(.842,.973,dot(axes[i],along));
        float strength=lamps[i].w*beam*(1.-smoothstep(102.,289.,d2))/(14.+d2);
        float towards=smoothstep(.1,.98,-dot(along,ray));
        fill+=vec3(.83,.902,1.)*strength*(1.+3.*towards);
    }
    return fill;
}

void vertex(){
    // One segment, two populations. Distribute emissions inside each
    // physics step so fast tyres do not leave a dotted line on the street.
    vec4 r=grains(UV.x+COLOR.b*43.291);
    mist=step(0.,VERTEX.z);
    float u=UV.y+(.86*r.x-.43)*abs(VERTEX.z);
    // Interleave spray angles across the segment so the diffuse wake
    // stays continuous even where the car travels 65 cm in one step.
    if(mist>.5) {
        r.y=fract(.618034*UV.x+.19*(r.y-.5));
        r.z=.19+.62*r.z;
    }
    float leading=step(INSTANCE_CUSTOM.y,0.);
    float span=abs(INSTANCE_CUSTOM.y);
    float age=mod(time_s-INSTANCE_CUSTOM.x+period,period)+span*(1.-u);
    float speed=abs(INSTANCE_CUSTOM.z);
    vec3 along=MODEL_MATRIX[2].xyz;
    vec3 up=MODEL_MATRIX[1].xyz;
    vec3 outwards=MODEL_MATRIX[0].xyz*sign(INSTANCE_CUSTOM.z);
    float pool=COLOR.a;
    float slip=COLOR.r*2.-1.;
    float rush=smoothstep(2.,33.,speed);
    vec3 contact=MODEL_MATRIX[3].xyz+along*(speed*span*u);
    contact+=outwards*(.145*r.z-.041)-along*(.078+.08*r.y)+up*.032;

    // Water squeezed out sideways is faster in deep patches or on the
    // loaded side of a slide. Upward travel is ballistic. The smallest
    // droplets lose horizontal speed most quickly to the surrounding air.
    float jet=.50+3.06*rush+1.46*pool+max(.0,slip)*4.;
    float fan=jet*(.02+1.62*r.y)+speed*slip*.18;
    float lift=(.91+1.97*rush+.92*pool)*(.34+.99*r.w);
    // The leading wheel sheds water past the sill. Behind the trailing
    // axle some entrained mist is drawn back inwards into the car's wake.
    if(mist>.5) {
        fan+=jet*(.93*r.y-.55+.34*leading);
        lift*=.62+.61*r.x;
    }
    vec3 velocity=outwards*fan+along*(speed*(.13+.37*r.z));
    float drag=1./(1.+age*(1.05+mist*1.64));
    float height=age*(lift-4.905*age);
    vec3 point=contact+age*velocity*drag+up*height;
    point+=vec3(1.08,0.,.44)*(age*(1.-drag)*mist);
    vec3 vp=(VIEW_MATRIX*vec4(point,1.)).xyz;
    float depth=max(.1,-vp.z);
    float density=INSTANCE_CUSTOM.w*min(2.2,span*60.);
    density*=smoothstep(.72,1.68,depth)*smoothstep(-.032,.016,height);
    density*=1.-smoothstep(lifetime*.47,lifetime,age);
    density*=1.-smoothstep(5.8,10.6,speed*age);
    density*=smoothstep(.0,.012,age);
    disc=VERTEX.xy;
    if(density<.001) {
        POSITION=vec4(0.,0.,0.,1.);
        scatter=vec4(0.);
    } else {
        vec3 ray=normalize(point-CAMERA_POSITION_WORLD);
        float rear=COLOR.g*(1.-smoothstep(.39,3.8,speed*age));
        vec3 light=incident(point,ray,rear);

        // Orient the shutter footprint along the projected *relative*
        // velocity. The chase camera and an observer see different streaks.
        vec3 dv=velocity*drag*drag+up*(lift-9.81*age)-eye_motion;
        vec3 vv=mat3(VIEW_MATRIX)*dv;
        vec2 shift=vv.xy+vp.xy*(vv.z/depth);
        float screen_speed=length(shift);
        vec2 major=screen_speed>.001?shift/screen_speed:vec2(0.,1.);
        vec2 minor=vec2(major.y,-major.x);
        float radius;
        float stretch;
        if(mist>.5) {
            radius=min(.055*depth,.037+age*(1.09+.52*r.w+.27*pool));
            stretch=min(radius*.86,screen_speed*.011);
            density*=.054*(.68+.54*r.z)*(1.-smoothstep(.088,.346,age));
            density*=1.-.54*leading*smoothstep(.4,2.,age*speed);
            light*=.78;
        } else {
            // Keep a soft, resolvable footprint at reduced internal scale.
            // Compensate for coverage instead of brightening distant spray.
            float size=.0025+.0045*r.x*r.x;
            float pixel=depth*2./(VIEWPORT_SIZE.y*PROJECTION_MATRIX[1][1]);
            radius=max(size,.78*pixel);
            stretch=min(min(.0071*depth,.023),screen_speed*(.00074+.0012*r.z));
            density*=.264*min(1.,size/radius)*(.57+.86*r.w);
            light*=1.02+.52*r.z;
        }
        vp.xy+=minor*(disc.x*radius)+major*(disc.y*(radius+stretch));
        POSITION=PROJECTION_MATRIX*vec4(vp,1.);
        scatter=vec4(light,min(.62,density));
    }
}

void fragment(){
    float core=max(.0,1.-dot(disc,disc));
    float shape=mix(core*(1.26-.26*core),core*core,mist);
    ALBEDO=scatter.rgb;
    ALPHA=scatter.a*shape;
}
