"""Boss 道具画小一号（docs/spec/boss.md §9「个头」）：画的时候把坐标往脚底收，格子大小和脚底位置都不变，描边照旧一个美术像素。

各 Boss 的道具脚本里：grid = zoom_grid(grid)，出每一格之前 zoom(格名, ZOOM)。ZOOM = {格名: (倍数, 脚底 x, 脚底 y)}，没写的照原样画。
"""
from sami_twin_props_gen import SS  # noqa: E402,F401  别的脚本会从 grid 所在的模块里取它

_cur = None


def zoom(name, table):
    global _cur
    _cur = table.get(name)


def zoom_grid(grid):
    def g(w, h):
        X, Y = grid(w, h)
        if _cur is None:
            return X, Y
        k, fx, fy = _cur
        return fx + (X - fx) / k, fy + (Y - fy) / k
    return g
