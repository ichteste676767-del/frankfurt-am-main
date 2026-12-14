shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform vec2 steer_stand : instance_index(0);
instance uniform float lift : instance_index(1);
uniform vec3 bike_front;
uniform vec3 bike_rear;
uniform vec3 bike_fork;
uniform vec3 bike_stem;
varying vec2 point;
varying flat vec2 front_p;
varying flat vec2 rear_p;
varying flat vec2 toe;

vec3 swivel(vec3 v) {
    float a=steer_stand.x;
    return v*cos(a)+cross(bike_fork,v)*sin(a)+bike_fork*dot(bike_fork,v)*(1.-cos(a));
}
vec2 patch_at(vec3 center,vec3 axle,float radius,vec3 up) {
    // Nearest point of the inclined rolling circle to the road.
    vec3 bottom=normalize(axle*dot(axle,up)-up);
    return center.xz+bottom.xz*radius;
}
void vertex() {
    mat3 bike=mat3(MODEL_MATRIX);
    vec3 z=normalize(vec3(bike[2].x,0.,bike[2].z));
    vec3 x=vec3(z.z,0.,-z.x);
    z=normalize(mix(bike[2],z,smoothstep(.002,.09,lift)));
    vec3 up=cross(z,x);
    vec3 road=x*VERTEX.x+z*VERTEX.z;
    point=road.xz;
    rear_p=patch_at(bike*bike_rear,bike[0],bike_rear.y,up);
    front_p=patch_at(bike*(bike_stem+swivel(bike_front-bike_stem)),bike*swivel(vec3(1.,0.,0.)),bike_front.y,up);
    toe=(bike*vec3(.247,.026,-.624)).xz;
    // Follow the slope through a bank. Remove the additional jump pitch.
    VERTEX=transpose(bike)*(road+vec3(0.,.009-lift,0.));
}
void fragment() {
    vec2 z=normalize(front_p-rear_p);
    vec2 x=vec2(z.y,-z.x);
    mat2 plane=transpose(mat2(x,z));
    vec2 f=plane*(point-front_p);
    vec2 b=plane*(point-rear_p);
    vec2 p=.5*(f+b);
    float blur=1.+6.*lift;
    float patch=min(length(b*vec2(12.,6.4)),length(f*vec2(12.,6.4)))/blur;
    float base=1.-smoothstep(.0,1.,length(p*vec2(3.1,1.08)));
    float rest=1.-smoothstep(.0,.062,length(point-toe));
    float ao=.21*base+.69*(1.-smoothstep(.04,1.,patch))+.58*rest*smoothstep(.94,1.,steer_stand.y);
    ALBEDO=vec3(.005,.006,.008);
    ALPHA=ao*(1.-smoothstep(.01,.58,lift));
}

