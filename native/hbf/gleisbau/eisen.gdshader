shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://hbf/gleisbau/halle.gdshaderinc"
uniform sampler2D prints : source_color, repeat_disable, filter_linear_mipmap_anisotropic;

float hand(vec2 pos,float phase,float head,float tail,float width,float aa){
    vec2 d=vec2(sin(phase),cos(phase));
    vec2 q=pos-d*clamp(dot(pos,d),-tail,head);
    return 1.-smoothstep(width-aa,width+aa,length(q));
}
// Both sides of a station clock have a local face UV. There are no little
// animated nodes or viewports, and no elapsed-time drift after fast travel.
vec3 clock_face(vec2 u,bool old){
    float px=clamp(.65*length(fwidth(u)),.001,.14);
    float r=length(u);
    vec3 ivory=old?vec3(1.,.844,.56):vec3(.923,.953,.956);
    vec3 ink=vec3(.008,.015,.021);
    float a=atan(u.x,u.y+.000001)/6.2831853;
    float fine=(1.-smoothstep(.004,.04,px))*smoothstep(.771,.788,r)*(1.-smoothstep(.034,.093+px*21.,edge(a*60.)));
    float heavy=(1.-smoothstep(.045,.109+px,edge(a*12.)))*smoothstep(.597,.628,r);
    vec3 col=mix(ivory*(1.-.112*r*r),ink,clamp(fine+heavy,0.,1.));
    float minute=sky.z*6.2831853;
    float hrs=hand(u,minute/12.,.463,.104,.049,px);
    float mins=hand(u,minute,.675,.132,.031,px);
    col=mix(col,ink,max(hrs,mins));
    float sec=minute*60.;
    float needle=hand(u,sec,.568,.22,.012,px);
    float dot_r=length(u-.573*vec2(sin(sec),cos(sec)));
    if(!old)col=mix(col,vec3(.89,.021,.009),max(needle,1.-smoothstep(.064-px,.064+px,dot_r)));
    col=mix(col,old?vec3(.36,.195,.055):ink,1.-smoothstep(.064-px,.064+px,r));
    return col;
}
// Reflection of the middle vault, sampled at the ray's intersection with
// the upper glazing. The same truss rhythm curves across every cab window.
vec3 carriage_glint(vec3 r){
    float side=(26.21-sign(r.z)*p.z)/max(.117,abs(r.z));
    float high=(29.173-p.y)/max(r.y,.123);
    vec3 q=p+min(side,high)*r;
    float x=(q.x+58.)/14.375;
    float dark=line_aa(x,.017);
    float slat=line_aa(x*8.,.033);
    float field=smoothstep(8.,17.,q.y);
    float line=line_aa((q.y-5.31)/8.67,.022)*.73;
    float joint=line_aa(q.z/1.741,.027);
    vec3 haze=sky_color()*(.061+.734*field);
    haze*=1.-.41*dark-.16*slat-.213*joint;
    haze+=vec3(.373,.25,.139)*line*(.34+lamp_level());
    haze+=vec3(.071,.087,.134)*smoothstep(.0,.42,r.y);
    return haze;
}
void fragment(){
    vec3 n=normalize(normal_h)*(FRONT_FACING?1.:-1.);
    vec3 right=abs(n.y)<.81?normalize(vec3(n.z,.0,-n.x)):vec3(1.,.0,.0);
    vec3 up=cross(n,right);
    vec2 uv=vec2(dot(p,right),dot(p,up));
    float near=1.-smoothstep(8.,32.,length(eye-p));
    vec4 mark=texture(patina,uv*vec2(.376,.192));
    vec4 micro=texture(patina,uv*1.35);
    float grit=micro.b-.5;
    float ao=tint.a;
    float gloss=finish.x;
    float metal=finish.y;
    float lift=.047;
    float power=finish.w;
    float warm=lamp_level();
    int k=int(finish.z+.5);
    vec3 col=tint.rgb;
    vec3 glow=vec3(0.);
    float base=1.-smoothstep(.94,1.56,p.y);
    float drip=smoothstep(.555,.942,mark.a+.175*base);
    vec3 ray=reflect(normalize(p-eye),n);
    if(k==5||k==6){
        col=texture(prints,UV).rgb;
        if(k==6){
            vec2 grid=UV*vec2(textureSize(prints,0))*.589;
            col*=1.-.51*smoothstep(.328,.643,length(fract(grid)-.5))*(1.-smoothstep(.25,1.2,length(fwidth(grid))));
        }
        glow=col*power*(.868+.243*warm);
        col*=.622;
        lift=.012;
    }else if(k==7){
        glow=col*power*(.62+warm*.646);
        lift=.007;
    }else if(k==8){
        float band=edge((ray.y+.2)*4.66);
        glow=hall_reflection(ray)*(.105+.283*pow(1.-abs(dot(n,ray)),3.));
        glow+=vec3(.57,.312,.126)*(.078+warm*.28)*(.47+.53*smoothstep(.01,.039,band));
        col*=.88+.264*mark.b;
        lift=.008;
    }else if(k==9){
        // Lit host carriages in adjoining tracks. Seats, curtains and the
        // opposite strip of glazing sit at different ray depths.
        vec3 view=normalize(p-eye);
        vec2 shift=view.xy/max(.43,abs(view.z));
        vec2 cabin=vec2(p.x,p.y)+shift*2.49;
        vec2 seats=vec2(p.x,p.y)+shift*.448;
        float seat_x=abs(fract(seats.x*1.153)-.5);
        float seat_h=UV.y-shift.y*.39;
        float profile=.457+1.197*sq(seat_x)+.027*sin(floor(seats.x*1.153)*1.421);
        float cushion=(1.-smoothstep(.148,.196,seat_x))*smoothstep(profile,profile+.036,seat_h);
        float top=1.-smoothstep(profile+.079,profile+.128,seat_h);
        float curtains=smoothstep(.873,.987,UV.x)*(.31+.51*hash21(floor(p.xz)));
        float other=(1.-smoothstep(.404,.451,abs(fract(cabin.x*.574)-.5)))*
            smoothstep(.041,.109,UV.y-shift.y*1.935);
        float roof=1.-smoothstep(.034,.091,UV.y-shift.y*1.203);
        float lamp=line_aa((cabin.y+.256)*.857,.068)*roof;
        vec3 inside=mix(vec3(.216,.178,.117),vec3(.031,.067,.083),other*.92);
        inside+=vec3(1.,.817,.544)*lamp*.92;
        inside=mix(inside,mix(vec3(.012,.033,.052),vec3(.337,.293,.231),top),cushion);
        inside*=.64+.29*smoothstep(.0,.17,edge(seats.x*1.153));
        inside=mix(inside,vec3(.154,.102,.069),curtains);
        float border=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
        float oblique=pow(max(.0,1.-abs(dot(n,view))),2.);
        glow=inside*(.758+.549*warm)*(.563+.437*hash21(floor(vec2(p.x*.081,p.z+.275))));
        glow+=carriage_glint(ray)*(.156+.404*oblique);
        glow*=.55+.45*smoothstep(.0,.068,border);
        col*=.36;
        lift=.011;
    }else if(k==20){
        float base=smoothstep(2.07,3.376,p.y);
        vec3 curved=normalize(n+vec3(.0,(base-.38)*.17,n.z*.26));
        vec3 r=reflect(normalize(p-eye),curved);
        glow=carriage_glint(r)*(.081+.24*base);
        glow+=vec3(.04,.023,.013)*(.52+.439*edge(p.z*1.56))*warm;
        col*=.38;
        lift=.008;
    }else if(k==21){
        float height=smoothstep(.69,2.796,p.y);
        float chip=drip*(1.-height);
        col*=.836+.164*height-.299*chip+.079*grit;
        float gloss_line=1.-smoothstep(.004,.064,abs(ray.y-.07));
        glow+=carriage_glint(ray)*(.08+.127*height);
        glow+=vec3(.088,.064,.036)*gloss_line;
        gloss+=.236*chip;
        lift=.021;
    }else if(k==14||k==15){
        col=clock_face(UV,k==15);
        glow=col*power*(.817+.275*warm);
        col*=.29;
        lift=.004;
    }else if(k==3){
        col*=.92+.19*grit-.226*drip-.19*base;
        lift=.135;
    }else if(k==4){
        float along=abs(n.y)>.68?p.z:p.y;
        vec4 fibres=texture(patina,vec2(p.x*.34,along*6.353));
        float wave=sin(along*379.+fibres.a*7.16+fibres.b*2.9);
        col*=.681+.247*fibres.a+.21*grit+.143*wave*near;
        col+=vec3(.061,.036,.022)*smoothstep(.7,.925,fibres.a+.178*grit);
        gloss+=.084*(fibres.b-.5);
        lift=.094;
    }else if(k==1||k==2){
        vec2 rim=min(UV,vec2(1.)-UV);
        float worn=1.-smoothstep(.006,.086,min(rim.x,rim.y));
        float peel=smoothstep(.641,.91,micro.a+.16*base)*worn*near;
        vec3 rust=mix(vec3(.132,.043,.018),vec3(.392,.284,.162),mark.b);
        col=mix(col,rust,peel*(k==2?.21:.721));
        col*=1.+.093*grit-.188*drip;
        col+=worn*near*.024*micro.b;
        gloss+=.15*drip+.14*peel;
        metal*=1.-.54*peel;
        lift=k==2?.037:.071;
        if(p.y>10.){
            // A thin warm edge on the underside of silver-painted iron.
            float rim_light=pow(clamp(1.-abs(dot(ray,n)),.0,1.),3.);
            glow+=col*(.026+.087*rim_light)*vec3(1.,.822,.643);
        }
    }
    ao*=1.-.17*drip-.12*base;
    n=normalize(n+lift*(right*(micro.r-.5)+up*(micro.g-.5))*(.47+near*.53));
    vec3 light_fill=hall_light(p,n);
    ALBEDO=max(col,vec3(.0));
    METALLIC=metal;
    ROUGHNESS=clamp(gloss+.062*grit,.112,.951);
    SPECULAR=.377;
    AO=ao;
    AO_LIGHT_AFFECT=.56;
    NORMAL=normalize(mat3(VIEW_MATRIX)*transpose(mat3(hall_inverse))*n);
    IRRADIANCE=vec4(light_fill*.747,1.);
    RADIANCE=vec4(hall_reflection(ray)*(.272+.254*metal),1.);
    EMISSION=glow+col*light_fill*(.25+.19*metal)*ao;
}
void light(){
    // The survey shadow cannot describe the glazed sky. The analytic key
    // above replaces it, while passing trains and torches remain real lights.
    if(!LIGHT_IS_DIRECTIONAL){
        DIFFUSE_LIGHT+=max(dot(NORMAL,LIGHT),0.)*LIGHT_COLOR*ATTENUATION*.193;
    }
}
