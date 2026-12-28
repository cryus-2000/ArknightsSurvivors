// 标题页·深海水母 v2（docs/67 §13.3，10-24 用户：按游戏像素精度、水母要能动）。
// 画在 428×240 的 SubViewport 里（1 美术像素 = 3 逻辑像素），一个片元就是一个美术像素，所有运动都落在像素格上。
// 底图 bg（水母已拆走）+ 三只水母图层：伞体收缩 → 沿身体轴推进、松开时缓缓回落，触须按离伞远近带相位差摆动；
// 另有光柱带缓移、上升气泡、下落海雪、远处鱼群。整屏亮度不脉动，节奏都在 4 秒以上。still = 1：减少动态效果的静帧。
shader_type canvas_item;

uniform sampler2D bg : filter_nearest, repeat_disable;
uniform sampler2D j0 : filter_nearest, repeat_disable;
uniform sampler2D j1 : filter_nearest, repeat_disable;
uniform sampler2D j2 : filter_nearest, repeat_disable;
uniform sampler2D g0 : filter_linear, repeat_disable;
uniform sampler2D g1 : filter_linear, repeat_disable;
uniform sampler2D g2 : filter_linear, repeat_disable;
// 每只水母：rect = 图层在底图上的左上角 / 尺寸；pose = 伞顶锚点 xy、伞体长度、触须摆幅；axis = 伞顶 → 触须方向
uniform vec4 rect0; uniform vec4 rect1; uniform vec4 rect2;
uniform vec4 pose0; uniform vec4 pose1; uniform vec4 pose2;
uniform vec2 axis0; uniform vec2 axis1; uniform vec2 axis2;
uniform float glow_pad = 12.0;
uniform float glow_k = 0.42;
uniform float time = 0.0;
uniform float still = 0.0;
// 新背景样片（ui/title_bg，docs/460）：0 = 原来的沉船；1 = 海底灯塔（city）；2 = 夜潮海岸（tide）。画面不动，只有遮罩里的细节动
uniform int scene = 0;
uniform sampler2D mask : filter_nearest, repeat_disable;   // R 摆动幅度，G 近景剪影（city）/ 浪光（tide），B 灯火

const vec2 SIZE = vec2(428.0, 240.0);

float hash(float x) {
	return fract(sin(x * 43.132 + 5.31) * 213.41);
}

// 收缩曲线：周期 per，前 22% 快收、其余慢放（0 = 舒张，1 = 收紧）
float pulse(float t, float per) {
	float u = fract(t / per);
	return u < 0.22 ? smoothstep(0.0, 1.0, u / 0.22) : 1.0 - smoothstep(0.0, 1.0, (u - 0.22) / 0.78);
}

// 输出像素 p 在水母图层里的取样位置（逆变换）：伞体段按收缩缩放，触须段跟着伞底平移、再按相位差横摆
vec2 jelly_uv(vec2 p, vec4 rect, vec4 pose, vec2 axis, vec2 drift, float c, float t, float ph) {
	vec2 perp = vec2(-axis.y, axis.x);
	float bell = pose.z;
	float sy = 1.0 - 0.11 * c;
	float sx = 1.0 + 0.07 * c;
	vec2 anchor = pose.xy + drift - axis * (2.4 * c * bell / 40.0);
	vec2 d = p - anchor;
	float A = dot(d, axis);
	float X = dot(d, perp);
	float along;
	float across;
	if (A < bell * sy) {
		along = A / sy;
		across = X / mix(sx, 1.0, smoothstep(bell * 0.7, bell, along));
	} else {
		along = A + bell * (1.0 - sy);
		float s = clamp((along - bell) / (bell * 2.2), 0.0, 1.0);
		float sway = pose.w * s * sqrt(s) * sin(t * 6.2831853 / 7.0 + ph - along * 0.06) + 0.8 * pose.w * s * c;
		across = X - sway;
	}
	vec2 q = pose.xy + axis * along + perp * across;   // 图层未变形时的位置（底图坐标）
	return q - rect.xy;
}

