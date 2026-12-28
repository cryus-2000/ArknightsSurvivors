// 萨米标题页新背景样片「冰原断环」（ui/title_bg ≥ 1，docs/460）：画进 640×360 的 SubViewport，一个片元 = 一个美术像素。
// 画面整体不动（11-25 用户定），只动细节：枝叶和枯草轻摆、贴地的雪粉一道道吹过去。
shader_type canvas_item;

uniform sampler2D bg : filter_nearest, repeat_disable;
uniform sampler2D mask : filter_nearest, repeat_disable;   // R 摆动幅度，G 贴地雪
uniform float time = 0.0;
uniform float still = 0.0;
uniform vec2 vp = vec2(440.0, 186.0);   // 断环脚下：雪从这里往外吹
uniform float tree_x = 350.0;           // 这条线以左是冷杉枝（上下颤），以右是枯草（左右摆）

const vec2 SIZE = vec2(640.0, 360.0);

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

void fragment() {
	vec2 p = floor(UV * SIZE) + 0.5;
	float mv = still > 0.5 ? 0.0 : 1.0;
	float t = time;
	vec4 m = texelFetch(mask, ivec2(p), 0);
	vec2 q = p;
	if (m.r > 0.0) {
		float w = sin(t * 6.2831853 / 5.4 + p.x * 0.021 + p.y * 0.013) + 0.35 * sin(t * 6.2831853 / 2.3 + p.x * 0.05);
		if (p.x < tree_x) {
			q.y -= floor(mv * m.r * 1.5 * w + 0.5);   // 枝条上下轻颤
		} else {
			q.x -= floor(mv * m.r * 2.4 * w + 0.5);   // 枯草左右摆
		}
	}
	vec3 c = texelFetch(bg, ivec2(clamp(q, vec2(0.5), SIZE - 0.5)), 0).rgb;
	if (m.g > 0.0) {
		// 贴地雪：从断环脚下（vp）往镜头这边吹，一道道顺着放射方向走，越近越长越快；三档，边缘用噪声咬碎
		vec2 d = p - vp;
		d.y = max(d.y, 1.0) * 1.35;
		float lr = log(length(d));
		float th = atan(d.y, -d.x);
		th += 0.035 * sin(lr * 3.6 - mv * t * 0.5);
		float n = vnoise(vec2(th * 15.0, lr * 2.6 - mv * t * 0.42)) * 0.62 + vnoise(vec2(th * 34.0 + 7.0, lr * 4.2 - mv * t * 0.66)) * 0.38;
		float gust = 0.80 + 0.20 * sin(mv * t * 0.37 + lr * 1.3);
		float k = smoothstep(0.50, 0.80, n) * gust * m.g * smoothstep(3.9, 5.0, lr) * smoothstep(1.45, 0.95, th);
		k = floor(k * 3.0 + (vnoise(p * vec2(0.22, 0.8) + mv * t * vec2(2.4, 0.0)) - 0.5) * 0.9 + 0.3) / 3.0;
		c = mix(c, vec3(0.76, 0.78, 0.83), clamp(k, 0.0, 1.0) * 0.40);
	}
	COLOR = vec4(c, 1.0);
}
