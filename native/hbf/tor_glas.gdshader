shader_type spatial;
render_mode cull_disabled,depth_draw_never,shadows_disabled,specular_schlick_ggx;
#include "res://hbf/tor.gdshaderinc"
#include "res://hbf/tor_reflex.gdshaderinc"

void fragment() {
    vec3 n=FRONT_FACING?world_n:-world_n;
    vec3 eye=normalize(CAMERA_POSITION_WORLD-world_p);
    vec3 tangent=mat3(MODEL_MATRIX)[2];
    float night=1.-smoothstep(.059,.83,climate.x);
    float distance_m=length(VERTEX);
    float moving=abs(finish.w);
    vec2 st=stock.zy;
    float y=stock.y;
    float width=clamp(fwidth(st.y),.0008,.094);
    float near=1.-smoothstep(5.,16.,distance_m);
    vec4 film=texture(patina,st*vec2(.317,.237));
    float low=1.-smoothstep(.08,.51,y);
    float dirt=near*(.11+.53*low)*smoothstep(.46,.93,film.a);
    // Laminated panes curve very slightly into the gaskets. Drops remain
    // fixed to the outside of each actual pane as it slides on the rail.
    float mid=moving>.5?.822:2.424;
    float curve=clamp((abs(abs(bay_z)-mid)-.627)*6.,.0,1.);
    n=normalize(n+tangent*sign(abs(bay_z)-mid)*sign(bay_z)*curve*curve*.026);
    vec2 drop=vec2(0.);
    float water=0.;
    if(climate.y>.018&&near>.001) {
        vec2 grid=st*vec2(78.,55.);
        vec2 cell=floor(grid);
        float seed=fract(sin(dot(cell,vec2(69.71,18.127)))*27419.7);
        drop=fract(grid)-vec2(.24+.59*fract(seed*18.3),.43+.32*seed);
        water=(1.-smoothstep(.033,.239,length(drop)))*step(.69,seed)*near;
        water*=climate.y*(.69+.31*low)*(1.-.56*moving);
        n=normalize(n+(tangent*drop.x+vec3(0.,drop.y,0.))*water);
    }
    float fresnel=pow(1.-clamp(dot(n,eye),.0,1.),3.5);
    vec3 ray=reflect(-eye,n);
    vec3 origin=stock+vec3(.0,.0,slide*finish.w);
    vec3 local_ray=transpose(mat3(MODEL_MATRIX))*ray;
    float blur=clamp(.19+log2(1.+distance_m*.053)+dirt+water,.0,3.8);
    vec3 reflection=reflected_gate_view(local_ray,origin,FRONT_FACING,night,blur);
    vec3 ambient=vec3(.017,.042,.054)*(.74+.52*climate.x);
    ambient+=reflection*(FRONT_FACING?.63+.29*night:.43);
    // Screen-printed safety dots align on both tracks. Only the mobile
    // pair carries the skyline; its halves separate with the real seam.
    vec2 uv=vec2(.5-bay_z/3.288,(1.672-y)*1.21);
    vec2 dx=dFdx(uv),dy=dFdy(uv);
    float ink=.0;
    if(moving>.5&&uv.y>.0&&uv.y<.461) {
        ink=textureGrad(print_mask,uv,dx,dy).a;
    }
    vec2 row=vec2((fract(bay_z/.051+.5)-.5)*.051,y-.835);
    if(moving<.5)row.y=min(abs(row.y),abs(y-1.304));
    float dots=1.-smoothstep(.011-width,.011+width,length(row));
    float strip=1.-smoothstep(.004-width,.005+width,abs(y-.885));
    ink=max(ink,max(.74*dots,.59*strip))*(1.-smoothstep(9.,34.,distance_m));
    vec3 etch=vec3(.91,.926,.819);
    vec3 base=vec3(.035,.093,.122)*(1.-.13*moving);
    float opacity=.196+.61*fresnel+.119*curve+.16*dirt+.17*water;
    opacity+=.082*smoothstep(42.,141.,distance_m);
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    RADIANCE=vec4(reflection,.65*(1.-ink));
    ALBEDO=mix(base,etch,ink);
    EMISSION=mix(ambient+vec3(.175,.242,.278)*water,etch*(.45+.56*night),ink);
    ROUGHNESS=.087+.15*dirt+.12*water+.29*ink;
    SPECULAR=.64;
    METALLIC=.28*(1.-ink);
    ALPHA=mix(min(opacity,.91),.84,ink);
}
