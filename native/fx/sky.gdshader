shader_type sky;

// The direct view follows the physics clock. The cubemap is refreshed only
// when Weather changes its uniforms, and uses that same instant and wind.
global uniform vec4 ffm_wolken;
uniform sampler2D wind : filter_linear_mipmap,repeat_enable;
uniform vec3 sunlight;
uniform float daylight;
uniform float twilight;
uniform float clouds;

const vec3 MOON = vec3(.35,.68,-.52);

float square(float x){
    return x*x;
}

// The pole over Frankfurt. Sparse bright points survive the city glow.
// A polar chart keeps stars continuous over the zenith. Their
// energy falls with pixel footprint in wide views.
float stars(vec3 d, float clock, float pixel){
    vec3 pole = vec3(0.,.767,-.6416);
    vec2 p = vec2(d.x,dot(d.yz,vec2(.6416,.767))) / (1. + .51*dot(pole,d));
    float a = -TAU*clock;
    p = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p*24.;
    vec3 seed=fract(floor(p).xyx*vec3(.1031,.1030,.0973));
    seed+=dot(seed,seed.yzx+33.33);
    vec3 h=fract((seed.xxy+seed.yzz)*seed.zyx);
    vec2 delta=fract(p)-(.18+.64*h.xy);
    float r2=.00018+square(pixel*15.);
    float flux=smoothstep(.954,1.,h.z);
    return flux*flux*exp(-dot(delta,delta)/r2)*(.00012/r2);
}

// A high crossing, well above the Main valley. Project a straight
// flight in the plane of the ice crystals (~200 m/s at 10 km). The wake
// widens, shears and goes transparent with age, below the solar terminator
// or behind clouds. Each leg starts and ends completely out of sight.
float vapour(vec3 d,float clock,float pixel,float curl){
    float route=48.*clock+.78;
    float leg=floor(route);
    float u=fract(route);
    float heading=.18+.49*sin(leg*(TAU/8.));
    vec2 axis=-vec2(cos(heading),sin(heading));
    vec2 across=vec2(axis.y,-axis.x);
    float along=(u-.5)*7.25*d.y-dot(d.xz,axis);
    float age=max(0.,along)/max(.1,d.y);
    float lane=2.12*cos((leg-3.)*(TAU/12.));
    float crosswind=dot(d.xz,across)-d.y*(lane+age*(.011+.012*curl));
    // Away from the narrow trail both Gaussian terms are negligible.
    if(abs(crosswind)>.09 || along<-.03){
        return 0.;
    }
    float width=d.y*(.00068+age*.007);
    float radius=sqrt(square(width)+square(pixel*.52));
    float trail=exp(-square((abs(crosswind)-d.y*.00124)/radius))*width/radius;
    trail*=smoothstep(.012,.036,age)*exp(-age*1.63);
    float glint=exp(-(square(along)+square(crosswind))/(.0000014+square(pixel*.65)));
    float fade=smoothstep(.04,.18,u)*(1.-smoothstep(.84,.966,u));
    return (glint+.83*trail)*fade*smoothstep(.16,.33,d.y);
}

