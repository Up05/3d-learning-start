#version 330

in vec2 fragTexCoord;
in vec4 fragColor;
in vec3 fragNormal;
in vec3 fragPosition;
in vec4 fragTangent;

uniform sampler2D texture0;
uniform vec4 colDiffuse;
uniform mat4 mvp;

uniform vec3 samples[64]; 
uniform sampler2D depth; 
uniform sampler2D noise; 
uniform sampler2D roughnessMap; 

uniform vec2 window;
uniform vec3 camera;

uniform vec2 size;

out vec4 finalColor;

const float nearPlane = 0.1;
const float farPlane = 200.0;

#define ALBEDO 0.95

float rand(vec2 seed){
    return fract(sin(dot(seed, vec2(12.9898, 78.233))) * 43758.5453);
}



vec3 viewFromDepth(vec2 texCoord) {
    float depth = texture(depth, texCoord).r;
    float linearDepth = (2.0*nearPlane)/(farPlane + nearPlane - depth*(farPlane - nearPlane));
    float ld = linearDepth;

    vec3 view = (vec4(camera, 1.) * mvp).xyz;
    vec3 z_scaled_view = (view / view.z) * ld;

    return z_scaled_view;
}

mat3 TBNFromDepth(vec2 texCoord) {
    vec3 view = viewFromDepth(texCoord);

    vec2 randVecSeed = vec2(floor(fragPosition.x * window.x/4.0), floor(fragPosition.y * window.y/4.0));
    vec3 randVec = vec3( rand(randVecSeed), rand(randVecSeed * 2), rand(randVecSeed * 3) );

    vec3 view_normal = normalize(cross(dFdx(view), dFdy(view)));
    vec3 first_axis  = cross(view_normal, vec3(1.0f, 0.0f, 0.0f));
    vec3 second_axis = cross(first_axis, view_normal);

    return mat3(view_normal, normalize(first_axis), normalize(second_axis));
}  

vec3 worldSpacePos(vec2 texCoord) {
    vec4 viewSpacePos = vec4(1.);
    viewSpacePos.xy = texCoord * 2. - 1.;
    viewSpacePos.z  = texture(depth, texCoord).r * 2. - 1.;
    vec4 homogenous = inverse(mvp) * viewSpacePos;
    return homogenous.xyz / homogenous.w;
}

void main() {

    vec2 texCoord = fragTexCoord;
    texCoord.y = 1.0 - fragTexCoord.y;

    vec4 color = texture(texture0, texCoord);
    color.rgb = vec3(0.); // TODO delete
    color.a   = 1.;       // TODO delete

    mat3 TBN     = TBNFromDepth(texCoord);
    float occlusion = 0.0;
    for(int i = 0; i < 64; i ++) {
        vec3 samplePos = TBN * samples[i];
        samplePos = vec3(texCoord, 1.) + samplePos * 0.5;

        vec4 offset = vec4(samplePos, 1.0);
        offset      = mvp * offset;
        offset.xyz /= offset.w;
        offset.xyz  = offset.xyz * 0.5 + 0.5;

        float depth = texture(depth, offset.xy).r;
        float linearDepth = (2.0*nearPlane)/(farPlane + nearPlane - depth*(farPlane - nearPlane));
        // color.rgb += abs( length(samplePos) / 50. - length(depth) ) / 64.;
        // color.rgb += samplePos / 64.;
        occlusion += (depth >= samplePos.z + 0.25 ? 1.0 : 0.0);  
    }
    occlusion = 1.0 - (occlusion / 64.0);
    color.rgb = worldSpacePos(texCoord) / farPlane;
    // color.rgb = vec3(occlusion);

    // color.rgb = viewFromDepth(texCoord);
    

    // float depth = texture(depth, texCoord).r;
    // float linearDepth = (2.0*nearPlane)/(farPlane + nearPlane - depth*(farPlane - nearPlane));
    // color.xyz *= (1.0 - linearDepth);

    finalColor = color;
}



