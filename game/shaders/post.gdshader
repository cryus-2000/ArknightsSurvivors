shader_type canvas_item;
// 全屏后期：辉光（bloom）、水下滤镜（色差 + 暗角 + 焦散光斑）、亮度、观感曲线（render/look，scripts/render/look.gd）、受伤红边
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float bloom = 0.0;          // 0 关；0.4 左右为标准
uniform float bloom_threshold = 0.84;
uniform float filter_on = 0.0;      // 水下滤镜开关
uniform float aberration = 1.0;     // 色差强度（像素）
uniform float vignette = 0.14;
uniform float caustics = 0.07;
uniform float brightness = 1.0;
// 观感曲线（render/look ≥ 3 / 4；缺省值 = 不改）：亮度高光软肩、黑位、暗部伽马、饱和度
uniform float shoulder = 0.0;       // >0：乘亮度后超过它的部分按指数软肩压回 1 以内（亮度 > 1 时白色不再硬截）
uniform float black_pt = 0.0;       // 黑位：减掉后重新拉伸到 0–1
uniform float toe = 1.0;            // 暗部伽马（>1 压暗部），只作用在亮度 < pivot 的像素，按亮度缩放保色相
uniform float pivot = 0.35;
uniform float sat = 0.0;            // 饱和度增量（0.1 = +10%，按鲜艳度：灰的多加、已饱和 / 高光少加）
uniform float hurt = 0.0;           // 0..1 受伤红边
uniform vec3 hurt_col = vec3(0.9, 0.08, 0.12);   // 受伤边色（主题 map json warn_tint 可改冷色：萨米雪原上红边会把白雪染粉，docs/396 §10）
uniform float desat = 0.0;
uniform bool grade_on = false;       // 主题调色表（docs/429 第 2 项，低画质路径；中高画质在 optical.gdshader 的 LUT 里）
uniform sampler2D grade_lut : filter_linear, repeat_disable;
uniform vec4 wave = vec4(0.5, 0.5, -1.0, 0.0);
uniform float wave_desat = 0.6;          // 0..1 去色（最终 Boss 击破演出）
uniform float time = 0.0;
// 失色区（10-25 拉普兰德 S3「噤声」，ob_summon._mark_draw 写）：屏幕 uv 椭圆（x 按宽高比校正、y 按 zone_ratio 压扁）内去色；
// zone_hole = 施放者本人（uv 中心 + 半径）保留颜色
uniform float zone_amt = 0.0;
uniform vec2 zone_c = vec2(0.5);
uniform float zone_r = 0.0;
uniform float zone_ratio = 0.6;
uniform vec3 zone_hole = vec3(0.5, 0.5, 0.0);
uniform bool zone_mask_on = false;
uniform sampler2D zone_mask : filter_nearest, repeat_disable;

// 引力透镜（11-07 安洁莉娜终结技黑洞版，ult/an_fine = 2；ult_an_fine.gd lens_tick 写）：lens.xy 屏幕 uv 中心、z 视界半径（屏高为单位）、w 强度 0..1；
// lens2.x 透镜外缘（视界半径的倍数）、lens2.y 旋转（弧度，越靠近视界越大）。视界以内不扭（黑影与盘前沿是世界层画的）
uniform vec4 lens = vec4(0.5, 0.5, 0.0, 0.0);
uniform vec2 lens2 = vec2(6.0, 0.9);

vec2 lens_uv(vec2 uv, vec2 px) {
	float asp = px.y / px.x;
	vec2 d = vec2((uv.x - lens.x) * asp, uv.y - lens.y);
	float r = length(d);
	float rh = lens.z;
	float ro = rh * lens2.x;
	if (r <= rh || r >= ro) {
		return uv;
	}
	float f = smoothstep(rh, rh * 1.25, r) * (1.0 - smoothstep(ro * 0.55, ro, r)) * lens.w;
	float q = rh / r;
	float rs = r + rh * 1.6 * q * f;                 // 往外取样：外面的地面被挤进视界周围一圈（爱因斯坦环的观感）
	float th = atan(d.y, d.x) + lens2.y * q * q * f;   // 靠近视界被拖着转
	vec2 s = vec2(cos(th), sin(th)) * rs;
	return vec2(lens.x + s.x / asp, lens.y + s.y);
}

