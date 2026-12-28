// 水月标题页·蓝眼泪（用户 12-28 选定「夜潮海岸」并要求改成蓝眼泪，docs/460）。画进 428×240 的 SubViewport：一个片元 = 一个美术像素。
// 底图（tears_base）是没亮的海和石头；荧光单独一层（tears_mask.r），颜色只走 RAMP 六档，所以浪能真的往岸上推，而不是整片一起闪。
//   · 外海：原画的浪线两份错半拍，由远往近推，淡进淡出
//   · 近岸：亮头按「离外海多远」（tears_mask.g）一路走进瀑布和石缝，过去以后慢慢暗下来
//   · 光点：石头上和浅水里的荧光点各自明灭（tears_mask.b = 相位）；亮头到了石头跟前溅起水沫
//   · 灯塔光束转一圈 11 秒，扫到正对镜头时灯头和海面倒影最亮；云慢飘；云缝里的星星闪
shader_type canvas_item;

uniform sampler2D base : filter_nearest, repeat_disable;
uniform sampler2D mask : filter_nearest, repeat_disable;   // R 荧光强弱，G 离外海的距离 / 2，B 光点相位（0 = 不是光点）
uniform sampler2D zone : filter_nearest, repeat_disable;   // R 云能挪多少（天的边上为 0），G 外海，B 荧光照到石头上的范围
uniform float time = 0.0;
uniform float still = 0.0;

const vec2 SIZE = vec2(428.0, 240.0);
const vec2 LAMP = vec2(364.5, 50.5);
const vec3 RAMP[6] = vec3[6](vec3(0.047, 0.078, 0.212), vec3(0.059, 0.157, 0.439), vec3(0.078, 0.282, 0.729),
	vec3(0.125, 0.471, 0.957), vec3(0.329, 0.714, 1.0), vec3(0.698, 0.918, 1.0));
const float WAVE_T = 6.0;     // 近岸一道亮头隔几秒来一次
const float WAVE_L = 78.0;    // 两道亮头之间的距离（距离图的单位 = 2 格）
const float SEA_T = 10.0;     // 外海浪线推一程的秒数

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(12.9898, 78.233))) * 43758.545);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(12.9898, 78.233))) * 43758.545);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(12.9898, 78.233))) * 43758.545);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(12.9898, 78.233))) * 43758.545);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 离外海 d 的地方此刻有多亮：亮头一到就亮，过去以后慢慢暗，不全灭
float surge(float d, float t) {
	float u = fract(t / WAVE_T - d / WAVE_L);
	return exp(-3.0 * u) + smoothstep(0.90, 1.0, u);
}

// 外海浪线：原画的浪往下推 dy 格，横着轻轻扭
float sea_line(vec2 p, float u, float seed) {
	float dy = mix(-7.0, 7.0, u);
	vec2 q = p - vec2(floor(2.0 * sin(p.y * 0.23 + u * 5.0 + seed) + 0.5), floor(dy + 1.2 * sin(p.x * 0.055 + u * 4.0 + seed) + 0.5));
	ivec2 iq = ivec2(clamp(q, vec2(0.5), SIZE - 0.5));
	float g = texelFetch(mask, iq, 0).r * step(0.5, texelFetch(zone, iq, 0).g);
	return g * smoothstep(0.0, 0.28, u) * smoothstep(1.0, 0.66, u);
}

