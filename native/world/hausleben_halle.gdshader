shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
#include "res://steinschnitt/ost.gdshaderinc"
uniform sampler2DArray facades : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray shops : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://fx/spiegelstadt.gdshaderinc"
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weathering : filter_linear_mipmap, repeat_enable;
uniform sampler2D lettering : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 hands=vec4(-.847,-.531,.743,-.669);
uniform float daylight=1.;
uniform float wetness=0.;

varying flat vec3 pigment;
varying flat vec3 finish;
varying vec3 world_p;
varying vec3 local_p;
varying flat vec3 world_n;

void vertex() {
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    local_p=VERTEX;
    world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    finish=CUSTOM0.xyz;
    pigment=COLOR.rgb;
}

float noise_at(vec2 tile) {
    vec3 n=fract(vec3(tile.xyx)*vec3(.11369,.13787,.13937));
    n+=dot(n,n.yzx+19.19);
    return fract((n.x+n.y)*n.z);
}

float hand(vec2 p,vec2 axis,float radius,float width,float aa) {
    float along=dot(axis,p);
    float d=length(p-axis*clamp(along,-.092,radius));
    return 1.-smoothstep(width-aa,width+aa,d);
}

vec3 concourse(vec2 face,vec2 slope,float aa,float distance_m) {
    // Both layers use the same metre origin across all three portals.
    // Explicit mip level keeps the steelwork quiet at a shallow angle.
    float lod=clamp(log2(max(1.,aa*51.*(1.+.42*length(slope)))),.0,4.);
    vec2 back=(face+slope*8.46)/vec2(38.85,11.64);
    vec2 st=vec2(fract(back.x),(517.+299.*clamp(1.-back.y,.0,1.))/1024.);
    vec3 hall=textureLod(lettering,st,lod).rgb;
    float lower=smoothstep(-.05,.05,back.y);
    hall=mix(vec3(.136,.102,.069),hall,lower);
    hall=mix(hall,vec3(.039,.061,.077),smoothstep(.88,1.14,back.y));
    if(distance_m<74.) {
        vec2 near=(face+slope*3.18)/vec2(25.57,4.89);
        float weight=smoothstep(.014,.092,near.y)*(1.-smoothstep(.859,.966,near.y));
        if(weight>.001){
            vec2 uv=vec2(fract(near.x),(829.+191.*(1.-near.y))/1024.);
            vec4 commuters=textureLod(lettering,uv,lod);
            hall=mix(hall,commuters.rgb,.876*weight*commuters.a*(1.-smoothstep(42.,74.,distance_m)));
        }
    }
    return hall;
}