// 空间冲击波 + 沿裂纹错位（11-23 提丰终结技「冰原的影子」，fx_pxplane_ty._post_tick 每帧写；docs/404 §8.6）：
// shock[i] xy 屏幕 uv 圆心、z 半径（屏高为单位）、w 推开量（屏高为单位）——一圈透明的波往外扩，经过的地方背景被往外推一下（折射），波峰略提亮；
// slip[i] xy 屏幕 uv 上一点、z 裂纹方向（弧度）、w 错位像素——裂纹一侧 slip_band 宽内的画面顺着裂纹滑开（镜子碎了的错位）
uniform vec4 shock[8];
uniform int shock_n = 0;
uniform vec4 slip[6];
uniform int slip_n = 0;
uniform float slip_band = 0.14;

vec2 shock_uv(vec2 uv, vec2 px, out float crest) {
	float asp = px.y / px.x;
	vec2 o = vec2(0.0);
	crest = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= shock_n) {
			break;
		}
		vec4 s = shock[i];
		vec2 d = vec2((uv.x - s.x) * asp, uv.y - s.y);
		float r = length(d);
		float th = atan(d.y, d.x);
		float fi = float(i);
		float rz = s.z * (1.0 + 0.07 * sin(th * 3.0 + fi * 1.7) + 0.045 * sin(th * 7.0 - fi * 2.3));   // 半径随角度抖：不是一个正圆
		float band = s.z * 0.22 + 0.012;
		float x = (r - rz) / band;
		if (abs(x) < 1.0 && r > 0.0001) {
			float f = sin(x * 3.14159) * (1.0 - abs(x));
			vec2 n = d / r;
			o -= n * f * s.w;
			float seg = step(0.5, fract(sin(floor(th * 2.6 + fi * 3.1) * 12.9898 + fi) * 43758.5453));   // 波峰提亮只留一半的角度段，断开
			crest += max(0.0, 1.0 - abs(x + 0.3) * 7.0) * min(s.w, 0.03) * 5.0 * seg;   // 只描一条细边
		}
	}
	return uv + vec2(o.x / asp, o.y);
}

vec2 slip_uv(vec2 uv, vec2 px) {
	float asp = px.y / px.x;
	vec2 o = vec2(0.0);
	for (int i = 0; i < 6; i++) {
		if (i >= slip_n) {
			break;
		}
		vec4 s = slip[i];
		vec2 dir = vec2(cos(s.z), sin(s.z));
		vec2 nrm = vec2(-dir.y, dir.x);
		vec2 d = vec2((uv.x - s.x) * asp, uv.y - s.y);
		float side = dot(d, nrm);
		float along = dot(d, dir);
		if (side > 0.0 && side < slip_band && abs(along) < 0.28) {
			float k = (1.0 - side / slip_band) * (1.0 - smoothstep(0.16, 0.28, abs(along)));
			o += vec2(dir.x / asp, dir.y) * s.w * px.y * step(0.15, k);
		}
	}
	return uv + o;
}

// 玻璃碎片（11-23 提丰终结技「空间碎裂」第三版）：冲击点周围一片画面按角度切 7 刀、按距离切 3 圈（刀口角度 / 半径随机抖），
// 每块碎片各自错开、亮度冷暖略不同，缝是白色细亮线（冷却转紫）；shard.xy 屏幕 uv 中心、z 半径（屏高）、w 进度 0..1（< 0 关）；shard_seed 每次不同
uniform vec4 shard = vec4(0.5, 0.5, 0.0, -1.0);
uniform float shard_seed = 0.0;
uniform vec3 shard_grid = vec3(0.0, 0.0, 2.0);   // 美术像素格：xy 世界原点在窗口里的像素坐标、z 一格多少窗口像素

float shard_h(float x) {
	return fract(sin(x * 12.9898 + shard_seed * 78.233) * 43758.5453);
}