void sky(){
    vec3 d=EYEDIR;
    vec3 s=AT_CUBEMAP_PASS ? sunlight : ffm_wolken.xyz;
    vec3 m=normalize(MOON);
    float clock=ffm_wolken.w;
    float day=AT_CUBEMAP_PASS ? daylight : smoothstep(-.27059,.09585,s.y);
    float warm=AT_CUBEMAP_PASS ? twilight : 1.-smoothstep(.08888,.44216,s.y);
    float moon=1.-smoothstep(-.2377,-.04998,s.y);
    float weather=smoothstep(.10,.94,clouds);
    float h=max(0.,d.y);
    float mu=dot(d,s);
    float face=max(0.,mu);
    float forward=square(square(face));
    float thin=exp(-h*7.7);
    float solar=smoothstep(-.025,.046,s.y);
    float blue=1.-smoothstep(-.148,.069,s.y);
    float pixel=length(dFdy(d));
    float aa=clamp(pixel*.68,.00008,.0025);

    // Air above the Main. The last warm light stays under the high cloud
    // sheet while the shadow of the earth rises on the opposite horizon.
    float falloff=exp(-h*4.65);
    float forward_air=forward*(.145+.46*forward+.395*forward*forward*forward);
    vec3 clear_day=vec3(.072,.289,.853)+falloff*vec3(.607,.56,.303);
    clear_day+=vec3(.133,.158,.176)*square(face);
    vec3 upper=mix(vec3(.085,.277,.681),vec3(.031,.122,.377),blue);
    vec3 east_glow=vec3(.69,.369,.292)*exp(-square((h-.127+.31*s.y)*9.));
    vec3 dusk=upper+vec3(.261,.337,.446)*falloff;
    dusk+=east_glow*max(0.,-mu)*.306*(1.-solar);
    // Aerosol scattering is strongest below the sun and through the
    // longer path to the valley. Keep the far hemisphere cool.
    float belt=exp(-h*(5.9+blue*3.7));
    float path=belt*(.04+.96*forward_air);
    vec3 fire=mix(vec3(2.84,1.13,.263),vec3(4.04,1.08,.264),blue);
    dusk*=1.-path*vec3(.08,.51,.934);
    dusk+=fire*path;
    dusk+=vec3(.139,.052,.025)*forward_air*exp(-square((h-.16)*8.));
    vec3 sky_air=mix(clear_day,dusk,warm);
    float backscatter=moon>0. ? pow(max(0.,dot(d,m)),18.) : 0.;
    // More urban sky glow over the southwest, less towards the Taunus.
    float city=.67+.33*max(0.,dot(d.xz,vec2(-.65,.76)));
    vec3 spill=city*vec3(.049,.026,.014)*exp(-h*4.95);
    vec3 night=vec3(.0023,.005,.016)+vec3(.004,.008,.015)*falloff+spill;
    night+=vec3(.007,.012,.026)*backscatter*moon;
    vec3 c=mix(night,sky_air,day);
    vec3 grey=mix(night,vec3(.68,.785,.952),day);
    c=mix(c,grey,weather*.91);

    // Two cloud decks at different apparent distances. The curved
    // projection bounds the footprint near eye level, even in the scope.
    // Tile displacement is integral over 24 hours, also at midnight.
    // The opening scene at 20:31 is the phase origin. Increasing UV
    // moves the cloud field downwind, towards negative X and Z as in
    // baum_wind.gdshaderinc. The higher sheet drifts more slowly.
    float t=clock-.855;
    vec2 layer=d.xz*(.214/(h+sqrt(h*h+.080)));
    vec2 uv=layer+vec2(.18,.28)+vec2(3.,1.)*t;
    vec2 high=d.xz*(.264/(h+sqrt(h*h+.155)))+vec2(.48,.65)+vec2(2.,1.)*t;
    vec4 ice=texture(wind,high);
    vec4 body=texture(wind,uv);
    vec4 edge=texture(wind,uv*4.+vec2(.14+t,.328));
    vec4 flakes=texture(wind,uv*13.+vec2(.21-t,.62+t));
    // Project a second, narrower cross-section above the condensation
    // level. The upper lobes rise away from the darker, flatter base.
    vec4 crest=texture(wind,uv+layer*.057);
    float crown=smoothstep(-.048,.084,crest.r-.044-body.r);
    vec2 slopes=mix(body.gb,crest.gb,crown)-.5+(edge.gb-.5)*.24;
    float detail=(edge.r-.412)*.216+(flakes.r-.412)*.114;
    float shape=max(body.r,crest.r-.044)+detail;
    vec2 key=mix(s.xz,m.xz,moon);
    float reach=texture(wind,uv+key*.014).r;
    float base=.577-.401*clouds;
    float depth=shape-base;
    float opacity=mix(smoothstep(-.059,.086,depth),smoothstep(-.21,.145,depth),weather);
    float streak=smoothstep(.49,.85,ice.a+detail)*(.207+.118*warm);
    float bank=smoothstep(.0,.112,d.y);
    float low=opacity*bank;
    float cirrus=streak*bank;

    // Lunar light, with the same axis as the directional light at night.
    if(moon>.0){
        float dist=length(d-m);
        c+=vec3(.085,.108,.142)*moon*exp(-dist*16.);
        if(!AT_CUBEMAP_PASS){
            float disc=1.-smoothstep(.0046-aa,.0046+aa,dist);
            c+=moon*vec3(1.,.945,.799)*disc*2.7;
            c+=vec3(.41,.45,.51)*stars(d,clock,pixel)*moon*smoothstep(.12,.48,h);
        }
    }

    // The thin high sheet keeps colour longer than the lower rain deck.
    float sun_side=.18+.82*forward;
    float high_light=smoothstep(-.203,-.025,s.y);
    float low_light=smoothstep(-.218+.095*smoothstep(.0,.44,h),.019,s.y);
    vec3 warm_high=mix(vec3(2.35,.49,.204),vec3(1.72,.922,.536),solar);
    vec3 ice_day=mix(vec3(1.19,1.32,1.53),upper*1.35+warm_high*sun_side*high_light,warm);
    if(s.y>-.117 && weather<1. && d.y>.16){
        float wake=vapour(d,clock,pixel,edge.g-.5)*smoothstep(-.117,-.033,s.y);
        vec3 ice_lit=mix(vec3(1.47,1.56,1.78),warm_high,warm);
        c=mix(c,ice_lit,wake*(1.-weather)*day);
    }
    c=mix(c,mix(night*1.19+spill,ice_day,day),cirrus*(1.-weather));
    // Flattened banks on the other side of the valley. A shallower
    // deck intercepts the low light and leaves openings in the haze.
    if(d.y>0. && d.y<.255 && weather<1.){
        vec4 far_bank=texture(wind,d.xz*(.126/(h+.105))+vec2(.667,.15)+vec2(4.,1.)*t);
        float distant=smoothstep(.34,.651,far_bank.r+.16*(far_bank.a-.5));
        float band=smoothstep(.0,.048,h)*(1.-smoothstep(.067,.255,h));
        float gap=.5+far_bank.g-.5*far_bank.r;
        vec3 cloud_far=mix(vec3(.64,.768,.935),upper+vec3(.153,.123,.113)
                +forward_air*gap*mix(vec3(1.34,.512,.138),vec3(.6,.11,.031),blue),warm);
        c=mix(c,mix(night+spill*.59,cloud_far,day),distant*band*(.37+.42*warm)*(1.-weather));
    }

    // Relight the multi-scale cloud relief. A sample up-sun separates
    // self-shadowed interiors from the illuminated lip of each bank.
    float lean=dot(slopes,key);
    float rim=1.-smoothstep(-.027,.149,depth);
    float slope=clamp(.248+lean*.675+rim*.246+(shape-reach)*.71+crown*.368+detail*.88,.0,1.);
    float lit=slope*(1.-smoothstep(.086,.355,depth)*.63);
    vec3 underside=vec3(.387,.484,.676)-vec3(.198,.202,.149)*smoothstep(.0,.27,depth);
    float lining=exp(-square((depth-.012)*22.))*(.15+.85*forward);
    vec3 water_day=underside+lit*vec3(1.16,1.18,1.31)+lining*vec3(.585,.558,.463);
    vec3 copper=mix(vec3(3.14,.718,.184),vec3(2.41,1.25,.601),solar);
    vec3 shadow=mix(vec3(.238,.282,.421),vec3(.104,.145,.278),blue);
    vec3 water_dusk=shadow*(.71+.46*lit)+(lit+.34*lining)*copper*low_light*(.251+.749*forward);
    water_dusk+=forward*vec3(.19,.058,.027)*belt;
    vec3 cloud_lit=mix(water_day,water_dusk,warm);
    vec3 storm=vec3(.51,.589,.713)*(.294+1.08*(1.-shape)+.44*(.5-ice.r));
    cloud_lit=mix(cloud_lit,storm,weather);
    vec3 cloud_dark=vec3(.009,.013,.024)+spill*.81+
        vec3(.021,.012,.008)*city*(.48+weather)+backscatter*vec3(.016,.022,.03)*moon;
    cloud_dark*=.74+.53*lit;
    vec3 cloud=mix(cloud_dark,cloud_lit,day);
    c=mix(c,cloud,low);
    c=mix(c,mix(night,sky_air,day),thin*.59*(1.-weather));
    c*=1.-.33*clouds;

    // The only solar disc sits on Weather's true solar axis. Keep the
    // unresolved core out of the cubemap as before, retaining its halo.
    vec3 sun=mix(vec3(1.,.912,.756),vec3(1.,.552,.171),warm);
    float solar_dist=length(d-s);
    // Soft shafts in suspended water. Look towards the cloud upstream
    // of the ray. Suppress the singularity at the centre of the disc.
    if(warm>.0 && s.y>-.073 && face>.62 && weather<1.){
        vec3 tangent=(d-mu*s)/max(.036,solar_dist);
        vec2 light_uv=s.xz*.522+vec2(.18,.28)+vec2(3.,1.)*t;
        vec2 offset=(tangent.xz-s.xz*tangent.y)*.083;
        float screen=textureLod(wind,light_uv+offset,2.7).r;
        float shafts=(.62-smoothstep(base-.155,base+.132,screen));
        float haze=warm*(1.-weather)*forward_air*smoothstep(-.073,.047,s.y)*smoothstep(.62,.85,face);
        c+=sun*shafts*haze*day*.21*smoothstep(.013,.126,solar_dist);
    }
    float glow=.123*forward+1.06*pow(face,55.)+4.14*exp(-445.*square(solar_dist))*solar;
    float transmission=1.-low*(.45+.49*solar);
    glow*=transmission;
    if(!AT_CUBEMAP_PASS){
        float disc=1.-smoothstep(.00465-aa,.00465+aa,solar_dist);
        glow+=22.6*disc*smoothstep(-.0009,.0009,d.y)*transmission;
    }
    c+=sun*glow*day*square(1.-clouds);
    if(d.y<0.){
        c=mix(c,mix(vec3(.005,.007,.01),vec3(.112,.097,.086),day),smoothstep(.0,.13,-d.y));
    }
    COLOR=clamp(c,vec3(0.),vec3(26.));
}
