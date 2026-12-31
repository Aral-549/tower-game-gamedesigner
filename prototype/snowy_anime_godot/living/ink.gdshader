shader_type spatial;
render_mode unshaded, cull_front;
uniform float w = 0.021;
void vertex() { VERTEX += normalize(NORMAL) * w; }
void fragment() { ALBEDO = vec3(0.012, 0.016, 0.04); }