// 玻璃碎片 v4（11-23 用户「太规整，参考 AE 的碎裂」）：泰森多边形碎片，越靠冲击点越碎（极坐标压缩：p = 方向 × (r/R)^0.55 × 4.5），
// 先裂（白缝）→ 每块各自往外飞、转、缩（像往镜头外翻）→ 碎片之间露出背后的虚空（深紫黑）→ 末段淡回原画面。
// shard.xy 屏幕 uv 中心、z 半径（屏高）、w 进度 0..1（< 0 关）；shard_seed 每次不同
vec2 vor_h(vec2 c) {
	return fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3))) + shard_seed * 13.1) * 43758.5453);
}

vec2 sh_P(vec2 d, float R) {
	float r = length(d);
	if (r < 0.00001) {
		return vec2(0.0);
	}
	return d / r * pow(r / R, 0.55) * 4.5;
}

vec2 sh_D(vec2 p, float R) {
	float l = length(p);
	if (l < 0.00001) {
		return vec2(0.0);
	}
	return p / l * pow(l / 4.5, 1.0 / 0.55) * R;
}

// 点 p（碎片空间）落在哪一格，返回格坐标；e = 离最近边的距离（碎片空间）
vec2 vor_cell(vec2 p, out float e) {
	vec2 g = floor(p);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 best = g;
	vec2 bs = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = g + vec2(float(x), float(y));
			vec2 s = c + 0.1 + 0.8 * vor_h(c);
			float dd = dot(p - s, p - s);
			if (dd < d1) {
				d2 = d1;
				d1 = dd;
				best = c;
				bs = s;
			} else if (dd < d2) {
				d2 = dd;
			}
		}
	}
	e = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = g + vec2(float(x), float(y));
			if (c == best) {
				continue;
			}
			vec2 s = c + 0.1 + 0.8 * vor_h(c);
			vec2 m = (bs + s) * 0.5;
			vec2 n = normalize(s - bs);
			e = min(e, dot(m - p, n));
		}
	}
	return best;
}

