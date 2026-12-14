shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Linear hull colour + row in the common register. The instances keep the
// same geometry and bind the same wetness, ambient light and texture state.
instance uniform vec4 ship : instance_index(0);
instance uniform vec2 detail_range : instance_index(1);
instance uniform vec4 incident : instance_index(2); // local XZ, attention, jolt
uniform sampler2D register_map : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D passengers : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 weather = vec3(0.,1.,0.); // rain, daylight, simulation time
varying flat vec4 finish;
varying vec3 local;
varying vec3 world_p;

void vertex() {
    finish=CUSTOM0;
    float t=weather.z+ship.w*1.173;
    if(finish.w>7.5){
        // The only moving body parts are above the collar. Crew look in
        // their direction of travel while passengers turn toward the banks.
        vec3 p=VERTEX-finish.xyz;
        float seed=ship.w+finish.x*2.7+finish.z*.93;
        float turn=sin(.61*t+seed)*.74+sin(.997*t-seed)*.26;
        float a=(finish.w>8.5?.14:.43)*turn;
        if(incident.z+incident.w>.001){
            // Alternating salon seats face one another across the tables.
            vec2 target=incident.xy-finish.xz;
            bool salon=ship.w<.5 || abs(ship.w-4.)<.5;
            if(salon && finish.w<8.5 && finish.z>-5.8 &&
                mod(finish.z+5.166,2.664)>1.332)target=-target;
            float glance=clamp(-atan(target.x,max(.26,target.y)),-1.06,1.06);
            float response=smoothstep(.04+.19*(1.+sin(seed*4.)),.94,incident.z);
            a=mix(a,glance,response*.92);
            float brace=incident.w*smoothstep(-.63,-.04,p.y)*(.74+.26*sin(seed));
            VERTEX.y-=.081*brace;
            VERTEX.xz-=.063*brace*incident.xy/max(length(incident.xy),.5);
        }
        a*=smoothstep(-.082,.04,p.y);
        mat2 r=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
        VERTEX.xz=finish.xz+r*p.xz;
        NORMAL.xz=r*NORMAL.xz;
        VERTEX.y+=.005*sin(2.16*t+seed)*smoothstep(-.47,.0,p.y);
    }else if(finish.w>6.5){
        // The hoist remains seated on the staff in either direction of travel.
        float wave=sin(9.71*UV.x-6.64*t+UV.y*.69);
        VERTEX.x+=UV.x*(.052*wave+.024*sin(15.*UV.x-8.91*t));
        VERTEX.y+=UV.x*.017*sin(6.7*UV.x-4.7*t);
    }
    local=VERTEX;
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
    float dist=length(VERTEX);
    if(detail_range.y>.5 && dist>detail_range.x){
        float dissolve=smoothstep(detail_range.x,detail_range.y,dist);
        float threshold=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
        if(threshold<dissolve)discard;
    }
    // The planar mirror sees the Main from below. Clip the immersed keel
    // against the same plane so it cannot cover the reflected topsides.
    if(CAMERA_POSITION_WORLD.y< -4.04 && world_p.y< -4.0)discard;
    int style=int(finish.w+.5);
    vec3 n=normalize(FRONT_FACING?NORMAL:-NORMAL);
    vec3 world_n=mat3(INV_VIEW_MATRIX)*n;
    vec3 base=pow(COLOR.rgb,vec3(2.2));
    float rough=finish.x;
    float metal=finish.y;
    float glow=finish.z;
    float day=weather.y;
    float dusk=max(1.-smoothstep(.06,.68,day),.49*weather.x);
    float close_up=1.-smoothstep(20.,88.,dist);
    float wet=weather.x*(.48+.52*max(world_n.y,.0));
    float occlusion=.96;
    vec3 light=vec3(0.);
    float coat=.0;
    vec2 st=local.xz+local.y*vec2(.718,.344);
    float grain_y=texture(grain,st*.83).g-.5;
    if(style==1){
        // Low sheen from grime near the load line, broken by the vertical
        // streaks under scuppers. The detail follows the moving hull.
        vec3 patina=texture(grain,vec2(local.z*.624+local.x*.245,local.y*.137)).rgb;
        float line=world_p.y+4.-.056+grain_y*.12;
        float stain=(1.-smoothstep(.02,.312,line))*(.44+.56*patina.r);
        float streak=smoothstep(.57,.84,patina.b)*close_up;
        base=ship.rgb*(.945+.17*grain_y);
        base=mix(base,base*vec3(.31,.41,.275)+vec3(.008,.015,.006),stain);
        base*=1.-streak*.128;
        rough+=.115*stain+.077*streak+.052*grain_y;
        coat=.79-.32*stain;
        wet=max(wet,1.-smoothstep(.01,.18,line));
    }else if(style==2){
        vec2 uv=abs(world_n.y)>.56?local.xz:vec2(local.y,local.z+local.x);
        float plank=uv.x*9.6;
        float px=max(fwidth(plank),.0001);
        float seam=(1.-smoothstep(.016-.49*px,.016+.49*px,abs(fract(plank+.5)-.5)))*(1.-smoothstep(.02,.41,px));
        float fibre=texture(grain,uv*vec2(8.7,.67)).b;
        base*=.868+.21*fibre+.092*sin(13.6*floor(plank));
        base*=1.-.73*seam;
        occlusion*=1.-.51*seam;
        coat=.34;
    }else if(style==3||style==7){
        float weave=texture(grain,st*11.).r;
        base*=.858+.213*weave+.17*grain_y;
        rough+=.129*grain_y;
        if(style==7)BACKLIGHT=base*.27;
    }else if(style==4){
        vec4 ink=texture(register_map,UV+vec2(.0,ship.w*.109375));
        if(ink.a<.36)discard;
        base=ink.rgb;
        light+=base*(.064+.069*dusk);
    }else if(style==6){
        // Alternating embossed chequers and a matt strip at panel joints.
        vec2 plate=local.xz*vec2(19.,23.);
        vec2 cell=floor(plate);
        vec2 uv=fract(plate)-.5;
        if(mod(cell.x+cell.y,2.)>.5)uv=uv.yx;
        vec2 diamond=uv*vec2(7.7,2.52);
        float reach=1.-smoothstep(.21,.89,max(fwidth(plate.x),fwidth(plate.y)));
        float ridge=(1.-smoothstep(.35,1.,length(diamond)))*reach;
        float seam=abs(fract(local.z*.617+.36)-.5);
        float joint=(1.-smoothstep(.0,.003+fwidth(local.z)*.36,seam))*close_up;
        base*=.82+.17*grain_y+.17*ridge-.38*joint;
        rough+=.135*grain_y-.125*ridge;
    }else if(style>=8){
        vec4 actor=texture(passengers,UV);
        if(actor.a<.43)discard;
        base=actor.rgb*vec3(.80,.77,.734);
        rough=.74;
        metal=.0;
        glow=.0;
        wet*=.12;
        occlusion=.77;
        light+=base*mix(vec3(.422,.278,.154),vec3(.139,.15,.166),day);
    }else{
        base*=.984+.091*grain_y;
        rough+=.045*grain_y;
        coat=max(.0,.44-rough);
    }
    RADIANCE=vec4(.0);
    if(metal>.36||style==1){
        // Keep real sky, probes, directional highlights and SSR above the
        // horizon. Below it the varnish faces the green-brown Main.
        vec3 ray=reflect(-(mat3(INV_VIEW_MATRIX)*VIEW),world_n);
        float water=1.-smoothstep(-.23,.027,ray.y);
        vec3 river=vec3(.026,.061,.049)*(.18+.82*day);
        RADIANCE=vec4(river,water*.85);
    }
    float shade=1.-smoothstep(.0,.64,world_p.y+4.);
    occlusion*=1.-.273*shade;
    NORMAL=n;
    ALBEDO=base*(1.-.123*wet);
    ROUGHNESS=clamp(rough*(1.-.235*wet),.085,.94);
    METALLIC=metal;
    SPECULAR=.454;
    CLEARCOAT=coat+.101*wet;
    CLEARCOAT_ROUGHNESS=.14-.041*wet;
    AO=occlusion;
    AO_LIGHT_AFFECT=.19;
    EMISSION=light+base*glow*(.095+.905*dusk);
}
