// The first 1024 px are sixteen RGBA inserts, the bottom 512 px hold
// printed matter for the pavilions. One trilinear tap, no alpha surfaces.
uniform sampler2D furnishings : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_furnishings = false;

// A projected track and recessed luminaires are fixed to the ceiling,
// spanning neighbouring panes. Keep the recessed line visible along an
// entire shop even though each pane reflects a different part of the sky.
vec3 showroom_ceiling(vec3 light,vec2 p,vec3 ray,float tenant,float night,float aa,float distance_m) {
    float depth=(p.y+.104)*ray.z/max(.018,-ray.y);
    float weight=(1.-smoothstep(4.27,5.63,depth))*(1.-smoothstep(48.,89.,distance_m));
    if(weight<.002)return light;
    float u=dot(world_p,right_axis(wall_n))+ray.x*depth/max(.034,ray.z);
    float lateral=abs(fract(u*.657+.5)-.5)*1.522;
    float strips=abs(fract((depth-.641)*.552+.5)-.5)*1.812;
    float edge=max(.006,aa*(1.+depth*.38));
    float rail=1.-smoothstep(.015-edge,.037+edge,strips);
    float fixture=1.-smoothstep(.047-edge,.092+edge,length(vec2(lateral,strips)));
    float halo=1.-smoothstep(.044,.54,length(vec2(lateral,strips)));
    // Choose colour temperature once per lintel, never across a single pane.
    float bank=key21(vec2(house.y,floor((world_p.y+p.y)*.23)));
    vec3 temp=mix(vec3(1.,.612,.297),vec3(.868,.894,1.),bank);
    float on=.39+.61*smoothstep(.094,.347,tenant);
    float intensity=(.091+halo*.129+fixture*1.59)*(1.-.6*rail+.48*fixture);
    vec3 ceiling=temp*(.273+.87*night)*on*intensity;
    return mix(light,ceiling+light*.43,weight);
}

vec3 front_room(vec3 room,vec2 p,vec2 size,vec2 slope,float tenant,float arrangement,
        bool office,float lit,float distance_m,float aa) {
    // At steep angles the near jamb hides the end of the sill. The blind
    // and curtain planes (7 and 16 cm) are in front of this one.
    vec2 st=(p+slope*min(.29,.19*size.x))/size;
    float lod=clamp(log2(max(1.,aa*535./min(size.x,size.y))),.0,4.);
    float layout_id=arrangement*(office?4.:12.);
    float choice=(office?12.:0.)+floor(layout_id);
    // Keep objects on the sill while varying their height and handedness
    // independently of the shared curtain colour in the next room.
    float offset=fract(layout_id);
    if(offset>.5)st.x=1.-st.x;
    st.x=(st.x-.5)*(.85+.15*tenant)+.5+.09*(offset-.5);
    st.y=1.-(1.-st.y)*(.86+.22*fract(offset*3.));
    float edge=min(min(st.x,1.-st.x),min(st.y,1.-st.y));
    float weight=(1.-smoothstep(54.,94.,distance_m))*smoothstep(-.004,.021,edge);
    float guard=exp2(ceil(lod))/256.;
    vec2 tile=vec2(mod(choice,4.),floor(choice*.25));
    vec4 insert=textureLod(furnishings,(tile+clamp(st,vec2(guard),vec2(1.-guard)))/vec2(4.,6.),lod);
    // Warm shades light up only in occupied rooms. Retain the silhouette
    // of a plant against a bright kitchen while the sun is still up.
    float bulb=smoothstep(.71,.97,insert.r)*smoothstep(.42,.72,insert.g);
    vec3 surface=insert.rgb*(.62+.26*tenant+bulb*(lit*1.52-.31));
    return mix(room,surface,insert.a*weight);
}

// Roll-out exterior sunshades on commercial elevations. Narrow guide rails
// and a weighted hem remain visible below the last aluminium lamella.
void office_shade(vec2 p,vec2 size,vec2 id,float tenant,float amount,float aa,
        inout vec3 backing,inout float mask) {
    float state=tenant*.68+key21(id+vec2(.3,5.1))*.32;
    if(state<.56)return;
    float distance_y=p.y-size.y*min(.978,.04+(state-.56)*2.42);
    float slat=abs(fract(distance_y/.078+.5)-.5);
    float roll=1.-smoothstep(.008,.028,aa);
    float gradient=.84+roll*(.33*slat-.22*(1.-smoothstep(.0,.13,slat)));
    float lip=1.-smoothstep(.008-aa,.023+aa,abs(distance_y+.021));
    float edge=min(p.x,size.x-p.x);
    float rail=1.-smoothstep(.015-aa,.03+aa,edge);
    vec3 enamel=mix(vec3(.253,.287,.298),vec3(.547,.497,.381),key21(vec2(house.y,8.52)));
    vec3 paint=enamel*gradient*(1.-lip*.52)*(1.-rail*.71);
    float lower=(1.-smoothstep(-aa,aa,distance_y))*amount;
    backing=mix(backing,paint,lower);
    mask*=1.-lower;
}

// Much of the southern survey uses one generic, two-bay half-timber tile
// on flat-roofed housing. Keep its exact openings and existing 3D surrounds.
// Plaster fields, rendered bands and the sandstone base follow those bays.
vec3 rendered_bay(vec2 p,vec2 size,float bay,float level,float seed,float aa,
        bool villa,vec3 photo) {
    float paint=key21(vec2(seed,1.62));
    float group=mod(bay+mod(seed,3.),5.);
    float side=abs(p.x-size.x*.5);
    float strip=1.-smoothstep(.79*size.x-aa,.79*size.x+aa,side);
    float base=1.-smoothstep(.985,1.015,level);
    float joint=1.-smoothstep(.008,.027+aa,abs(fract(level+.5)-.5)*3.3);
    vec3 trim=mix(vec3(.63,.403,.296),vec3(.472,.57,.584),paint);
    if(villa) {
        vec3 lime=mix(vec3(.725,.602,.43),vec3(.696,.686,.602),paint);
        vec3 sandstone=mix(vec3(.415,.246,.176),vec3(.417,.388,.318),paint);
        vec2 d=min(p,size-p);
        float surround=smoothstep(-.175-aa,-.153+aa,min(d.x,d.y));
        float bottom=p.y-size.y;
        float sill=1.-smoothstep(.046-aa,.073+aa,abs(bottom-.078));
        float hood=1.-smoothstep(.075-aa,.113+aa,abs(p.y+.091));
        float cornice=(.289*hood-.266*sill)*strip;
        float rebate=1.-smoothstep(.012,.06+aa,abs(side-size.x*.76));
        vec3 col=mix(lime,trim,(group==1.||group==2.)?.59*strip:.0);
        col=mix(col,sandstone,.76*base);
        col=mix(col,sandstone*(1.12+.32*base),surround);
        return col*(1.+cornice-.29*joint-.105*rebate);
    }
    // Postwar flats have a continuous painted stair bay, with a different
    // finish below the first belt course. Use the actual photograph for
    // shadows, roughcast and all individual window surrounds.
    float accent=group==1.?strip:0.;
    vec3 glaze=mix(vec3(.814,.489,.38),vec3(.476,.709,.844),paint);
    return photo*mix(vec3(1.),glaze,accent*.78)*(1.-.21*base-.232*joint);
}