void fragment() {
    vec3 n=FRONT_FACING?world_n:-world_n;
    vec3 dir=dot(n.xz,n.xz)>.0001?normalize(vec3(n.z,0.,-n.x)):vec3(1.,0.,0.);
    vec3 up=cross(n,dir);
    vec3 to_camera=CAMERA_POSITION_WORLD-world_p;
    float dist=length(to_camera);
    vec3 eye=to_camera/max(.004,dist);
    vec2 p=vec2(dot(world_p,dir),dot(world_p,up));
    vec2 dx=dFdx(p),dy=dFdy(p);
    float aa=clamp(min(length(dx),length(dy))*.57,.001,.137);
    float detail=1.-smoothstep(.043,.106,aa);
    float night=max(1.-smoothstep(.074,.92,daylight),street_light.y*.76);
    float y=world_p.y;
    float wet=wetness;
    float rough=finish.r;
    float metal=.0;
    float ao=1.;
    vec3 base=pigment,glow=vec3(0.);
    vec4 reflected=vec4(0.);
    int mode=int(finish.b+.5);
    if(mode==6||(mode==0&&rough>.69)){
        // Stagger the rusticated base courses. The thin upper archivolts
        // have dressed sandstone instead of bricks bending around a curve.
        vec2 st=p*vec2(.293,-.254);
        vec3 wear=textureGrad(weathering,st,dx*vec2(.293,-.254),dy*vec2(.293,-.254)).rgb;
        float dust=wear.r*.243+wear.g*.21;
        if(mode==6){
            point_stone(p,dx,dy,UV,dir,up,finish.g,y,n,base,ao);
        }else if(abs(n.y)<.055&&y<13.&&detail>.002){
            float pitch=y<6.31?.529:.434;
            vec2 tile=p/vec2(1.717,pitch);
            tile.x+=.5*mod(floor(tile.y),2.);
            vec2 d=(fract(tile+.5)-.5)*vec2(1.717,pitch);
            float joint=1.-smoothstep(.006-aa,.018+aa,abs(d.y));
            float end=1.-smoothstep(.004-aa,.014+aa,abs(d.x));
            float block=noise_at(floor(tile));
            float light=smoothstep(.011-aa,.03+aa,d.y)*(1.-smoothstep(.035-aa,.055+aa,d.y));
            base*=1.+detail*(.124*(block-.51)-.49*joint-.228*end+.093*light);
            n+=up*joint*sign(d.y)*.353*detail;
            rough+=.127*max(joint,end)*detail;
        }
        if(mode!=6&&detail>.001){
            vec2 scale=vec2(.37,-.37);
            vec3 freckle=textureGrad(relief,vec3(p*scale,2.),dx*scale,dy*scale).rgb;
            vec3 bump=textureGrad(relief,vec3(p*scale,3.),dx*scale,dy*scale).rgb;
            n+=(dir*(bump.r-.5)+up*(bump.g-.5))*.93*detail;
            base*=mix(vec3(1.),freckle*2.,detail*.45);
            rough+=detail*(bump.b-.5)*.167;
        }
        float eaves=1.-smoothstep(.0,.87,abs(y-11.84));
        float splash=1.-smoothstep(.02,.84+wear.r*.48,y);
        if(mode==6){
            ao*=1.-.145*eaves-.11*max(.0,-n.y);
            base*=1.-dust*(.74+.54*eaves+.76*splash)-.155*wet;
        }else{
            ao=.946-.224*eaves-.275*splash-.148*max(.0,-n.y);
            base*=1.-dust*(.79+.61*eaves+.72*splash)-.16*wet;
        }
        // A small pool of reflected light on the two reveals next to each
        // lamp. Shared pool lighting takes over on objects and paving.
        if(local_p.x>0.&&local_p.x<2.1&&abs(local_p.z+8.51)<13.4){
            float u=abs(mod(local_p.z+8.51+4.535,9.07)-4.535);
            vec2 delta=vec2(u-2.675,y-3.97);
            glow+=night*vec3(.36,.223,.114)*base/(1.+1.72*dot(delta,delta));
        }
        if(night>.004&&local_p.x>.75&&y>14.37&&y<28.3) {
            float span=abs(local_p.z+8.51);
            float u=min(abs(span-16.76),abs(span-4.416));
            float h=y-14.37;
            float cone=1.-smoothstep(.26,.94,u/(.63+h*.329));
            float falloff=smoothstep(.04,.691,h)*(1.-smoothstep(4.5,12.76,h));
            float arch=length(vec2(span/13.22,(y-14.32)/10.63));
            float return_light=(1.-smoothstep(.044,.239,abs(arch-1.11)))*smoothstep(.3,4.,h);
            float facing=.68+.32*max(.0,-n.y);
            // The narrow pair on the clock plinth face slightly inwards.
            float bezel=1.-smoothstep(.14,.81,abs(span-2.276+h*.284)/(.52+h*.31));
            float spill=bezel*smoothstep(.04,.38,h)*(1.-smoothstep(1.02,3.98,h));
            glow+=night*base*vec3(1.,.582,.254)*facing*(.297*cone*falloff+.082*return_light+.172*spill);
        }
        if(night>.01&&local_p.x>.18&&abs(local_p.z+8.51)<20.46&&y<28.32){
            glow+=night*night*ao*east_lighting(local_p,base,n);
        }
    }else if(mode==1){
        // Steel panes are set against the interior trusses. Their depth
        // shifts as one approaches the doors, unlike a mirrored photograph.
        float incidence=clamp(dot(eye,n),.039,1.);
        float fresnel=pow(1.-incidence,4.);
        vec2 slope=-vec2(dot(eye,dir),dot(eye,up))/incidence;
        vec2 span=vec2(.757,1.016);
        vec2 tile=p/span;
        float random=noise_at(floor(tile));
        vec2 edge=abs(fract(tile+.5)-.5)*span;
        float lead=(1.-smoothstep(.012-aa,.021+aa,min(edge.x,edge.y)))*detail;
        if(finish.g>.12&&dist<157.){
            vec3 hall=concourse(p,slope,aa,dist);
            vec3 far_tint=vec3(.122,.091,.069)*(.61+random*.54);
            glow=mix(hall,far_tint,smoothstep(92.,157.,dist))*(.33+.926*night);
        }else{
            vec2 steel=abs(fract((p+slope*3.86)*vec2(.214,.304)+.5)-.5);
            float post=1.-smoothstep(.011,.028+aa,min(steel.x,steel.y));
            float light=smoothstep(.24,.45,random)*(1.-smoothstep(.0,.11+aa,steel.y));
            glow=vec3(.054,.065,.076)*(.21+.55*random+night*(.66+light))*(1.-.66*post);
        }
        if(local_p.x>.0&&local_p.x<1.6&&abs(local_p.z+8.51)<27.5&&dist<141.){
            // Mullions on the principal windows are already modelled.
            lead*=.22;
            vec3 curve=n+dir*(random-.5)*.039;
            vec3 ray=transpose(mat3(MODEL_MATRIX))*reflect(-eye,normalize(curve));
            vec3 town=arcade_reflection(ray,local_p,dist,night);
            float blend=1.-smoothstep(97.,141.,dist);
            float coating=(.157+.098*random+.251*fresnel)*(1.-.33*wet);
            glow=mix(glow,glow*(.481+night*.41)+town*vec3(.94,.987,1.)*coating,blend);
            if(y>14.3)glow*=mix(vec3(1.),vec3(.703,.361,.17),night*blend);
        }
        glow*=(1.-.89*fresnel)*(1.-lead);
        base=mix(pigment*(.39+.38*random),vec3(.175,.176,.153),lead);
        n+=dir*(random-.5)*.016;
        metal=.24+.39*lead;
        rough+=lead*.24;
        if(dist<44.&&local_p.x> -34.){
            reflected=street_reflection(world_p+n*.165,reflect(-eye,normalize(n)),dist,rough);
            reflected.a*=(.73+.24*fresnel)*(1.-lead);
        }
    }else if(mode==2||mode==3){
        base*=texture(lettering,UV*vec2(1.,.5)).rgb;
        if(mode==3){
            vec2 pos=(UV*vec2(2048.,1024.)-vec2(251.,500.))/vec2(241.,482.);
            float width=clamp(aa,.002,.166);
            float ink=max(hand(pos,hands.xy,.598,.049,width),hand(pos,hands.zw,.817,.031,width));
            ink=max(ink,1.-smoothstep(.066-width,.085+width,length(pos)));
            base=mix(base,vec3(.012,.017,.024),ink);
            base=mix(base,vec3(.114,.096,.073),smoothstep(.975-width,1.+width,length(pos)));
        }
        glow=base*finish.g*(.347+night*1.32);
    }else if(mode==4){
        vec2 zinc=local_p.xz*vec2(1.72,.47);
        float seam=abs(fract(zinc.x+.5)-.5);
        float rib=(1.-smoothstep(.01,.055+aa,seam))*detail;
        base*=.85+.22*noise_at(floor(zinc))+.21*rib;
        metal=.47;
    }else if(mode==8){
        // Shielded, linear LED sources appear opal white in daylight.
        glow=pigment*finish.g*night*night;
        metal=.084;
    }else{
        metal=rough<.28?.07:.54;
        glow=pigment*finish.g*(.17+1.79*night);
    }
    if(night>.01&&y>29.37&&abs(local_p.z+8.51)<2.57&&local_p.x>-.95){
        // The blue accent falls on the globe and Atlas' raised arms. A
        // softer warm light reaches his torso from the stone pedestal.
        float side=1.-clamp(dot(n,mat3(MODEL_MATRIX)[0]),.0,1.);
        float blue=smoothstep(29.92,32.43,y);
        vec3 hue=mix(vec3(.263,.145,.072),vec3(.037,.129,.525),blue);
        glow+=hue*(.27+.79*side)*night*night;
    }
    n=normalize(n);
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    ALBEDO=max(vec3(.001),base*ao);
    ROUGHNESS=clamp(rough*(1.-.237*wet),.085,.98);
    METALLIC=metal;
    SPECULAR=mode==1?.69:.396;
    RADIANCE=reflected;
    EMISSION=glow;
    AO=ao*ffm_light(ffm_field(world_p+n*.68),n);
    AO_LIGHT_AFFECT=.29;
    IRRADIANCE=ffm_irradiance(world_p+n*.68,n);
}