void fragment() {
	vec2 p = floor(UV * SIZE) + 0.5;
	ivec2 ip = ivec2(p);
	float mv = still > 0.5 ? 0.0 : 1.0;
	float t = still > 0.5 ? 1.2 : time;
	vec4 z = texelFetch(zone, ip, 0);
	vec4 m = texelFetch(mask, ip, 0);
	float d = m.g * 255.0;

	// 灯塔光束的方向：绕竖轴转，投到画面上是一条扁椭圆
	float psi = t * 6.2831853 / 11.0;
	vec2 bd = vec2(cos(psi), 0.16 * sin(psi));
	float face = smoothstep(0.42, 0.0, abs(bd.x)) * step(0.0, sin(psi));   // 正对镜头

	// 底图：云在天的范围里慢慢来回飘；灯的倒影一行行晃
	vec2 q = p;
	q.x -= floor(z.r * 14.0 * sin(t * 6.2831853 / 64.0) + 0.5);
	if (p.y > 116.0 && p.y < 152.0 && p.x > 352.0 && p.x < 378.0) {
		q.x -= floor(1.6 * sin(t * 1.3 + p.y * 0.85) + 0.5);
	}
	vec3 c = texelFetch(base, ivec2(clamp(q, vec2(0.5), SIZE - 0.5)), 0).rgb;
	if (p.y > 116.0 && p.y < 152.0 && c.r > c.b + 0.08) {
		c *= 0.80 + 0.65 * face;
	}

	// 星星：只在云缝那块夜色里露出来，云飘过去就挡住
	if (z.r > 0.0 && c.g - c.r > 0.015 && p.y < 54.0) {
		float s = hash(floor(p.x) * 1.37 + floor(p.y) * 71.3);
		if (s > 0.986) {
			float tw = 0.5 + 0.5 * sin(t * (0.9 + 2.2 * hash(s * 91.0)) + s * 700.0);
			c = mix(c, vec3(0.74, 0.80, 0.95), floor(tw * 3.0 + 0.6) / 3.0 * (0.35 + 0.6 * step(0.994, s)));
		}
	}

	// 光束：楔形，越远越宽越淡，三档，边缘用噪声咬碎；只落在天和海上
	if (z.r > 0.0 || z.g > 0.0 || p.y < 60.0) {
		vec2 v = p - LAMP;
		for (int k = 0; k < 2; k++) {
			vec2 dir = k == 0 ? bd : -bd;
			float len = length(dir);
			float along = dot(v, dir) / len;
			if (along > 2.0) {
				float w = 1.6 + along * 0.075;
				float off = abs(v.x * dir.y - v.y * dir.x) / len;
				float reach = 30.0 + 230.0 * abs(dir.x);
				float e = (1.0 - smoothstep(w * 0.35, w, off)) * clamp(1.0 - along / reach, 0.0, 1.0);
				e = floor(e * 3.4 + (vnoise(p * vec2(0.16, 0.5) + vec2(t * 0.6, 0.0)) - 0.5) * 0.8) / 3.0;
				c += vec3(0.30, 0.20, 0.11) * max(e, 0.0) * (z.r > 0.0 || z.g > 0.0 ? 0.62 : 0.0);
			}
		}
	}
	// 灯头的光晕：中间亮、往外很快淡掉；正对镜头时涨开，横竖各拉出一道细芒
	vec2 q0 = p - LAMP;
	float h = clamp(1.0 - length(q0) / (14.0 + 24.0 * face), 0.0, 1.0);
	h = floor(h * h * 7.0 + (vnoise(p * 0.5 + vec2(0.0, -t * 0.4)) - 0.5) * 0.5 + 0.3) / 7.0;
	float ray = max((1.0 - step(0.75, abs(q0.y))) * (1.0 - abs(q0.x) / 34.0), (1.0 - step(0.75, abs(q0.x))) * (1.0 - abs(q0.y) / 13.0));
	h = max(h, floor(max(ray, 0.0) * face * face * face * 4.0 + 0.5) / 4.0 * 0.8);
	c += vec3(0.95, 0.56, 0.22) * max(h, 0.0) * (0.34 + 0.30 * face);

	// 荧光
	float g;
	float n = vnoise(vec2(d * 0.42 - t * 2.6, p.x * 0.10 + p.y * 0.16)) - 0.5;   // 顺着水流往前跑的明暗
	if (z.g > 0.5) {
		float u = fract(t / SEA_T);
		g = max(sea_line(p, u, 0.0), sea_line(p, fract(u + 0.5), 2.4));
		g *= 0.95 + 0.9 * (vnoise(vec2(p.x * 0.05 - t * 0.35, p.y * 0.12 + t * 0.2)) - 0.35);
	} else {
		float s = surge(d, t);
		g = m.r * (0.58 + 0.70 * s + n * 0.55);
		// 亮头前沿那一两格最亮
		g += step(0.14, m.r) * 0.16 * smoothstep(0.10, 0.0, fract(t / WAVE_T - d / WAVE_L));
		// 照到石头和浅水上的光
		float hl = floor(z.b * s * 3.0 + n * 0.6) / 3.0;
		c += vec3(0.02, 0.10, 0.26) * clamp(hl, 0.0, 1.0);
	}
	int lv = int(floor(clamp(g, 0.0, 1.0) * 6.0));
	if (lv > 0) {
		c = RAMP[min(lv, 6) - 1];
	}
	// 光点
	if (m.b > 0.0) {
		float ph = m.b * 255.0;
		float s2 = 0.5 + 0.5 * sin(t * (0.7 + 1.5 * hash(ph)) + ph * 1.7);
		s2 = s2 * 0.75 + 0.45 * surge(d, t);
		int k2 = int(floor(s2 * 4.0));
		if (k2 > 0) {
			c = RAMP[min(k2 + 1, 5)];
		}
	}
	// 撞石的水沫：三处，亮头到了就溅起来，抛一道弧落回去
	for (int i = 0; i < 48; i++) {
		float id = float(i);
		vec3 o = i < 20 ? vec3(238.0, 160.0, 21.6) : (i < 34 ? vec3(196.0, 178.0, 41.4) : vec3(368.0, 182.0, 30.7));   // x、y、离外海
		float a = fract(t / WAVE_T - o.z / WAVE_L) * WAVE_T / (0.9 + 0.7 * hash(id + 3.0)) - 0.12 * hash(id + 7.0);
		if (a > 0.0 && a < 1.0) {
			float vx = (hash(id + 21.0) - 0.45) * 26.0;
			float vy = 12.0 + 24.0 * hash(id + 41.0) * (i < 20 ? 1.0 : 0.6);
			vec2 s3 = o.xy + vec2((hash(id + 31.0) - 0.5) * 12.0 + vx * a, -vy * 4.0 * a * (1.0 - a) + 5.0 * a * a);
			if (floor(p) == floor(s3)) {
				c = RAMP[int(5.0 - 3.0 * a)];
			}
		}
	}
	COLOR = vec4(c, 1.0);
}
