# -*- coding: utf-8 -*-
"""原作特效 prefab 拆层表（内部参照，docs/404 §6）：读 rebuild_prefab.py 导出的 <prefab>.json（层级 dump），
每个粒子层一行：延迟、寿命、尺寸、速度、发射（爆发数 / 每秒）、上限、起始色、随寿命变色 / 变大、贴图、混合、渲染方式、拖尾。
只读，不碰原作素材本体；输出 markdown 表到标准输出。

  python tools/ref_fx/prefab_table.py "<主仓库>/Claude outputs/typhon_ref" typhon_attack_01_start typhon_attack_01_trail …
  python tools/ref_fx/prefab_table.py "<目录>" --all
"""
import glob, json, os, sys

RENDER = {0: "朝镜头", 1: "拉伸", 2: "水平", 3: "竖直", 4: "网格", 5: "无"}
BLEND = {(5, 10): "透明", (5, 1): "叠加", (1, 1): "叠加", (1, 10): "预乘", (2, 0): "相乘"}


def sc(c):
    """MinMaxCurve → 文字（常数 / 区间 / 曲线）"""
    if not isinstance(c, dict):
        return "-"
    st = int(c.get("minMaxState", 0))
    s, mn = float(c.get("scalar", 0.0)), float(c.get("minScalar", 0.0))
    if st == 0:
        return "%g" % round(s, 3)
    if st == 3:
        return "%g–%g" % (round(mn, 3), round(s, 3))
    return "曲线×%g" % round(s, 3)


def col(c):
    if not isinstance(c, dict):
        return "-"
    st = int(c.get("minMaxState", 0))
    def hx(k):
        v = c.get(k, {})
        return "#%02x%02x%02x/%d%%" % (int(v.get("r", 1) * 255), int(v.get("g", 1) * 255), int(v.get("b", 1) * 255), int(v.get("a", 1) * 100))
    if st == 0:
        return hx("maxColor")
    if st == 2:
        return hx("minColor") + "~" + hx("maxColor")
    g = c.get("maxGradient", {})
    k0 = g.get("key0", {})
    return "渐变 #%02x%02x%02x" % (int(k0.get("r", 1) * 255), int(k0.get("g", 1) * 255), int(k0.get("b", 1) * 255))


def emis(ps):
    em = ps.get("EmissionModule", {})
    if not em.get("enabled", False):
        return "-"
    parts = []
    r = sc(em.get("rateOverTime"))
    if r not in ("0", "-"):
        parts.append("%s/秒" % r)
    rd = sc(em.get("rateOverDistance"))
    if rd not in ("0", "-"):
        parts.append("%s/单位距离" % rd)
    for b in em.get("m_Bursts", [])[: int(em.get("m_BurstCount", 0))]:
        parts.append("t%g×%s" % (round(float(b.get("time", 0)), 2), sc(b.get("countCurve"))))
    return " ".join(parts) or "-"


def rows(node, path, out):
    comps = node.get("comps", {})
    ps = comps.get("ParticleSystem")
    if ps and node.get("active", True):
        im = ps.get("InitialModule", {})
        rd = comps.get("ParticleSystemRenderer", {})
        mats = rd.get("mats", []) or [{}]
        m = mats[0] or {}
        fl = m.get("floats", {})
        bl = BLEND.get((int(fl.get("_SrcBlend", 5)), int(fl.get("_DstBlend", 10))), m.get("shader", "?").split("/")[-1])
        tex = ",".join(str(v) for v in (m.get("tex", {}) or {}).values()) or "-"
        mesh = rd.get("mesh") or ""
        out.append({
            "层": "/".join(path[1:]) or path[0],
            "延迟": sc(ps.get("startDelay")),
            "寿命": sc(im.get("startLifetime")),
            "尺寸": sc(im.get("startSize")),
            "速度": sc(im.get("startSpeed")),
            "发射": emis(ps),
            "上限": im.get("maxNumParticles", "-"),
            "起始色": col(im.get("startColor")),
            "变色": "是" if ps.get("ColorModule", {}).get("enabled") else "",
            "变大": "是" if ps.get("SizeModule", {}).get("enabled") else "",
            "贴图": tex + ((" / " + str(mesh)) if mesh else ""),
            "混合": bl,
            "渲染": RENDER.get(int(rd.get("m_RenderMode", 0)), "?"),
            "拖尾": "是" if ps.get("TrailModule", {}).get("enabled") else "",
            "循环": "是" if ps.get("looping") else "",
        })
    for kind, rk in (("TrailRenderer", "拖尾带"), ("MeshRenderer", "网格")):
        rr = comps.get(kind)
        if rr and node.get("active", True) and not ps:
            m = (rr.get("mats") or [{}])[0] or {}
            fl = m.get("floats", {})
            bl = BLEND.get((int(fl.get("_SrcBlend", 5)), int(fl.get("_DstBlend", 10))), str(m.get("shader", "?")).split("/")[-1])
            cs = m.get("cols", {}) or {}
            c0 = cs.get("_TintColor") or cs.get("_Color") or cs.get("_MainColor")
            chex = ("#%02x%02x%02x/%d%%" % tuple([int(float(x) * 255) for x in c0[:3]] + [int(float(c0[3]) * 100)])) if c0 else "-"
            mesh = (comps.get("MeshFilter", {}) or {}).get("m_Mesh", "")
            out.append({"层": "/".join(path[1:]) or path[0], "延迟": "-", "寿命": ("%gs" % round(float(rr.get("m_Time", 0)), 2)) if kind == "TrailRenderer" else "-",
                "尺寸": "-", "速度": "-", "发射": rk, "上限": "-", "起始色": chex, "变色": "", "变大": "",
                "贴图": ",".join(str(v) for v in (m.get("tex", {}) or {}).values()) or "-", "混合": bl, "渲染": rk, "拖尾": "是" if kind == "TrailRenderer" else "", "循环": ""})
    for k in node.get("kids", []):
        rows(k, path + [k.get("name", "?")], out)


def main():
    d = sys.argv[1]
    names = sys.argv[2:]
    if names == ["--all"]:
        names = sorted(os.path.basename(p)[:-5] for p in glob.glob(os.path.join(d, "*.json")))
    cols = ["层", "延迟", "寿命", "尺寸", "速度", "发射", "上限", "起始色", "变色", "变大", "贴图", "混合", "渲染", "拖尾", "循环"]
    for nm in names:
        p = os.path.join(d, nm + ".json")
        if not os.path.exists(p):
            continue
        doc = json.load(open(p, encoding="utf-8"))
        out = []
        rows(doc, [doc.get("name", nm)], out)
        mb = doc.get("comps", {}).get("MonoBehaviour", {})
        print("\n#### `%s`（收尾 %ss，循环 %s）\n" % (nm, mb.get("_delayToFinish", "?"), "是" if mb.get("_isLoop") else "否"))
        print("| " + " | ".join(cols) + " |")
        print("|" + "---|" * len(cols))
        for r in out:
            print("| " + " | ".join(str(r[c]) for c in cols) + " |")


if __name__ == "__main__":
    main()