vec2 shard_uv(vec2 uv, vec2 px, out float edge, out float tint, out float gap, out vec3 vcol) {
	edge = 0.0;
	tint = 0.0;
	gap = 0.0;
	vcol = vec3(0.0);
	float asp = px.y / px.x;
	// 对齐美术像素格：整格算一次（碎片、缝、虚空都是一格一格的硬边）
	float cg = max(shard_grid.z, 1.0);
	vec2 res2 = 1.0 / px;
	vec2 pp = floor((uv * res2 - shard_grid.xy) / cg) * cg + shard_grid.xy + cg * 0.5;
	vec2 uq = pp * px;
	vec2 d = vec2((uq.x - shard.x) * asp, uq.y - shard.y);
	float R = shard.z;
	float t = shard.w;
	float r = length(d);
	if (t < 0.0 || R <= 0.0 || r > R * 1.6) {
		return uv;
	}
	if (t < 0.1 && r > R * t / 0.099) {
		return uv;   // 炸开前：裂纹从中心往外长，长到哪裂到哪
	}
	float fx = clamp((t - 0.1) / 0.8, 0.0, 1.0);
	float fly = 1.0 - pow(1.0 - fx, 3.0);   // 炸开：冲击帧那一拍最快，往外飞出去（11-23 用户：别慢慢掉）
	vec2 G = vec2(0.0, 0.04 * fx * fx);     // 一点点重力，只让弧线不死直
	float back = smoothstep(0.6, 0.95, t);   // 末段淡回原画面（空间合上）
	vec2 dn = r > 0.00001 ? d / r : vec2(1.0, 0.0);
	float avg = 0.2 * fly * (0.6 + 0.6 * min(r / R, 1.0));   // 平均外飞量：反查时先退回去（越外圈飞得越远）
	vec2 pc = sh_P((d - G) / (1.0 + avg * 1.6 / max(R, 0.001)) - dn * avg * 0.35, R);
	vec2 gc = floor(pc);
	bool hit = false;
	vec2 q = d;
	float hh = 0.0;
	float hrot = 0.0;
	float bev = 0.0;
	float ecell = cg * px.y;   // 一格在屏高单位里多宽
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			if (hit) {
				continue;
			}
			vec2 vcell = gc + vec2(float(x), float(y));
			vec2 sp = vcell + 0.1 + 0.8 * vor_h(vcell);
			float live = length(sp) > 4.5 ? 0.0 : 1.0;
			vec2 c = sh_D(sp, R);
			vec2 hv = vor_h(vcell + 37.0);
			float rc = length(c) / R;
			vec2 dir = length(c) > 0.00001 ? c / length(c) : vec2(1.0, 0.0);
			vec2 T = (dir * fly * (0.12 + 0.18 * hv.x) * (0.6 + 0.6 * rc) + G * (0.8 + 0.4 * hv.y)) * live;   // 按方向往外炸，外圈更远
			float rot = (hv.y - 0.5) * 4.0 * fly * live;    // 飞出去时转起来
			float sc = 1.0 + (0.15 + 0.25 * hv.x) * fly * live;   // 迎着镜头飞：略变大
			vec2 v = (d - c - T) / max(sc, 0.05);
			float cr = cos(-rot);
			float sr = sin(-rot);
			vec2 qq = c + vec2(cr * v.x - sr * v.y, sr * v.x + cr * v.y);
			float e0;
			vec2 qc = vor_cell(sh_P(qq, R), e0);
			if (qc == vcell) {
				hit = true;
				q = qq;
				hh = hv.x;
				hrot = rot;
				float rq = max(length(qq) / R, 0.02);
				float k = 4.5 * 0.55 * pow(rq, -0.45) / R;
				float ecl = e0 / max(k, 0.0001) / ecell;   // 离边几格
				float crack = step(ecl, 0.75) * (1.0 - smoothstep(0.08, 0.25, t));   // 刚裂：缝一格白
				float on = smoothstep(0.08, 0.14, t) * live;
				float rim1 = step(ecl, 0.85);                     // 厚度：外沿一格亮边
				float rim2 = step(ecl, 1.85) * (1.0 - rim1);      // 往里一格暗边
				float glint = max(0.0, sin(rot * 2.0 + hv.y * 6.28));
				edge = max(crack * live, rim1 * (0.5 + 0.5 * glint) * on);
				bev = rim2 * 0.3 * on;
			}
		}
	}
	if (!hit) {
		float eo;
		vec2 oc = vor_cell(sh_P(d, R), eo);
		vec2 osp = oc + 0.1 + 0.8 * vor_h(oc);
		if (length(osp) <= 4.5) {   // 只在原来碎掉的那几块里露虚空：边是碎片轮廓，不是一个圆
			gap = 1.0 - back;   // 碎片飞开后露出背后的虚空
			// 虚空有纵深：极暗的紫色星云（慢慢漂、比碎片慢）+ 远处几点星光（视差更小）
			vec2 nq = d / R * 3.0 + vec2(0.0, -0.25 * fx) + vec2(shard_seed * 0.37, shard_seed * 0.71);
			vec2 ni = floor(nq);
			vec2 nf = fract(nq);
			nf = nf * nf * (3.0 - 2.0 * nf);
			float n00 = shard_h(dot(ni, vec2(1.0, 57.0)));
			float n10 = shard_h(dot(ni + vec2(1.0, 0.0), vec2(1.0, 57.0)));
			float n01 = shard_h(dot(ni + vec2(0.0, 1.0), vec2(1.0, 57.0)));
			float n11 = shard_h(dot(ni + vec2(1.0, 1.0), vec2(1.0, 57.0)));
			float neb = mix(mix(n00, n10, nf.x), mix(n01, n11, nf.x), nf.y);
			neb = floor(neb * 4.0) / 4.0;   // 分 4 阶，像素风的硬分层
			vec3 deep = vec3(0.025, 0.012, 0.06);
			vcol = deep + vec3(0.07, 0.03, 0.13) * neb * (1.0 - 0.6 * r / R);
			vec2 sg = floor((d - vec2(0.0, -0.1 * fx)) / (ecell * 3.0));
			float st = shard_h(dot(sg, vec2(12.9, 78.2)) + 3.3);
			if (st > 0.985) {
				vcol = mix(vec3(0.85, 0.8, 1.0), vec3(0.55, 0.42, 0.9), shard_h(st * 91.0));
			}
		}
		return uv;
	}
	tint = ((hh - 0.5) * 0.14 + 0.16 * sin(hrot * 1.7 + hh * 4.0) * fly - bev) * (1.0 - back);
	edge *= 1.0 - back;
	vec2 res = mix(d, q, 1.0 - back);
	// 取样点也对齐像素格（碎片里的画面整格搬，不出亚像素糊）
	vec2 suv = vec2(shard.x + res.x / asp, shard.y + res.y);
	vec2 sp2 = floor((suv * res2 - shard_grid.xy) / cg) * cg + shard_grid.xy + cg * 0.5;
	return sp2 * px + (uv - uq);
}




