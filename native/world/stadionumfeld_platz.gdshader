shader_type spatial;
render_mode cull_disabled;
// The same scans used in the city, with joints, curbs, drainage channels
// and contrasting courses laid out along each gate's own turning axis.
uniform sampler2D stone : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D pores : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D patina : source_color,filter_linear_mipmap,repeat_enable;
uniform float wet;
uniform float flood;
uniform bool main_gate;
float hash(vec2 p){
    vec3 n=fract(p.xyx*vec3(.103,.109,.137));
    n+=dot(n,n.yzx+36.83);
    return fract((n.x+n.y)*n.z);
}
float strip(float x,float width,float aa){
    return (1.-smoothstep(width-aa,width+aa,abs(x)))*min(1.,width/aa);
}
void fragment(){
    vec2 p=UV;
    vec2 tick=abs(dFdx(p))+abs(dFdy(p))+.0001;
    float aa=.43*max(tick.x,tick.y)+.001;
    float near=1.-smoothstep(.032,.16,aa);
    float distance_aisle=abs(p.x)-4.5;
    float edging=strip(distance_aisle,.375,aa);
    float kerb=strip(distance_aisle-.54,.155,aa);
    float groove=strip(distance_aisle,.101,aa);
    float drain=strip(distance_aisle,.065,aa);
    float course=strip(distance_aisle+.347,.028,aa);
    vec2 ring=p-vec2(0.,17.71);
    float circle=main_gate?length(ring):100.;
    float granite=strip(circle-2.962,.302,aa);
    float accent=strip(circle-3.288,.018,aa);
    float outer=step(.51,distance_aisle);
    vec2 format=mix(vec2(.745,.42),vec2(.34,.211),outer);
    vec2 sample_pos=p;
    if(abs(distance_aisle)<.38){
        sample_pos=p.yx;format=vec2(.376,.1875);
    }
    vec2 cell=sample_pos/format;
    cell.x+=.5*mod(floor(cell.y),2.);
    vec2 id=floor(cell);
    vec2 f=fract(cell)-.5;
    float seed=hash(id),key=hash(id-11.73);
    vec2 tile=(floor(vec2(seed,key)*6.)+.5+.863*f)/6.;
    vec2 dx=.144*dFdx(p)/format,dy=.144*dFdy(p)/format;
    vec3 surface=textureGrad(stone,tile,dx,dy).rgb;
    vec3 normal=textureGrad(pores,tile,dx,dy).rgb;
    vec3 dirt=texture(patina,p*.093).rgb;
    float stain=smoothstep(.13,.5,dirt.g);
    vec2 edge=(.5-abs(f))*format;
    float joint=min(edge.x,edge.y);
    float seam=strip(joint,.004+.0015*seed,aa);
    float bevel=strip(joint,.011,aa);
    float moisture=smoothstep(.16,.71,stain+.18*seed+.21*normal.g);
    float salt=smoothstep(.17,.61,surface.g);
    float familiar=mix(.76,1.26,key)+.24*step(.962,seed);
    vec3 c=surface*mix(vec3(.81,.88,.99),vec3(1.03,.96,.859),seed)*familiar;
    c*=mix(1.,.69,outer)*(.72+.17*salt+.21*stain);
    c=mix(c,c*vec3(.28,.306,.358),max(edging,granite));
    c=mix(c,c*vec3(1.44,1.41,1.36),kerb);
    c=mix(c,vec3(.3,.067,.039),course);
    c=mix(c,vec3(.457,.224,.056),accent);
    c*=1.-.52*seam-.162*bevel;
    // Cast-iron grates with narrow steel rims and wider fasteners every metre.
    float slots=strip((fract(p.y/.051)-.5)*.051,.012,tick.y*.44);
    float post=strip(fract(p.y)-.5,.022,tick.y*.44);
    float vent=drain*(.24+.72*slots)*(1.-post);
    c=mix(c,vec3(.104,.113,.121)*(1.-.93*vent),groove);
    float puddle=wet*smoothstep(.064,.93,moisture+.18*key-.19*bevel);
    float polish=1.-smoothstep(.16,.97,abs(abs(p.x)-2.34));
    c*=1.-.31*puddle-.07*polish;
    float tilt=(.66+.26*near)*(1.-.57*puddle)*(1.-groove);
    vec2 gradient=(normal.rg-.5)*vec2(1.39,-1.39)*tilt;
    gradient+=sign(f)*vec2(edge.x<edge.y?1.:0.,edge.x<edge.y?0.:1.)*.23*(bevel-seam)*near;
    vec3 vx=dFdx(VERTEX),vy=dFdy(VERTEX);
    vec2 sx=dFdx(p),sy=dFdy(p);
    vec3 tx=cross(vy,NORMAL),ty=cross(NORMAL,vx);
    vec3 axis=tx*sx.x+ty*sy.x,other=tx*sx.y+ty*sy.y;
    float fix=inversesqrt(max(1.e-19,max(dot(axis,axis),dot(other,other))));
    NORMAL=normalize(NORMAL+(axis*gradient.x+other*gradient.y)*fix);
    ALBEDO=c;
    AO=1.-.55*seam-.38*vent;
    METALLIC=groove*.739+accent*.39;
    ROUGHNESS=clamp(.65+.16*seed-.14*polish+.109*bevel-.216*groove-.44*puddle,.115,.96);
    float side=abs(p.x)-12.648;
    vec2 delta=vec2(side,p.y-(p.x>.0?7.:8.));
    float wash=1./(1.+.068*dot(delta,delta));
    EMISSION=c*flood*(vec3(.063,.086,.129)+vec3(.536,.236,.062)*wash);
}
