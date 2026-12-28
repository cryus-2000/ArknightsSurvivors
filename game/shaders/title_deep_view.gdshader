// 标题页：场景铺满屏幕后的屏幕空间压暗，两个主题共用（docs/67 §13、docs/460）——四周暗角 + 左侧菜单阅读衬底；
// 手机版式「集结出发」挪到右下，br > 0 时右下角再压一块，保证主按钮文字可读。
shader_type canvas_item;

uniform float br = 0.0;
uniform float fade = 0.0;   // 开场黑幕 0–1
uniform float tall = 0.0;   // 竖屏：菜单压在亮处，左侧衬底加宽加深
// 主界面改版样片（ui/title_look，12-28）：0 = 原样；1 = 左侧整条深色底，右缘按背景的像素格网点散开；2 = 画面留全，底部一条深色底、上缘同样散开
uniform float look = 0.0;
uniform vec2 grid = vec2(428.0, 240.0);   // 背景的像素格数（网点与背景同格）

float bayer(vec2 p) {
	int x = int(p.x) & 3;
	int y = int(p.y) & 3;
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

// 0–1 的渐变压成 9 档，档与档之间用网点过渡
float dith(float v, vec2 cell) {
	float s = clamp(v, 0.0, 1.0) * 8.0;
	return (floor(s) + step(bayer(cell), fract(s))) / 8.0;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 s = SCREEN_UV;
	float vig = 0.27 * smoothstep(0.32, 0.78, length((s - 0.5) * vec2(1.0, 1.15)));
	float scrim = mix(0.59 * clamp((0.53 - s.x) / 0.53, 0.0, 1.0), 0.80 * smoothstep(0.75, 0.25, s.x) * smoothstep(0.28, 0.46, s.y), tall);
	float corner = br * 0.62 * (1.0 - smoothstep(0.0, 0.42, length((s - vec2(1.0, 1.0)) * vec2(1.0, 1.4))));
	float dark = max(max(vig, scrim), corner);
	dark = max(dark, 0.80 * smoothstep(0.885, 0.975, s.y) * smoothstep(0.50, 0.68, s.x));   // 右下声明那一行：压在浪光 / 雪地上也读得清
	if (look > 0.5) {
		vec2 cell = floor(UV * grid);
		vec2 q = s + ((cell + 0.5) / grid - UV) * vec2(dFdx(s.x) / dFdx(UV.x), dFdy(s.y) / dFdy(UV.y));   // 这一格中心在屏幕上的位置
		float base = dith((q.y - 0.855) / 0.085, cell) * 0.84 * smoothstep(0.44, 0.60, q.x);   // 右下声明那一行
		float wob = 0.012 * sin(cell.y * 0.071 + 0.6) + 0.007 * sin(cell.y * 0.19 + 2.1);   // 边缘不走直线
		if (look < 1.5) {
			dark = max(max(vig, 0.86 * dith((0.42 + wob - q.x) / 0.15, cell)), base);
		} else {
			float top = dith((0.30 - length((q - vec2(0.12, 0.10)) * vec2(0.62, 1.0))) / 0.30, cell) * 0.5;   // Logo 后面
			dark = max(max(vig, 0.88 * dith((q.y - 0.715 + wob * 0.6) / 0.085, cell)), top);
		}
	}
	vec3 col = mix(c.rgb, vec3(0.024, 0.055, 0.082), dark);
	col = mix(col, vec3(0.0, 0.005, 0.015), fade);
	COLOR = vec4(col, 1.0);
}