vec3 sample_rgb(vec2 uv) {
	return texture(screen_tex, uv).rgb;
}

// 反色 / 去色波（逻各斯时停，ult/lg_invert_wave）：圆心 wave.xy（屏幕 uv）、半径 wave.z（屏高为单位）的一圈反色环往外扩，环内去色
vec3 wave_fx(vec3 c, vec2 uv, vec2 px) {
	float asp = px.y / px.x;
	float d = length(vec2((uv.x - wave.x) * asp, uv.y - wave.y));
	float band = 1.0 - smoothstep(0.0, 0.07, abs(d - wave.z));
	float inside = 1.0 - smoothstep(wave.z - 0.03, wave.z, d);
	c = mix(c, vec3(dot(c, vec3(0.299, 0.587, 0.114))), inside * wave_desat);
	return mix(c, clamp(vec3(1.0) - c, 0.0, 1.0), band * 0.85 * wave.w);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	if (lens.w > 0.001 && lens.z > 0.0) {
		uv = lens_uv(uv, SCREEN_PIXEL_SIZE);
	}
	float shock_crest = 0.0;
	if (shock_n > 0) {
		uv = shock_uv(uv, SCREEN_PIXEL_SIZE, shock_crest);
	}
	if (slip_n > 0) {
		uv = slip_uv(uv, SCREEN_PIXEL_SIZE);
	}
	float sh_e = 0.0;
	float sh_t = 0.0;
	float sh_g = 0.0;
	vec3 sh_v = vec3(0.0);
	if (shard.w >= 0.0) {
		uv = shard_uv(uv, SCREEN_PIXEL_SIZE, sh_e, sh_t, sh_g, sh_v);
	}
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	vec3 col;
	if (filter_on > 0.5 && aberration > 0.01) {
		// 色差：越靠边越明显，红蓝向外偏移
		vec2 off = c * r2 * aberration * 5.0 * SCREEN_PIXEL_SIZE;
		col.r = texture(screen_tex, uv + off).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - off).b;
	} else {
		col = sample_rgb(uv);
	}
	if (bloom > 0.001) {
		// 用屏幕纹理的 mip 链做廉价大范围模糊，只取亮部
		vec3 b = vec3(0.0);
		// 只用较大的 mip：光晕铺得开，但不会糊在人物轮廓上
		b += textureLod(screen_tex, uv, 3.0).rgb * 0.45;
		b += textureLod(screen_tex, uv, 4.0).rgb * 0.35;
		b += textureLod(screen_tex, uv, 5.0).rgb * 0.20;
		vec3 bright = max(b - vec3(bloom_threshold), vec3(0.0)) / (1.0 - bloom_threshold);
		col += bright * bloom;
	}
	if (filter_on > 0.5) {
		// 焦散：两层缓慢流动的波纹，只在中等亮度区域微微提亮
		vec2 p = uv * vec2(9.0, 5.0);
		float w1 = sin(p.x * 1.7 + time * 0.9 + sin(p.y * 1.3 + time * 0.7) * 1.5);
		float w2 = sin(p.y * 2.1 - time * 0.8 + sin(p.x * 0.9 - time * 0.5) * 1.5);
		float ca = pow(max(0.0, (w1 + w2) * 0.5), 3.0);
		float lum = dot(col, vec3(0.3, 0.5, 0.2));
		col += vec3(0.4, 0.8, 1.0) * ca * caustics * smoothstep(0.02, 0.25, lum);
		// 暗角
		col *= 1.0 - r2 * vignette * 2.0;
	}
	if (shoulder > 0.001 && brightness > shoulder + 0.01) {
		// 软肩：x·b 在 shoulder 以下原样，以上按指数曲线压，输入 1 恰好落到 1（高光层次保留，不再整片截白）
		vec3 x = col * brightness;
		float k = 2.5 / (brightness - shoulder);
		float n = 1.0 - exp(-k * (brightness - shoulder));
		vec3 y = shoulder + (1.0 - shoulder) * (1.0 - exp(-k * max(x - shoulder, vec3(0.0)))) / n;
		col = mix(x, y, step(vec3(shoulder), x));
	} else {
		col *= brightness;
	}
	if (black_pt > 0.0001) {
		col = max(col - vec3(black_pt), vec3(0.0)) / (1.0 - black_pt);
	}
	if (toe > 1.001 || sat > 0.001 || sat < -0.001) {
		float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
		if (toe > 1.001 && l > 0.0001 && l < pivot) {
			col *= pivot * pow(l / pivot, toe) / l;
			l = dot(col, vec3(0.2126, 0.7152, 0.0722));
		}
		// 饱和度按「鲜艳度」加：本来就饱和的、接近截顶的像素少加（不把高光推到截白）
		float mx = max(col.r, max(col.g, col.b));
		float s0 = mx > 0.0001 ? (mx - min(col.r, min(col.g, col.b))) / mx : 0.0;
		float amt = sat * (1.0 - s0) * (1.0 - smoothstep(0.75, 1.0, mx));
		col = max(mix(vec3(l), col, 1.0 + amt), vec3(0.0));
	}
	if (grade_on) {
		vec3 c = clamp(col, 0.0, 1.0);
		float b = c.b * 15.0;
		float b0 = floor(b);
		vec2 px = vec2(1.0 / 256.0, 1.0 / 16.0);
		vec2 uv0 = vec2((b0 * 16.0 + c.r * 15.0 + 0.5) * px.x, (c.g * 15.0 + 0.5) * px.y);
		vec2 uv1 = vec2((min(b0 + 1.0, 15.0) * 16.0 + c.r * 15.0 + 0.5) * px.x, uv0.y);
		col = mix(texture(grade_lut, uv0).rgb, texture(grade_lut, uv1).rgb, b - b0);
	}
	if (desat > 0.001) {
		col = mix(col, vec3(dot(col, vec3(0.299, 0.587, 0.114))), desat);
	}
	if (wave.z > 0.0) {
		col = wave_fx(col, uv, SCREEN_PIXEL_SIZE);
	}
	if (zone_amt > 0.001 && zone_r > 0.0001) {
		float asp = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
		vec2 dz = vec2((uv.x - zone_c.x) * asp, (uv.y - zone_c.y) / zone_ratio);
		float f = 1.0 - smoothstep(zone_r * 0.9, zone_r, length(dz));
		if (zone_mask_on) {
			f *= 1.0 - texture(zone_mask, uv).a;
		}
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, clamp(vec3(l) * 1.35 + vec3(0.06), 0.0, 1.0) * vec3(0.84, 0.93, 1.08), f * zone_amt);   // 冷银偏蓝（用户 10-25）：去色 + 提亮 + 冷调
	}
	if (sh_g > 0.001) {   // 碎片飞开后露出的虚空：深紫黑
		col = mix(col, sh_v, sh_g);
	}
	if (sh_e > 0.001 || abs(sh_t) > 0.001) {   // 玻璃碎片：每块明暗冷暖略不同，缝是白亮线（冷却转紫）
		col *= 1.0 + sh_t;
		col = mix(col, col * vec3(0.86, 0.9, 1.18), min(abs(sh_t) * 3.0, 0.6));   // 明暗差都往冷（蓝紫）偏，暗面不发绿
		col = mix(col, mix(vec3(1.0, 0.97, 1.0), vec3(0.72, 0.58, 1.0), clamp(shard.w * 2.2, 0.0, 1.0)), sh_e);
	}
	if (shock_crest > 0.001) {
		col += vec3(0.78, 0.7, 1.0) * min(shock_crest, 0.12);   // 波峰一线冷紫白（空间被推开的那条边）
	}
	if (hurt > 0.001) {
		float edge = smoothstep(0.12, 0.5, r2);
		col = mix(col, hurt_col, edge * hurt * 0.75);
	}
	COLOR = vec4(col, 1.0);
}
