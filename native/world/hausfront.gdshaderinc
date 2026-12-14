// Street-side finishes for surveyed walls. Distances are in metres, with
// p.y measured DOWN from the head of the actual opening in fenster.lut.
bool period_house(int layer) {
    return layer==0||layer==1||layer==9||layer==13;
}

// The original survey of the flats includes images of complete balconies
// with satellite dishes, laundry, and awnings across the glass. The actual
// slab positions and railings differ from the photograph. Rebuild the
// rendered backing, leaving the foreground to the solid balcony models.
vec3 balcony_wall(vec2 p,vec2 size,float bay,float level,float seed,
        bool modern,float aa) {
    float dye=key21(vec2(seed,52.4));
    float reveal=min(p.x,size.x-p.x);
    float column=mod(bay+seed,modern?4.:2.);
    vec3 lime=mix(vec3(.609,.576,.511),vec3(.714,.697,.636),dye);
    vec3 paint=dye<.21?vec3(.172,.25,.242):dye<.39?vec3(.231,.293,.339):
        dye<.6?vec3(.516,.304,.19):dye<.81?vec3(.501,.206,.127):vec3(.465,.393,.302);
    float jamb=modern?.164:.278;
    float strip=smoothstep(-jamb-aa,-jamb+aa,reveal);
    vec3 c=mix(lime,paint,strip*(column<.5?.96:modern?.04:.146));
    float joint=1.-smoothstep(.0,.018+aa,abs(reveal+jamb));
    float belt=abs(fract(level+.5)-.5)*3.2;
    float seam=1.-smoothstep(.006,.026+aa,belt);
    float slab=1.-smoothstep(.024,.121+aa,belt);
    float drip=smoothstep(-.01,.07,p.y-size.y)*(1.-smoothstep(.071,.52,p.y-size.y));
    return c*(1.-.13*joint-.15*seam-.071*slab-.31*strip*drip);
}

// Raised sashes and the returns of their glazing beads. Filter the steel
// muntins by coverage before they shrink to a pixel in a sidelong view.
void sash_grid(vec2 p,vec2 size,int layer,float aa,float amount,
        inout vec3 backing,inout float mask) {
    bool industrial=layer==3;
    bool pair=layer==14;
    float count=industrial?6.:pair?2.:layer==5?3.:size.x>1.46?2.:1.;
    vec2 grid=vec2(count,industrial?5.:pair?2.:1.);
    vec2 step_m=size/grid;
    vec2 bar=abs(fract(p/step_m+.5)-.5)*step_m;
    float rail=min(bar.x,bar.y);
    float half_width=industrial?.012:.031;
    float central=min(abs(p.x-.5*size.x),abs(p.y-size.y*(industrial?.397:.445)));
    if(industrial)rail=min(rail,central-.019);
    float fill=smoothstep(-aa,aa,half_width-rail);
    if(industrial)fill*=1.-smoothstep(.024,.071,aa);
    float seal=smoothstep(half_width-.01-aa,half_width-.006+aa,rail);
    vec3 paint=industrial?vec3(.037,.045,.047):
        mix(vec3(.053,.056,.055),vec3(.126,.096,.073),key21(vec2(house.y,7.2)));
    vec3 metal=mix(paint,vec3(.009,.014,.017),seal);
    vec3 base=mix(vec3(.085,.126,.159),metal,fill);
    mask=mix(mask,1.-fill,amount);
    backing=mix(backing,base,amount);
}

// On some bays the fanlight (old houses) or one tilt-and-turn casement
// (flats) leans inward. Intersect the actual hinged rectangle, leaving
// the wedge of open air above and beside it free of glass reflections.
// Return the gap coverage and the upward tilt of the glazing normal.
vec2 opened_sash(vec2 p,vec2 size,vec2 slope,vec2 id,int layer,bool period,
        float aa,float amount,inout vec3 backing,inout float mask) {
    float chance=key21(id+vec2(8.13,71.231));
    if(chance<.718||amount<.001||mask<.007)return vec2(.0);
    if(!period&&key21(id+vec2(27.5,73.2))>.57)return vec2(.0);
    float count=period?1.:layer==2?3.:2.;
    float width=size.x/count;
    float x0=width*min(count-1.,floor((chance-.718)*3.54*count));
    float h=period?.292*size.y:size.y;
    float inside=nearest_edge(p-vec2(x0,.0),vec2(width,h));
    if(inside<.0||width<.32||h<.29)return vec2(.0);
    float angle=min(.412,(.131+.049*fract(chance*62.))/h);
    float z=(h-p.y)*angle/max(.042,1.+slope.y*angle);
    vec2 leaf=p-vec2(x0,.0)+slope*z;
    float edge=nearest_edge(leaf,vec2(width,h));
    float lip=(1.-smoothstep(.013-aa,.043+aa,abs(edge-.042)))*smoothstep(.014,.064,inside);
    vec3 paint=layer==11?vec3(.09,.101,.109):vec3(.485,.462,.421);
    backing=mix(backing,paint*(.48+.52*smoothstep(.02,.045,edge)),amount*lip);
    mask*=1.-amount*lip;
    float closed=smoothstep(-aa,aa,edge);
    return amount*vec2(1.-closed,angle*closed);
}

// A projected shadow from a distinct overhanging sill, with separate
// contact and solar terms. Neither sample depends on the camera direction.
float ledge_shadow(vec2 front,vec2 size,float x_axis,float facing,float depth,float aa) {
    float y=front.y-size.y;
    float t=y/max(.12,street_sun.y);
    float x=abs(front.x+t*x_axis-.5*size.x)-.57*size.x;
    float edge=max(x,t*max(.0,facing)-depth);
    float lit=smoothstep(.04,.31,facing)*smoothstep(.24,2.1,street_sun.w);
    return lit*smoothstep(.0,.087+aa,y)*(1.-smoothstep(-aa,.085+aa,edge));
}

// Rain has exposed coarser aggregate on some elevations. Re-use the
// independent large-scale stain and flaking scans so a repaired patch
// never repeats once per window or follows the same tile as the joints.
void weathered_render(vec2 trace,float old,float age,float scoured,float wear,float wet,
        vec3 across,vec3 up,inout vec3 col,inout float rough,inout vec3 slope) {
    float exposed=smoothstep(.38,.827,old+.39*trace.r-.18)*smoothstep(.72,1.19,age);
    float erosion=trace.g+.32*trace.r+.16*scoured;
    float shell=smoothstep(.542,.79,erosion)*exposed*wear;
    float powder=(1.-smoothstep(.02,.149,abs(erosion-.522)))*exposed*wear;
    vec3 mortar=vec3(.175,.145,.116)*(.94+.26*old);
    col=mix(col,mortar,.53*shell);
    col+=powder*vec3(.047,.04,.027)*(1.-wet);
    rough+=.115*shell-.17*wet*powder;
    slope+=((trace.r-.41)*across+(trace.g-.42)*up)*(.48*shell+.17*powder);
}
