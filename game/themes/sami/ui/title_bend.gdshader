// 萨米标题页前景：雪枝 / 枯草按「枝根为锚」弯曲（11-25 退回改：整层不许平移）。
// 雪枝：从画面左外的树干横伸出来，根在左边沿外 trunk_x。离树干越远越软：竖向位移 = bough × w，w = (离树干距离 / reach)^1.7，
//       再带一点横向（枝梢上下摆时也略往回收）——根部几乎不动、枝梢摆得最多；
// 枯草：根在下沿，横向剪切，随离地高度平方增大。位移取整到美术像素（像素画不出半格）。
shader_type canvas_item;

uniform vec2 size = vec2(656.0, 372.0);   // 图层美术像素
uniform float trunk_x = -40.0;            // 树干（层坐标 x，美术像素）
uniform float reach = 440.0;              // 树干到最远枝梢的水平距离
uniform float bough = 0.0;                // 枝梢竖向位移（美术像素，GDScript 每帧给：慢摆 + 阵风）
uniform float grass = 0.0;                // 草梢横移（美术像素）
uniform float grass_x0 = 0.55;            // 草所在区域（层宽 / 高比例）
uniform float grass_y0 = 0.45;

void fragment() {
	vec2 p = floor(UV * size) + 0.5;
	vec2 src = p;
	vec2 g = p / size;
	if (g.x > grass_x0 && g.y > grass_y0) {
		float h = clamp((size.y - p.y) / (size.y * (1.0 - grass_y0)), 0.0, 1.0);
		src.x -= round(grass * h * h);
	} else {
		float w = pow(clamp((p.x - trunk_x) / reach, 0.0, 1.0), 1.7);
		src.y -= round(bough * w);
		src.x += round(bough * w * w * 0.35);
	}
	COLOR = texture(TEXTURE, src / size);
}
