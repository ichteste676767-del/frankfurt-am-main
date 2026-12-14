shader_type spatial;
render_mode cull_disabled, depth_draw_never, ambient_light_disabled, specular_disabled, shadows_disabled, fog_disabled;

uniform float time_s;
uniform float daylight;
varying vec2 sole;
varying flat vec3 film;

vec4 grains(float seed) {
    vec4 h=fract(seed*vec4(.1031,.11369,.13787,.1099));
    h+=dot(h,h.wzxy+33.33);
    return fract((h.xxzy+h.yzzw)*h.zywx);
}

void vertex() {
    // Nothing follows the character after take-off. Build the spray in
    // shoe coordinates then move the billboard in the camera's plane.
    float age=time_s-INSTANCE_CUSTOM.x;
    float amount=INSTANCE_CUSTOM.y;
    float size=abs(INSTANCE_CUSTOM.z);
    vec3 point=MODEL_MATRIX[3].xyz;
    vec2 corner=VERTEX.xy;
    float id=VERTEX.z;
    bool print_mark=amount<.0;
    float seed=fract(dot(point.xz,vec2(.73,.933)));
    float alpha=.0;
    sole=corner;
    if(print_mark && id<.5 && age<11.) {
        sole.x*=sign(INSTANCE_CUSTOM.z);
        point+=mat3(MODEL_MATRIX)*vec3(corner.x*.241,.0,corner.y*.54)*size;
        alpha=-amount*(1.-smoothstep(.76,11.,age))*.80;
    } else if(!print_mark && id>.5 && age<.34) {
        vec4 r=grains(id+seed*37.);
        float speed=min(8.,INSTANCE_CUSTOM.w);
        float t=age-r.w*.034;
        float power=(.43+.64*amount)*(.63+.081*speed);
        float side=sign(r.y-.5);
        float h=(.38+.96*r.x)*power*t-4.905*t*t;
        float dx=(.108+.79*r.z)*power*t;
        float dz=(.22-1.11*r.w)*speed*.252*power*t;
        vec3 local=vec3(side*(.037+dx),h,(r.x-.5)*size*.91+dz);
        point+=mat3(MODEL_MATRIX)*local;
        float radius=.0026+.0047*r.z+.00048*length(CAMERA_POSITION_WORLD-point);
        point+=mat3(INV_VIEW_MATRIX)*vec3(corner.x,corner.y*(1.12+.55*r.y),.0)*radius;
        alpha=amount*(.18+.36*r.y)*smoothstep(.0,.012,h)*step(.0,t);
    }
    film=vec3(alpha,print_mark?1.:.0,seed);
    // Local geometry is just the small shared template. Use the actual
    // fragment position for attenuation by the existing street lights.
    VERTEX=transpose(mat3(MODEL_MATRIX))*(point-MODEL_MATRIX[3].xyz);
    POSITION=alpha>.001?PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.):vec4(2.,2.,2.,1.);
}

// Narrow instep, rounded toe and heel. Tread and evaporation break up the
// water film. Filter grooves down to the average coverage at grazing angles.
float tread(vec2 p,float seed) {
    float pixel=max(.01,length(fwidth(p)));
    float toe=length((p-vec2(-.063,.404))*vec2(1.13,1.94));
    float heel=length((p-vec2(.037,-.583))*vec2(1.43,2.77));
    float arch=length((p-vec2(.46,-.21))*vec2(3.84,2.92));
    float shape=min(toe,min(heel,arch));
    float fade=smoothstep(.094,.29,pixel);
    float grain=sin(21.*p.x+seed*13.+sin(39.*p.y))*cos(29.*p.y+.86*seed);
    shape+=.063*grain;
    float border=1.-smoothstep(.875-pixel*.49,.99+pixel*.41,shape);
    float ridge=cos((p.y+.146*abs(p.x))*38.);
    float cut=mix(.48+.52*smoothstep(-.86,-.39,ridge),.82,fade);
    return border*cut*(.87+.13*grain);
}

void fragment() {
    if(film.y>.5) {
        float glancing=1.-abs(dot(VIEW,VIEW_MATRIX[1].xyz));
        ALBEDO=vec3(.013,.01,.006);
        EMISSION=vec3(.004,.003,.0015)+vec3(.016,.012,.007)*glancing*glancing;
        ALPHA=film.x*tread(sole,film.z);
    } else {
        ALBEDO=vec3(1.);
        EMISSION=mix(vec3(.139,.201,.287),vec3(.85,.96,1.06),daylight);
        ALPHA=film.x*(1.-smoothstep(.04,1.,dot(sole,sole)));
    }
}

void light() {
    if(!LIGHT_IS_DIRECTIONAL) {
        float glow=max(.0,-dot(VIEW,LIGHT));
        vec3 energy=LIGHT_COLOR*ATTENUATION*(.22+.58*glow*glow);
        DIFFUSE_LIGHT+=energy/(1.+energy*.23);
    }
}
