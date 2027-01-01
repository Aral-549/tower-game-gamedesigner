shader_type canvas_item;
render_mode unshaded;
// The workshop when its battery is gone: the radiator is dark iron, the room is blue, Moth is the only warm light.
uniform float cold = 0.0;
uniform vec2 heart = vec2(0.655, 0.47);
uniform vec2 lamp = vec2(0.5);
uniform float lamp_on = 0.0;
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	vec2 asp = vec2(1.7778, 1.0);
	float d = length((UV - heart) * asp);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float warm = smoothstep(0.05, 0.30, c.r - c.b);
	float hot = warm * smoothstep(0.42, 0.10, d);
	vec3 n = vec3(l) * vec3(0.34, 0.54, 0.92) * (1.0 - 0.62 * warm * smoothstep(0.8, 0.1, d));
	n = mix(n, vec3(0.10, 0.13, 0.22) * (0.35 + l), hot);
	n = mix(n, c * vec3(0.55, 0.68, 0.95), 0.35 * (1.0 - hot));
	float ld = length((UV - lamp) * asp);
	n += (mix(c, vec3(l) * 0.30, hot) * 1.5 + 0.01) * vec3(1.0, 0.66, 0.32) * lamp_on * exp(-ld * ld * 22.0);
	COLOR = vec4(mix(c, n, cold), 1.0);
}
