#version 300 es
// Paints every output solid black (OLED pixels off) without DPMS, so the
// monitors stay connected and the layout is untouched. Toggled by SUPER+O.
precision mediump float;

in vec2 v_texcoord;
uniform sampler2D tex;
out vec4 fragColor;

void main() {
    fragColor = vec4(0.0, 0.0, 0.0, 1.0);
}
