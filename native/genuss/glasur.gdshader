shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://genuss/fenster.gdshaderinc"
uniform bool cork=false;
uniform bool bembel=false;
float stroke(float v, float width) {
    return 1.-smoothstep(width-.46,width+.46,abs(v));
}
// Distances in mm on an unrolled band of stoneware. A sixfold spray of
// apple blossom, leaves and cobalt dots, with irregular brush pressure.
vec3 blossom(vec3 p,vec3 body) {
    vec2 uv=vec2(fract(atan(p.x,p.z)*.954929659+.5)-.5,p.y-.085)*vec2(76.,1000.);
    float x=abs(uv.x);
    float y=uv.y;
    float a=atan(uv.x,y);
    float r=length(uv);
    float speck=grain(uv*.86);
    float brush=grain(uv*.223)-.5;
    float petals=14.5+5.33*cos(5.*a-.41)+brush*1.43;
    float petal=stroke(r-petals,1.42+.47*brush);
    petal=max(petal,(1.-smoothstep(4.,4.7,r)));
    float stamens=stroke(sin(5.*a-.41)*r,.87)*stroke(r-7.9,2.52);
    float arc=21.5+6.46*sin(.127*y+.42)+brush*.81;
    float stem=stroke(x-arc,1.52)*stroke(y,21.);
    vec2 leaf=vec2(x-30.5-.29*y,y-4.);
    float leaves=1.-smoothstep(.85,1.02,length(leaf/vec2(3.6,8.5)));
    vec2 fruit=vec2(x-19.,y+18.);
    float berry=1.-smoothstep(2.43,3.54,length(fruit));
    float spray=max(max(petal,stamens),max(berry,max(stem,leaves)));
    float dotline=(1.-smoothstep(1.17,1.92,length(vec2(mod(x+4.75,9.5)-4.75,abs(y)-25.2))));
    float ink=max(spray,dotline);
    vec3 cobalt=mix(vec3(.006,.026,.097),vec3(.014,.089,.37),.44+.48*brush+.17*speck);
    return mix(body,cobalt,ink);
}
varying vec3 local;
void vertex() {local=VERTEX;}
void fragment() {
    float salt=hash21(floor(local.xz*640.+local.y*223.));
    float rim=1.-clamp(dot(NORMAL,VIEW),0.,1.);
    vec3 dye=COLOR.rgb;
    if(bembel&&local.y>.052&&local.y<.114&&length(local.xz)<.081) dye=blossom(local,dye);
    bool gilt=dye.r>dye.b*2.&&dye.g>.21;
    float wear=grain(local.xy*72.+local.z*67.);
    float freckles= (1.-smoothstep(.013,.031,salt))*smoothstep(.56,.81,wear);
    ALBEDO=dye*(cork?.68+.44*salt:1.-.17*freckles);
    ROUGHNESS=cork?.89:.164+wear*.061;
    METALLIC=gilt&&!cork?.74:.035;
    vec3 bounce=ALBEDO*(.046*daylight+.029*lamps);
    vec3 glint=glazing(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL))*(.046+.32*pow(rim,3.8));
    EMISSION=bounce+(cork?vec3(0.):glint);
}
