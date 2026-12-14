shader_type spatial;
render_mode cull_disabled, unshaded;
#include "res://hbf/gleisbau/halle.gdshaderinc"
uniform sampler2D signs : source_color, repeat_disable, filter_linear_mipmap;
uniform vec4 station_name;

// The station continues with a shed on either side. Trace into the next
// bay, with separate depths for windows, trains, signs and support frames.
// This gives real parallax while staying inside the clipped city survey.
vec3 neighbour(vec3 ray){
    vec2 shift=ray.xy/max(abs(ray.z),.082);
    vec2 far_side=p.xy+shift*42.;
    vec2 rib=p.xy+shift*29.;
    vec2 train=p.xy+shift*16.;
    vec2 hanging=p.xy+shift*7.62;
    vec3 fill=sky_color();
    float l=lamp_level();
    vec3 mist=vec3(.017,.029,.064)+.31*fill;
    vec3 steel=vec3(.117,.162,.178)*(.62+.52*sky.x);
    vec3 bulb=vec3(1.,.684,.386)*(.44+.58*l);
    float bright=smoothstep(12.,23.,far_side.y);
    vec3 c=mix(mist*.42,fill*1.41,bright);
    c+=bulb*(.032+.13*line_aa((far_side.y-7.9)*.221,.023));
    // Traces of the barrel vault in the upper openings.
    float roof=smoothstep(.176,.572,ray.y);
    vec2 q=vec2(p.x+ray.x*(27.6-p.y)/max(ray.y,.087),ray.z*(27.6-p.y)/max(ray.y,.087));
    float principal=line_aa((q.x+58.)/14.375,.017);
    float joint=max(line_aa(q.x/1.82,.024),line_aa(q.y/1.32,.031));
    float compression=smoothstep(8.,23.,abs(q.y-26.49));
    float web=line_aa((q.x+58.+2.34*abs(fract(q.y*.142)-.5))/14.375,.013);
    float ridge=1.-smoothstep(.76,1.283,abs(q.y-26.49));
    vec3 panes_far=mix(fill*(1.17-.294*compression),steel,
        clamp(.273*joint+.76*principal+.756*web+.743*ridge,.0,1.));
    c=mix(c,panes_far,roof);
    float stanchion=edge((rib.x+58.)/14.375);
    float support=1.-smoothstep(.032,.039,stanchion);
    float shaft=1.-smoothstep(14.03,14.18,rib.y);
    c=mix(c,steel*.48,support*shaft);
    float trim=line_aa((rib.y-11.2)/2.971,.042)*shaft;
    c+=vec3(.118,.131,.138)*trim*support;
    float pillar=(1.-smoothstep(.012,.017,stanchion))*shaft;
    c=mix(c,steel*.24,pillar);
    float truss=1.-smoothstep(.049,.095,abs(rib.y-13.59+abs(stanchion-.5)*6.));
    c=mix(c,steel,.694*truss);
    c=mix(c,steel*.721,1.-smoothstep(.592,.694,abs(rib.y-14.64)));
    c+=bulb*line_aa((rib.y-8.99)/24.,.006)*.91;
    float x=fract((train.x+81.)/22.6);
    float strip=1.-smoothstep(.465,.48,abs(x-.5));
    float near=1.-smoothstep(-82.,-78.,train.x);
    float body=smoothstep(.51,.68,train.y)*(1.-smoothstep(3.88,4.18,train.y));
    float bays=fract(train.x/1.981);
    float window=(1.-smoothstep(.322,.37,abs(bays-.5)))*(1.-smoothstep(.447,.514,abs(train.y-2.67)));
    vec3 coat=ray.z>0.?vec3(.314,.044,.027):vec3(.424,.485,.495);
    vec3 train_col=coat*(.36+.44*sky.x);
    train_col=mix(train_col,steel*.21,1.-smoothstep(.55,.704,abs(train.y-2.68)));
    train_col=mix(train_col,bulb*(.154+.368*hash21(vec2(floor(train.x/1.981),1.))),window);
    train_col*=.24+.76*strip;
    train_col+=bulb*line_aa((train.y-3.85)/21.,.004)*.306;
    c=mix(c,train_col,near*body);
    if(train.x> -78.){
        vec2 shop=vec2(train.x/4.14,train.y/4.57);
        float lights=smoothstep(.047,.054,edge(shop.x))*smoothstep(.083,.097,edge(shop.y));
        float shelf=line_aa(shop.y*9.,.077);
        float post=line_aa(shop.x*4.,.033);
        float tile=hash21(floor(shop));
        float items=hash21(floor(shop*vec2(18.,11.)));
        vec3 shopfront=steel*.316+bulb*lights*(.107+.127*tile+.127*items);
        shopfront*=1.-.33*post-.36*shelf;
        shopfront+=bulb*line_aa((train.y-3.98)/4.57,.013)*lights;
        shopfront+=vec3(.087,.055,.024)*line_aa(train.x*.44,.014);
        c=mix(c,shopfront,1.-smoothstep(7.7,8.,train.y));
    }
    c=mix(c,mist*.307,smoothstep(.94,1.14,2.-train.y));
    float frame=edge((hanging.x+62.)/14.375);
    float board=(1.-smoothstep(.117,.122,frame))*(1.-smoothstep(.383,.43,abs(hanging.y-4.942)));
    vec2 letters=vec2(-sign(ray.z)*(fract((hanging.x+62.)/14.375+.5)-.5)*4.66+.5,
        .5-(hanging.y-4.942)*1.942);
    vec3 enamel=texture(signs,mix(station_name.xy,station_name.zw,clamp(letters,vec2(.0),vec2(1.)))).rgb;
    float margin=smoothstep(.003,.019,min(letters.x,1.-letters.x))*smoothstep(.022,.086,min(letters.y,1.-letters.y));
    c=mix(c,mix(vec3(.011,.026,.072),enamel*.864,margin),board);
    c=mix(c,steel*.43,(1.-smoothstep(.005,.009,frame))*(1.-smoothstep(3.76,3.8,abs(hanging.y-9.16))));
    float tube=1.-smoothstep(.049,.098,abs(hanging.y-6.64));
    c+=bulb*tube*smoothstep(.031,.045,edge(hanging.x/5.38));
    vec2 near_pillar=p.xy+shift*2.46;
    float support_gap=edge((near_pillar.x+58.)/14.375);
    float sash=1.-smoothstep(.022,.026,support_gap);
    float crossing=1.-smoothstep(.069,.135,abs(near_pillar.y-9.83-support_gap*13.9));
    float rail=1.-smoothstep(.109,.143,abs(near_pillar.y-12.72));
    c=mix(c,steel*.48,clamp(sash+rail+crossing,.0,1.));
    c+=vec3(.088,.103,.119)*line_aa((near_pillar.x+58.217)/14.375,.002);
    return mix(c,mist,.087+.46*(1.-smoothstep(.08,.83,abs(ray.z))));
}
void fragment(){
    vec3 ray=normalize(p-eye);
    int kind=int(finish.z+.5);
    float day=sky.x;
    float warm=sunset();
    float glow=lamp_level();
    vec3 steel=vec3(.048,.069,.083)*(.6+day*.69);
    vec3 out_light;
    if(kind==13){
        out_light=neighbour(ray);
    }else{
        bool gable=kind==12;
        vec2 m=gable?p.zy:vec2(UV.x,UV.y*1.51);
        vec2 uv=gable?vec2(m.x/1.28,m.y/1.736):vec2((p.x+58.)/1.4375,UV.y*2.);
        vec4 dirt=texture(patina,m*vec2(.13,.062));
        vec4 haze=texture(patina,m*vec2(.207,.32));
        float tile=hash21(floor(uv));
        float grime=smoothstep(.298,.982,dirt.a*.77+haze.b*.41);
        float joint=max(line_aa(uv.x,.017),line_aa(uv.y,.018));
        float metal=max(line_aa((p.x+58.)/7.1875,.014),line_aa(uv.y*.5,.027));
        float orange=pow(max(.0,dot(ray,sun)),7.);
        float hot=pow(max(.0,dot(ray,sun)),61.);
        if(kind==10){
            float standing=line_aa(uv.x*3.,.068);
            float band=line_aa(uv.y*.25,.022);
            vec3 c=sky_color()*.241+vec3(.048,.035,.025)*(.7+glow*.52);
            c*=1.11-.31*standing-.26*band+.17*(dirt.b-.5)-.28*grime;
            c+=vec3(.09,.049,.021)*pow(max(.0,1.-abs(ray.z)),4.);
            out_light=c;
        }else{
            float skyward=smoothstep(.046,.621,ray.y);
            vec3 high=mix(vec3(.984,1.314,1.691),vec3(.398,.792,1.326),skyward);
            high=mix(high,vec3(1.034,1.124,1.199),sky.w*.767);
            high*=mix(.91,1.7,day);
            vec3 late=mix(vec3(1.551,.592,.196),vec3(.156,.309,.65),skyward);
            high=mix(high,late,warm*.886);
            vec3 low=mix(vec3(.088,.143,.216),vec3(.018,.056,.132),skyward);
            vec3 skybox=mix(low,high,day);
            float wet=sky.y*(.173+.827*smoothstep(.287,.951,haze.a));
            float cloud=texture(patina,ray.xz*1.413+ray.y*vec2(.79,.352)).a;
            skybox+=vec3(1.,.896,.745)*(.56*cloud+.37*sky.w)*day;
            skybox+=sun_color()*(2.18*orange+5.88*hot)*day*(1.-sky.w);
            skybox+=vec3(.233,.133,.066)*glow*(.41+.38*grime);
            skybox*=.769+.181*tile-.188*wet-.201*grime;
            skybox*=1.-.145*(1.-smoothstep(.018,.226,min(edge(uv.x),edge(uv.y))));
            float bar=clamp(joint*.87+(gable?.0:metal*.97),.0,.994);
            out_light=mix(skybox,steel,bar);
        }
    }
    ALBEDO=max(vec3(.002),out_light);
}
