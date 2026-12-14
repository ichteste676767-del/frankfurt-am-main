shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2DArray shops : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2DArray facades : source_color,filter_linear_mipmap,repeat_enable;
#include "res://fx/spiegelstadt.gdshaderinc"
#include "res://fx/gischt_perlen.gdshaderinc"

instance uniform vec4 motion : instance_index(0); // wheels, crank, steer, stand
instance uniform vec4 action : instance_index(1); // left pitch, right pitch, brake, light
instance uniform vec3 paint : instance_index(2);
instance uniform vec3 ink : instance_index(3);
instance uniform vec3 hide_tint : instance_index(4);
instance uniform vec3 gum : instance_index(5);
uniform sampler2D markings : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float water;
uniform vec3 bike_front;
uniform vec3 bike_rear;
uniform vec3 bike_stem;
uniform vec3 bike_fork;
uniform vec3 bb;
uniform vec3 pedal;
uniform vec3 hinge;
uniform vec3 lever;
uniform vec3 left_grip;
uniform vec4 cogs; // rear and front radius, angle of the tangent, pitch
uniform vec3 run_ends;

varying flat int slot;
varying vec3 local;
varying flat int joint;

mat2 spin(float a) {
    return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}
vec3 rotate(vec3 v,vec3 axis,float angle) {
    return v*cos(angle)+cross(axis,v)*sin(angle)+axis*(dot(axis,v)*(1.-cos(angle)));
}
// Develop each side plate and roller along the two pitch circles. Link
// travel wraps in whole teeth, even if the host reduces phase modulo TAU.
void chain_link(inout vec3 p,inout vec3 normal,float index,float phase) {
    float q=mod(index+phase*(46./TAU),108.)*cogs.w;
    vec2 along=normalize(bb.yz-bike_rear.yz);
    vec2 up=vec2(along.y,-along.x);
    float angle=-cogs.z;
    vec2 center=bike_rear.yz;
    float radius=cogs.x;
    float straight=q;
    if(q>run_ends.z){
        angle=PI+cogs.z+(q-run_ends.z)/cogs.x;
        straight=0.;
    }else if(q>run_ends.x){
        center=bb.yz;
        radius=cogs.y;
        angle=PI+cogs.z;
        straight=q-run_ends.y;
        if(q<run_ends.y){
            angle=(q-run_ends.x)/cogs.y-cogs.z;
            straight=0.;
        }
    }
    vec2 n=up*cos(angle)+along*sin(angle);
    vec2 t=vec2(-n.y,n.x);
    p.yz=center+n*(radius+p.y)+t*(straight+p.z);
    normal.yz=n*normal.y+t*normal.z;
}
void vertex() {
    local=VERTEX;
    slot=int(UV2.x+.5);
    joint=int(UV2.y+.5);
    // Joints are evaluated in bind space. Crank and chain have their own
    // phase, so the hubs may coast while the rider holds the pedals still.
    if(joint==12){
        chain_link(VERTEX,NORMAL,UV.x,motion.y);
    }else if(joint==1||joint==3||joint==10){
        vec2 center=joint==3?bike_front.yz:bike_rear.yz;
        mat2 r=spin(joint==10?motion.y*2.421052632:motion.x);
        VERTEX.yz=center+r*(VERTEX.yz-center);
        NORMAL.yz=r*NORMAL.yz;
    }else if(joint==4){
        mat2 r=spin(motion.y);
        VERTEX.yz=bb.yz+r*(VERTEX.yz-bb.yz);
        NORMAL.yz=r*NORMAL.yz;
    }else if(joint==5||joint==6){
        vec2 offset=pedal.yz*(joint==5?1.:-1.);
        mat2 level=spin(joint==5?action.x:action.y);
        VERTEX.yz=bb.yz+spin(motion.y)*offset+level*(VERTEX.yz-bb.yz-offset);
        NORMAL.yz=level*NORMAL.yz;
    }else if(joint==7){
        const vec3 axis=vec3(.87996604,.46671605,.08852058);
        float a=(1.-motion.w)*1.18548501;
        VERTEX=hinge+rotate(VERTEX-hinge,axis,a);
        NORMAL=rotate(NORMAL,axis,a);
    }else if(joint==8||joint==9){
        float s=joint==8?1.:-1.;
        vec2 pivot=lever.xz*vec2(s,1.);
        mat2 r=spin(-s*.258*action.z);
        VERTEX.xz=pivot+r*(VERTEX.xz-pivot);
        NORMAL.xz=r*NORMAL.xz;
    }
    if(joint==2||joint==3||joint==8||joint==9||joint==11){
        float yaw=motion.z*(joint==11?COLOR.a:1.);
        VERTEX=bike_stem+rotate(VERTEX-bike_stem,bike_fork,yaw);
        NORMAL=rotate(NORMAL,bike_fork,yaw);
    }
}

