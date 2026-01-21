#version 330

in vec2 fragTexCoord;
in vec4 fragColor;
in vec3 fragNormal;
in vec3 fragPosition;
in vec4 fragTangent;

uniform sampler2D texture0;
uniform vec4 colDiffuse;
uniform mat4 mvp;

uniform vec2 size;

out vec4 finalColor;

#define ALBEDO 0.95

void main() {
    vec3 normal = (vec4(fragNormal, 1.0) * mvp).xyz;

    vec4 source = texture(texture0, fragTexCoord);

    float color = dot(normalize(fragNormal.xyz), normalize(vec3(-0.5, 0.5, 0.5)));
    finalColor = clamp(source * color, 0.02, 1.0);

    finalColor.b = 1.5 - source.w;

}


