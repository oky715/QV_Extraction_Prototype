"""2 m 간격으로 타설하는 옹벽. 바닥과 상부 보의 단면은 네 방향 모두 같다."""
from math import cos, sin, tau

import bpy
from mathutils import Vector, geometry

import kit
from kit import CONCRETE, CONCRETE_D, GRAPHITE, mat, node


def side(i, u, y, depth):
    """각 면을 정면에서 본 가로 위치, 높이, 중심에서의 거리."""
    return ((u, y, -depth), (depth, y, u), (-u, y, depth), (-depth, y, -u))[i]


def socket(x, z, radius=.075):
    return [(x + radius*cos(i*tau/8), z + radius*sin(i*tau/8)) for i in range(8)]


class Wall:
    def __init__(self):
        self.body = node("Body")
        self.vertices, self.faces, self.colors = [], [], []
        # 처마와 기단만 2 cm 내민다. 윗면은 칸 경계에서 수평으로 바로 잇는다.
        self.band([(0, 1.02), (.19, 1.02), (.27, 1)], [CONCRETE_D, CONCRETE_D])
        self.band([(1.84, 1), (1.9, .96), (1.98, .96), (2.04, 1.02),
                   (2.31, 1.02), (2.4, 1)],
                  [CONCRETE_D, GRAPHITE, CONCRETE_D, CONCRETE_D, CONCRETE])
        self.face([side(i, -1.02, 0, 1.02) for i in range(4)], CONCRETE_D)

    def face(self, points, color):
        # 거푸집 꺾임의 법선이 넓은 윗면으로 번지지 않도록 면마다 분리한다.
        start = len(self.vertices)
        self.vertices.extend(kit._b(p) for p in points)
        self.faces.append(range(start, len(self.vertices)))
        self.colors.append(color)

    def band(self, section, colors):
        for (y, r), (h, s), color in zip(section, section[1:], colors):
            for i in range(4):
                self.face([side(i, -r, y, r), side(i, -s, h, s),
                           side(i, s, h, s), side(i, r, y, r)], color)

    def recess(self, i, frames, colors, back):
        """입면의 사각 테두리를 차례로 안으로 밀어 넣어 실제 홈을 낸다."""
        def frame(left, right, low, high, depth):
            return [side(i, u, y, depth) for u, y in
                    [(left, low), (left, high), (right, high), (right, low)]]

        outer = frame(-1, 1, .27, 1.84, 1)
        for dims, color in zip(frames, colors):
            inner = frame(*dims)
            for j in range(4):
                self.face([outer[j-1], outer[j], inner[j], inner[j-1]], color)
            outer = inner
        self.face(outer, back)

    def roof(self, pits):
        """윗면에 인양 구멍과 떨어져 나간 자리를 판다. 외곽에는 줄눈을 두지 않는다."""
        outline = [(-1, -1), (-1, 1), (1, 1), (1, -1)]
        loops = [outline] + [ring for ring, _, _ in pits]
        points = [(x, 2.4, z) for ring in loops for x, z in ring]
        contours = [[Vector((x, -z, 0)) for x, z in ring] for ring in loops]
        for tri in geometry.tessellate_polygon(contours):
            self.face([points[k] for k in tri], CONCRETE_D)
        for rim, drop, scale in pits:
            cx, cz = (sum(a)/len(rim) for a in zip(*rim))
            high = [(x, 2.4, z) for x, z in rim]
            low = [(cx + (x-cx)*scale, 2.4-drop, cz + (z-cz)*scale) for x, z in rim]
            for j in range(len(rim)):
                self.face([high[j], high[j-1], low[j-1], low[j]], CONCRETE_D)
            self.face(low[::-1], GRAPHITE if drop > .06 else CONCRETE_D)

    def finish(self):
        mesh = bpy.data.meshes.new("Cast")
        mesh.from_pydata(self.vertices, [], self.faces)
        obj = bpy.data.objects.new("Cast", mesh)
        bpy.context.collection.objects.link(obj)
        palette = list(dict.fromkeys(self.colors))
        kit._finish(self.body, obj, (0, 0, 0), palette[0], 0, 0, (0, 0, 0))
        for color in palette[1:]:
            mesh.materials.append(mat(color))
        for poly, color in zip(mesh.polygons, self.colors):
            poly.material_index = palette.index(color)
