// 萨米标题页·冰原断环（用户 12-28 选定亮天那张，docs/460）：画进 640×360 的 SubViewport，一个片元 = 一个美术像素。
// part 0 = 底图：云慢飘、日晕和天光起伏、云影扫过冰原、枝叶枯草跟着阵风摆；part 1 = 贴地吹雪（透明层，在影子上面、角兽下面）。
// 阵风由 title_bg.gd 给：wind = 风走过的路程（一直往前加，风大加得快），gust = 此刻风多大 0–1。
shader_type canvas_item;

uniform sampler2D bg : filter_nearest, repeat_disable;
uniform sampler2D mask : filter_nearest, repeat_disable;   // R 摆动幅度，G 贴地雪，B 云能挪多少（天的边上为 0；255 的 1/16 = 天）
uniform int part = 0;
uniform float time = 0.0;
uniform float wind = 0.0;
uniform float gust = 0.3;
uniform float still = 0.0;
uniform vec4 kick = vec4(0.0);          // 掉雪那根枝：x、y、往下压几格

const vec2 SIZE = vec2(640.0, 360.0);
const vec2 SUN = vec2(460.0, 118.0);    // 日晕圆心
const float HALO = 97.0;
const vec2 VP = vec2(440.0, 186.0);     // 断环脚下：雪从这里往外吹
const float TREE_X = 230.0;             // 以左是冷杉枝（上下颤），以右是枯草（左右摆）
const vec3 CREAM = vec3(0.953, 0.918, 0.855);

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

// 贴地雪：从断环脚下往镜头这边吹，一道道顺着放射方向走，越近越长；三档，边缘用噪声咬碎
float drift(vec2 p, float g) {
	vec2 d = p - VP;
	d.y = max(d.y, 1.0) * 1.35;
	float lr = log(length(d));
	float th = atan(d.y, -d.x) + 0.05 * sin(lr * 3.6 - wind * 0.5);
	float n = vnoise(vec2(th * 30.0, lr * 3.4 - wind * 0.75)) * 0.58 + vnoise(vec2(th * 71.0 + 7.0, lr * 7.0 - wind * 1.5)) * 0.42;
	float front = 0.62 + 0.38 * sin(lr * 2.1 - wind * 0.55);   // 一阵一阵推过来
	float k = smoothstep(0.52 - 0.12 * gust, 0.80 - 0.10 * gust, n) * (0.45 + 0.75 * gust) * front * g * smoothstep(3.7, 4.9, lr) * smoothstep(1.55, 0.95, th);
	return clamp(floor(k * 3.0 + (vnoise(p * vec2(0.22, 0.8) + vec2(wind * 3.0, 0.0)) - 0.5) * 0.9 + 0.3) / 3.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = floor(UV * SIZE) + 0.5;
	float mv = still > 0.5 ? 0.0 : 1.0;
	vec4 m = texelFetch(mask, ivec2(p), 0);
	if (part == 1) {
		COLOR = vec4(0.69, 0.72, 0.80, m.g > 0.0 ? drift(p, m.g) * 0.48 : 0.0);
	} else {
		vec2 q = p;
		if (m.r > 0.0) {
			float w = sin(time * 1.16 + p.x * 0.021 + p.y * 0.013) + 0.35 * sin(time * 2.7 + p.x * 0.05);
			w = w * (0.55 + 0.75 * gust) + gust * 0.9;
			if (p.x < TREE_X) {
				q.y -= floor(mv * (m.r * 1.9 * w + kick.z * m.r * exp(-dot(p - kick.xy, p - kick.xy) / 2600.0)) + 0.5);
			} else {
				q.x += floor(mv * m.r * 3.2 * w + 0.5);   // 风往左吹
			}
		}
		q.x += floor(mv * m.b * 16.0 * sin(time * 6.2831853 / 70.0) + 0.5);
		vec3 c = texelFetch(bg, ivec2(clamp(q, vec2(0.5), SIZE - 0.5)), 0).rgb;
		if (m.b > 0.0 || p.y < 188.0 && c.r > 0.48) {
			// 天光：太阳周围的亮度随薄云起伏，几道光柱慢慢转
			vec2 s = p - SUN;
			float r = length(s);
			float ray = vnoise(vec2(atan(s.y, s.x) * 7.0, time * 0.16)) * vnoise(vec2(atan(s.y, s.x) * 15.0 + 3.0, -time * 0.11));
			float veil = vnoise(vec2(p.x * 0.018 + time * 0.07, p.y * 0.05));
			float e = ray * 1.9 * smoothstep(210.0, 40.0, r) + (veil - 0.5) * 0.9 * smoothstep(170.0, 20.0, r);
			e = floor(e * 4.0 + (vnoise(p * vec2(0.18, 0.5)) - 0.5) * 0.7) / 4.0;
			c = mix(c, CREAM, clamp(e, 0.0, 1.0) * 0.30 * mv);
			// 日晕：冰晶折出来的圈，亮斑沿着圈慢慢走
			float band = 1.0 - smoothstep(0.6, 4.2, abs(r - HALO + 3.0 * (vnoise(p * 0.12) - 0.5)));
			float seg = vnoise(vec2(atan(s.y, s.x) * 3.2 + time * 0.13, time * 0.21)) * 0.7 + vnoise(vec2(atan(s.y, s.x) * 21.0, time * 0.9)) * 0.3;
			c = mix(c, CREAM, floor(band * smoothstep(0.40, 0.80, seg) * smoothstep(60.0, -30.0, s.y) * 3.0 + 0.4) / 3.0 * 0.46 * mv);
		}
		if (m.g > 0.0) {
			// 云影：亮斑从右往左扫过冰原
			float l = vnoise(vec2(p.x * 0.011 + time * 0.085, p.y * 0.030 + time * 0.012));
			l = floor(smoothstep(0.48, 0.80, l) * 3.0 + (vnoise(p * vec2(0.12, 0.5)) - 0.5) * 0.8) / 3.0;
			c *= 1.0 + vec3(0.24, 0.21, 0.17) * clamp(l, 0.0, 1.0) * m.g * mv;
		}
		COLOR = vec4(c, 1.0);
	}
}
