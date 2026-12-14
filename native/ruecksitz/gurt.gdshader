shader_type spatial;
render_mode cull_disabled;
instance uniform vec3 shoulder;

void vertex() {
    float weight=smoothstep(.0,.227,UV.y)*(1.-smoothstep(.404,.862,UV.y));
    VERTEX+=weight*shoulder;
}

void fragment() {
    float x=abs(UV.x-.5)*2.;
    float edge=smoothstep(.78,.89,x);
    float ridge=1.-smoothstep(.046,.107,abs(x-.819));
    float thread=cos(UV.x*168.+UV.y*773.);
    float weave=mix(.0,thread,1.-smoothstep(.005,.022,fwidth(UV.x)));
    ALBEDO=vec3(.033,.039,.045)*(.91+.24*weave+.8*ridge-.47*edge);
    ROUGHNESS=.52+.12*edge;
    SPECULAR=.29;
    if(!FRONT_FACING) NORMAL=-NORMAL;
}
