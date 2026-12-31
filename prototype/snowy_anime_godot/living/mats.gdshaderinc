// Material textures for everything that is not in the painting. CUSTOM0 = resting position (metres) + material code.
// code: layer + strength/2 (0..0.5); +100 = turned a quarter (sleeves); -1 = none; -2 = glass
uniform sampler2DArray mats : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 mat_mean[12];
const float TILE[12] = float[](1.7, 0.9, 0.50, 0.20, 0.45, 0.45, 1.0, 1.8, 2.6, 4.0, 3.4, 0.22);
vec3 mat_at(vec3 p, vec3 n, float layer, float turn) {
	int k = int(layer + 0.5);
	vec3 dx = dFdx(p) / TILE[k]; vec3 dy = dFdy(p) / TILE[k];
	vec3 q = p / TILE[k];
	vec3 a = abs(n);
	vec2 uv; vec2 ux; vec2 uy;
	if (a.y > a.x && a.y > a.z) { uv = q.xz; ux = dx.xz; uy = dy.xz; }
	else if (a.x > a.z) { uv = q.zy; ux = dx.zy; uy = dy.zy; }
	else { uv = q.xy; ux = dx.xy; uy = dy.xy; }
	uv.y = -uv.y; ux.y = -ux.y; uy.y = -uy.y;
	if (turn > 0.5) { uv = uv.yx; ux = ux.yx; uy = uy.yx; }
	return textureGrad(mats, vec3(uv, float(k)), ux, uy).rgb / mat_mean[k].rgb;
}