void layer(inout vec3 col, sampler2D tex, sampler2D gl, vec4 rect, vec2 uv) {
	vec2 g = (uv + glow_pad) / (rect.zw + 2.0 * glow_pad);
	if (g.x > 0.0 && g.y > 0.0 && g.x < 1.0 && g.y < 1.0) {
		col += vec3(0.47, 0.78, 0.92) * texture(gl, g).r * glow_k;
	}
	// 保覆盖取样：中心 + 四个斜角各取一次，用最实的那个。变形后相邻两行的取整位移不一样时，1 像素细触须也不会断成一段段
	vec4 best = vec4(0.0);
	for (int k = 0; k < 5; k++) {
		vec2 o = k == 0 ? vec2(0.0) : vec2(k < 3 ? -0.35 : 0.35, k % 2 == 0 ? -0.35 : 0.35);
		vec2 q = floor(uv + o);
		if (q.x >= 0.0 && q.y >= 0.0 && q.x < rect.z && q.y < rect.w) {
			vec4 j = texelFetch(tex, ivec2(q), 0);
			if (j.a > best.a + 0.01) {
				best = j;
			}
		}
	}
	col = mix(col, best.rgb, best.a);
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

// 灯火的光晕：四档，档的边缘用噪声咬碎（规整网点在亮底上像纱窗）；亮度缓慢起伏，不闪
vec3 lamp(vec2 p, vec2 c, float r, float t, float mv) {
	float k = clamp(1.0 - length(p - c) / r, 0.0, 1.0);
	k *= 1.0 + mv * 0.10 * (sin(t * 1.9) * 0.6 + sin(t * 3.1 + 1.0) * 0.4);
	k = floor(k * 4.0 + (vnoise(p * 0.45 + vec2(0.0, -t * 0.25 * mv)) - 0.5) * 1.1 + 0.25) / 4.0;
	return vec3(0.95, 0.56, 0.22) * max(k, 0.0) * 0.24;
}

// 新背景的底：水草 / 浪光 / 倒影在这里动
vec3 plate(vec2 p, float t, float mv, out vec4 m) {
	m = texelFetch(mask, ivec2(p), 0);
	vec2 q = p;
	if (scene == 1 && m.r > 0.0) {
		q.x -= floor(mv * m.r * 2.6 * sin(t * 6.2831853 / 6.8 + p.x * 0.035 - p.y * 0.022) + 0.5);
	}
	if (scene == 2 && p.y > 100.0 && p.y < 160.0 && p.x > 350.0 && p.x < 380.0) {
		q.x -= floor(mv * 1.4 * sin(t * 1.1 + p.y * 0.8) + 0.5);   // 灯在海面上的倒影一行行晃
	}
	vec3 c = texelFetch(bg, ivec2(clamp(q, vec2(0.5), SIZE - 0.5)), 0).rgb;
	if (scene == 2 && m.g > 0.0) {
		// 浪光：亮、中、暗三档沿水流方向来回换档，形状不动
		vec2 f = vec2(p.x * 0.085 + p.y * 0.05, p.y * 0.21);
		float n = vnoise(f + mv * t * vec2(-0.34, 0.16)) * 0.65 + vnoise(f * 2.3 + mv * t * vec2(0.22, 0.30)) * 0.35;
		vec3 hi = vec3(0.65, 0.88, 0.95);
		vec3 mi = vec3(0.45, 0.61, 0.76);
		vec3 lo = vec3(0.35, 0.44, 0.61);
		float l = c.b;
		if (l > 0.86) {
			c = n > 0.66 ? vec3(0.83, 0.96, 0.98) : (n < 0.30 ? mi : c);
		} else if (l > 0.66) {
			c = n > 0.68 ? hi : (n < 0.28 ? lo : c);
		} else {
			c = n > 0.72 ? mi : c;
		}
	}
	return c;
}

void fragment() {
	vec2 p = floor(UV * SIZE) + 0.5;
	float t = still > 0.5 ? 0.0 : time;
	float mv = still > 0.5 ? 0.0 : 1.0;
	vec3 col;
	vec4 mk = vec4(0.0);
	vec3 base = vec3(0.0);
	if (scene == 0) {
		col = texelFetch(bg, ivec2(p), 0).rgb;
	} else {
		base = plate(p, t, mv, mk);
		col = base;
		col += scene == 1 ? lamp(p, vec2(311.0, 51.0), 46.0, t, mv) : lamp(p, vec2(365.5, 50.5), 30.0, t, mv);
	}
	if (scene != 2) {
	// 光柱：从右上斜下的几条宽带，带位置 40 秒一个来回、亮度只分两档（不闪）
	float band = sin((p.x - p.y * 0.62) * 0.05 + 0.6 * sin(t * 6.2831853 / 40.0));
	float top = 1.0 - smoothstep(20.0, 170.0, p.y);
	float zone = smoothstep(150.0, 230.0, p.x) * (1.0 - smoothstep(380.0, 420.0, p.x));
	col += vec3(0.30, 0.52, 0.66) * step(0.55, band) * 0.045 * top * zone;
	// 远处鱼群：一队从左往右穿过中景，约 46 秒一趟，进出时淡入淡出
	float age = fract(t / 46.0 + 0.3);
	float sf = mv * smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.85, 1.0, age));
	for (int k = 0; k < 7; k++) {
		float id = float(k);
		vec2 fish = vec2(130.0 + id * 6.0 + mod(id, 2.0) * 3.0 + 190.0 * age, 118.0 + mod(id * 5.0, 7.0) * 2.0 + 1.5 * sin(t * 0.9 + id));
		vec2 f = floor(p) - floor(fish);
		float body = step(abs(f.y), 0.0) * step(-2.0, f.x) * step(f.x, 1.0);
		float tail = step(abs(f.y), 1.0) * step(f.x, -3.0) * step(-3.0, f.x);
		col = mix(col, vec3(0.05, 0.10, 0.13), max(body, tail) * 0.7 * sf);
	}
	}
	// 三只水母（远 → 近）：各自的游泳周期与漂移
	float c2 = mv * pulse(t + 1.7, 4.6);
	vec2 d2 = mv * vec2(3.0 * sin(t * 6.2831853 / 29.0 + 1.0), 4.0 * sin(t * 6.2831853 / 19.0));
	layer(col, j2, g2, rect2, jelly_uv(p, rect2, pose2, axis2, d2, c2, t, 2.0));
	float c1 = mv * pulse(t + 0.6, 5.2);
	vec2 d1 = mv * vec2(5.0 * sin(t * 6.2831853 / 33.0 + 2.0), 6.0 * sin(t * 6.2831853 / 21.0 + 0.5));
	layer(col, j1, g1, rect1, jelly_uv(p, rect1, pose1, axis1, d1, c1, t, 1.0));
	float c0 = mv * pulse(t, 6.0);
	vec2 d0 = mv * vec2(7.0 * sin(t * 6.2831853 / 37.0), 6.0 * sin(t * 6.2831853 / 26.0 + 1.2));
	layer(col, j0, g0, rect0, jelly_uv(p, rect0, pose0, axis0, d0, c0, t, 0.0));
	if (scene == 1 && mk.g > 0.5) {
		col = base;   // 近景礁石、水草盖在水母前面
	}
	if (scene == 2) {
		// 浪花溅起的水沫：两处撞浪的地方，慢慢升起、散开、落回
		for (int i = 0; i < 26; i++) {
			float id = float(i);
			float a = fract(t / (5.0 + 3.0 * hash(id + 3.0)) + hash(id + 11.0));
			vec2 o = i < 15 ? vec2(238.0, 158.0) : vec2(392.0, 164.0);
			vec2 s = o + vec2((hash(id + 21.0) - 0.5) * 34.0 + (hash(id + 31.0) - 0.4) * 16.0 * a, -(16.0 + 26.0 * hash(id + 41.0)) * 4.0 * a * (1.0 - a));
			vec2 dd = abs(floor(p) - floor(s));
			col = mix(col, vec3(0.62, 0.82, 0.92), step(max(dd.x, dd.y), 0.1) * 0.7 * mv * (1.0 - a));
		}
	} else {
	// 上升气泡（1 像素，偶尔 2 像素）与下落海雪（暗、慢）
	for (int i = 0; i < 16; i++) {
		float id = float(i);
		float ba = fract(t / 16.0 + hash(id + 4.0));
		vec2 b = vec2(230.0 + hash(id + 17.0) * 140.0 + 2.0 * sin(t * 0.8 + id * 1.7), 170.0 + hash(id + 29.0) * 40.0 - ba * 110.0);
		vec2 dd = abs(floor(p) - floor(b));
		float big = step(0.8, hash(id + 51.0));
		float dot_px = step(max(dd.x, dd.y), big * 0.5 + 0.1);
		float fade = smoothstep(0.0, 0.15, ba) * (1.0 - smoothstep(0.75, 1.0, ba));
		col = mix(col, vec3(0.55, 0.78, 0.86), dot_px * fade * 0.55 * mv);
	}
	for (int i = 0; i < 26; i++) {
		float id = float(i);
		float sa = fract(t / 38.0 + hash(id + 90.0));
		vec2 s = vec2(160.0 + hash(id + 61.0) * 260.0 + 3.0 * sin(t * 0.35 + id), -4.0 + sa * 200.0);
		vec2 dd = abs(floor(p) - floor(s));
		float fade = smoothstep(0.0, 0.1, sa) * (1.0 - smoothstep(0.8, 1.0, sa));
		col = mix(col, vec3(0.32, 0.46, 0.54), step(max(dd.x, dd.y), 0.1) * fade * 0.5 * mv);
	}
	}
	COLOR = vec4(col, 1.0);
}
