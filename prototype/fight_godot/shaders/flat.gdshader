shader_type canvas_item;
uniform vec4 col : source_color = vec4(0.17, 0.95, 0.76, 1.0);
uniform float gaps = 0.0;
uniform vec4 rim : source_color = vec4(0.62, 0.78, 1.0, 0.0);
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float a = t.a;
	float n = fract(sin(dot(floor(UV * vec2(4.0, 64.0)), vec2(12.99, 78.23))) * 43758.5);
	COLOR = vec4(mix(col.rgb, rim.rgb, t.r * rim.a), a * col.a * step(gaps, n));
}