// One monochrome, mip-mapped print plate for four pieces of artwork.
float mark(vec2 uv,float row) {
    vec2 sample_at=vec2(uv.x,(uv.y+row)*.25);
    vec2 st=vec2(clamp(uv.x,.002,.998),(clamp(uv.y,.01,.99)+row)*.25);
    float m=textureGrad(markings,st,dFdx(sample_at),dFdy(sample_at)).r;
    return m*step(max(abs(uv.x-.5),abs(uv.y-.5)),.5);
}
float stipple(vec3 p) {
    vec3 a=fract(p*vec3(.1031,.11369,.13787));
    a+=dot(a,a.yzx+19.19);
    return fract((a.x+a.y)*a.z);
}
float line(float u,float width) {
    float edge=max(.001,fwidth(u)*.6);
    return 1.-smoothstep(width-edge,width+edge,abs(fract(u+.5)-.5));
}

void fragment() {
    vec3 rgb=pow(COLOR.rgb,vec3(2.2));
    vec3 world_p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
    vec3 ray=reflect(mat3(INV_VIEW_MATRIX)*(-VIEW),n);
    float dist=length(VERTEX);
    float closeup=1.-smoothstep(1.7,5.4,dist);
    // Drop subpixel pores before the filter reprojects them during a turn.
    float grain_gain=closeup*(1.-smoothstep(.00052,.0021,length(fwidth(local))));
    float face=clamp(dot(NORMAL,VIEW),0.,1.);
    float night=action.w;
    float rain=water;
    vec4 reflected=vec4(0.);
    bool enamel=slot==0||slot==1||slot==9;
    ROUGHNESS=.52;
    METALLIC=.0;
    SPECULAR=.45;
    float shelter=joint==11?1.:COLOR.a;
    AO=.97*shelter;
    if((enamel||slot==2||slot==13||slot==17)&&dist<15.){
        reflected=street_reflection(world_p,ray,dist,.18);
        float road=smoothstep(.15,.55,-ray.y);
        reflected=mix(reflected,vec4(vec3(.045,.054,.064)*(.35+.65*street_light.x),1.),road);
    }
    if(enamel){
        rgb=slot==1?ink:paint;
        if(slot==9){
            float logo=mark(UV,0.);
            // Ink follows the soft radius of the lower beam, including the
            // two wraparound pinstripes at the bottom bracket.
            float t=local.y+.85*local.z;
            float bands=1.-smoothstep(.013,.015,abs(t-.355));
            bands+=1.-smoothstep(.003,.005,abs(t-.388));
            rgb=mix(rgb,ink,max(logo,bands));
        }
        rgb*=.86+.44*(1.-face);
        METALLIC=.32;
        SPECULAR=.57;
        float veil=rain_glare(ray,rain);
        ROUGHNESS=mix(.234-.09*rain,.355,veil);
        CLEARCOAT=.95;
        CLEARCOAT_ROUGHNESS=mix(.12-.06*rain,.34,veil);
        if(rain>.025&&dist<5.4){
            vec3 drops=beading(local,3.,rain,1.96)*closeup;
            drops*=.8*smoothstep(-.4,.15,n.y);
            NORMAL=normalize(NORMAL+vec3(.079*drops.xy,0.));
            reflected=wet_reflection(reflected,drops,street_light.x);
            CLEARCOAT_ROUGHNESS+=.17*drops.z;
        }
    }else if(slot==2||slot==13||slot==19){
        METALLIC=slot==19?.63:.84;
        ROUGHNESS=slot==13?.198:mix(.322,.184,smoothstep(.05,.46,rgb.r))-.044*rain;
        if(slot==19&&dist<4.){
            vec2 q=local.yz-(joint==1?bike_rear.yz:bike_front.yz);
            vec2 uv=vec2(fract(atan(q.y,q.x)*sign(local.x)*.31830989)*8.-3.5,
                         .5+(length(q)-.295)*68.);
            rgb=mix(rgb,vec3(.83,.82,.73),mark(uv,3.));
        }
    }else if(slot==3||slot==4){
        ROUGHNESS=.765-.246*rain;
        if(slot==4&&dist<5.4){
            // A rolled chevron tread in tyre coordinates, filtered at distance.
            vec2 q=local.yz-(joint==1?bike_rear.yz:bike_front.yz);
            float theta=atan(q.y,q.x);
            float x=abs(local.x);
            float u=theta*17.188734+x*61.;
            float cut=line(u,.118)*smoothstep(.001,.006,x);
            float shoulder=line(x*92.-.25,.085)*smoothstep(.005,.009,x);
            float groove=max(cut,shoulder)*closeup;
            vec2 slope=vec2(dFdx(groove),-dFdy(groove));
            rgb*=1.-.78*groove;
            ROUGHNESS+=.16*groove;
            NORMAL=normalize(NORMAL+vec3(.42*slope,0.));
        }
    }else if(slot==5||slot==20){
        float grain=(stipple(floor(local*1320.))-.5)*grain_gain;
        rgb=hide_tint*(slot==20?.36:1.)*(.92+.19*grain+.23*(1.-face));
        ROUGHNESS=.52+.19*grain-.18*rain;
        if(joint==2&&dist<2.){
            // Two sewn seams bound a perforated leather pad on each grip.
            float side=sign(local.x);
            vec3 q=local-left_grip*vec3(side,1.,1.);
            vec3 axis=normalize(vec3(side,0.,-.277));
            float h=dot(axis,q);
            float a=atan(q.y,dot(q,normalize(vec3(-.277*side,0.,-1.))));
            vec2 tile=vec2(149.*h,16.*a/PI);
            tile.x+=.5*mod(floor(tile.y),2.);
            float bore=1.-smoothstep(.056,.178,length(fract(tile)-.5));
            float pad=(1.-smoothstep(.046,.05,abs(h)))*smoothstep(.26,.46,abs(a-.508));
            float width=max(fwidth(h),.0001);
            float press=(1.-smoothstep(.00052,.00052+width,abs(abs(h)-.054)));
            float cover=1.-smoothstep(.8,2.,dist);
            rgb*=1.-(.56*bore*pad+.33*press)*cover;
            ROUGHNESS+=.17*bore*pad*cover;
        }
        SPECULAR=.41;
        CLEARCOAT=.19+.42*rain;
        CLEARCOAT_ROUGHNESS=.44-.24*rain;
    }else if(slot==6||slot==14){
        ROUGHNESS=.36;
        if(slot==6){
            float dots=stipple(floor(local*410.))-.5;
            rgb*=1.+.27*dots*closeup;
            EMISSION=rgb*(.01+.085*night)*(.15+.85*face);
        }else{
            rgb*=.45+.47*line((local.x+local.z)*191.,.32);
        }
    }else if(slot==7||slot==17){
        METALLIC=.58;
        ROUGHNESS=.102;
        float radius=length(local.xy-vec2(0.,.862));
        float fresnel=line(radius*277.,.16);
        vec3 led=vec3(.82,.913,1.);
        if(slot==17){
            float lens=smoothstep(.008,.010,radius)*(1.-smoothstep(.020,.022,radius));
            float facets=line(local.x*427.,.19);
            rgb=mix(vec3(.021,.036,.052),vec3(.57,.72,.84),lens*(.42+.30*fresnel+.24*facets));
            rgb=mix(rgb,vec3(.88,.81,.62),1.-smoothstep(.003,.004,radius));
            rgb=mix(rgb,vec3(.17,.28,.37),1.-closeup);
            METALLIC=.71;
            CLEARCOAT=.96;
            CLEARCOAT_ROUGHNESS=.08;
        }
        EMISSION=led*(slot==7?(.035+night*3.1):((.24+.76*face)*night*(4.7+1.6*fresnel)));
    }else if(slot==8||slot==16){
        float reflector=line(local.x*191.,.23)*closeup;
        ROUGHNESS=.167;
        METALLIC=.29;
        vec3 red=vec3(1.,.006,.002);
        rgb*=slot==8?.95:.36+.31*reflector;
        float segments=1.-.53*line(local.x*112.,.092)*closeup;
        EMISSION=red*(slot==8?segments*(1.17*night+5.6*action.z):
            ((.22+.144*reflector)*night+.86*action.z));
    }else if(slot==10||slot==15){
        vec2 uv=vec2((UV.x-.5)*.49+.5,UV.y);
        float graphic;
        if(slot==15){
            vec2 crest=vec2((UV.x-.5)*.298+.5,(UV.y-.035)/.606);
            vec2 district=vec2((UV.x-.5)*.42+.5,(UV.y-.635)/.333);
            graphic=max(mark(crest,2.),mark(district,1.));
        }else{
            graphic=mark(uv,1.);
        }
        rgb=mix(vec3(.011,.022,.031),vec3(.98,.74,.38),graphic);
        METALLIC=.51;
        ROUGHNESS=.25;
    }else if(slot==11){
        rgb=gum*(1.+.15*(stipple(floor(local*990.))-.5)*grain_gain);
        ROUGHNESS=.71-.24*rain;
    }else if(slot==12){
        // Rollers travel along the common tangent. The sprocket continues
        // to move with the crank when the wheel freewheels.
        float link=UV.x-motion.y*7.321127382;
        float phase=fract(link+.5)-.5;
        float width=abs(UV.y-.5);
        float antialias=min(.5,fwidth(link));
        float bolt=1.-smoothstep(.095-antialias,.14+antialias,length(vec2(phase,width*.85)));
        float plate=line(link,.27);
        rgb=mix(vec3(.065,.068,.071),vec3(.28,.29,.30),.43*plate+.57*bolt);
        METALLIC=.83;
        ROUGHNESS=.31;
    }
    RADIANCE=reflected;
    IRRADIANCE=ffm_irradiance(world_p,n);
    ALBEDO=rgb*mix(.58,1.,shelter);
}

