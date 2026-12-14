// The same photographed face as the animated portrait, prefiltered to
// street distance. Alpha protects old meshes whose default colour is white.
uniform sampler2D far_portrait : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 photo_uv;

void street_portrait(float hollow, inout vec3 pigment, inout float roughness, inout float reflectance) {
    vec2 dx=dFdx(photo_uv.xy);
    vec2 dy=dFdy(photo_uv.xy);
    if(photo_uv.z>.002) {
        vec3 face=textureGrad(far_portrait,photo_uv.xy,dx,dy).rgb;
        pigment=mix(pigment,face*vec3(1.05,.984,.959)*(1.-.21*hollow),photo_uv.z);
        roughness=mix(roughness,.582-.094*wet,photo_uv.z);
        reflectance=mix(reflectance,.287+.03*wet,photo_uv.z);
    }
}
