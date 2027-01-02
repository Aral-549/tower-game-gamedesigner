// The painted hero: three sheets (0 body, 1 arms, 2 head), each with the views of sheets.gd, laid on the resting body.
uniform sampler2DArray hero_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
vec3 hero_cell(float layer, vec2 spot_, vec2 grid_, vec2 q, vec2 dx, vec2 dy) {
	q = clamp(q, vec2(0.006), vec2(0.994));
	return textureGrad(hero_tex, vec3((spot_ + q) / grid_, layer), dx / grid_, dy / grid_).rgb;
}
vec3 hero_at(vec3 p, vec3 n) {
	vec3 s = vec3(0.0); float sum = 0.0;
	bool arm = abs(p.x) > 0.205 && p.y > 1.15;
	float head = arm ? 0.0 : step(p.y > 1.52 ? 0.0 : length(vec2(p.x, p.z + 0.01)), p.y > 1.43 ? 0.145 : -1.0);
	for (int k = 0; k < 4; k++) {
		vec3 d; vec2 q; vec2 spot_; vec2 grid_; float layer;
		if (arm) {
			float sx = sign(p.x);
			d = k == 0 ? vec3(0, 0, 1) : (k == 1 ? vec3(0, 0, -1) : (k == 2 ? vec3(0, 1, 0) : vec3(0, -1, 0)));
			float r = (p.x - sx * 0.53) * (k == 1 ? -1.0 : 1.0);
			float u = k < 2 ? p.y - 1.415 : (k == 2 ? -(p.z + 0.035) : p.z + 0.035);
			q = vec2(0.5 + r / 0.70, 0.5 - u / 0.20);
			spot_ = vec2(sx > 0.0 ? 1.0 : 0.0, float(k)); grid_ = vec2(2.0, 4.0); layer = 1.0;
		} else {
			d = k == 0 ? vec3(0, 0, 1) : (k == 1 ? vec3(1, 0, 0) : (k == 2 ? vec3(0, 0, -1) : vec3(-1, 0, 0)));
			float size = mix(1.92, 0.52 * 768.0 / 336.0, head);
			float z = p.z + mix(0.02, 0.01, head);
			float r = k == 0 ? p.x : (k == 1 ? -z : (k == 2 ? -p.x : z));
			q = vec2(0.5 + r / (size * 336.0 / 768.0), 0.5 - (p.y - mix(0.95, 1.64, head)) / size);
			spot_ = vec2(float(k), 0.0); grid_ = vec2(4.0, 1.0); layer = head * 2.0;
		}
		vec2 dx = dFdx(q); vec2 dy = dFdy(q);
		float w = pow(max(dot(n, d), 0.0) + 0.001, 7.0);
		s += hero_cell(layer, spot_, grid_, q, dx, dy) * w; sum += w;
	}
	return s / sum;
}
