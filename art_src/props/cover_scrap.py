"""전단된 옹벽 조각. 파단면을 따라 철근 두 가닥이 휘어 나왔다."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bpy
import kit
from kit import CONCRETE, CONCRETE_D, GRAPHITE, cyl, export, mat, node

body = node("Body")


def slab(rim, base, thick, slope, tone, bevel=.045):
    """윗면과 아랫면을 같은 방향으로 기울이고 파단면은 서로 다른 각도로 깎는다."""
    dx, dz = slope
    n = len(rim)
    verts = [kit._b((x, base + dx*x + dz*z + level, z))
             for level in (0, thick) for x, z in rim]
    faces = [list(range(n)), list(reversed(range(n, 2*n)))]
    for j in range(n):
        k = (j+1) % n
        faces.append((j, j+n, k+n, k))
    mesh = bpy.data.meshes.new("Fracture")
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new("Slab", mesh)
    bpy.context.collection.objects.link(obj)
    kit._finish(body, obj, (0, 0, 0), CONCRETE_D, 0, bevel, (0, 0, 0))
    mesh.materials.append(mat(tone))
    mesh.polygons[1].material_index = 1


slab([(-.87,-.48), (-.41,-.86), (.71,-.78), (.92,-.13), (.69,.69),
      (.28,.85), (-.63,.77), (-.89,.32)], 0, .48, (0, 0), CONCRETE_D, .065)
# 같은 틈의 양쪽. 큰 조각은 들리고 작은 쪽은 기울어져 주저앉았다.
slab([(-.84,-.65), (-.2,-.88), (.44,-.71), (.32,-.3), (.43,-.15),
      (-.06,.1), (-.12,.41), (-.68,.68), (-.9,.31)],
     .39, .49, (.235,-.14), CONCRETE_D, .05)
slab([(.57,-.42), (.85,-.27), (.83,.52), (.59,.86), (-.39,.73),
      (-.06,.49), (.035,.175), (.5,-.073)],
     .385, .32, (-.13,-.075), CONCRETE_D)
slab([(-.92,.54), (-.69,.45), (-.35,.83), (-.77,.91)],
     .108, .47, (.13,.04), CONCRETE, .035)
slab([(.58,-.85), (.83,-.87), (.92,-.51), (.61,-.58)],
     .12, .445, (-.1,.045), CONCRETE_D, .035)
slab([(-.29,-.84), (.23,-.925), (.59,-.69), (.31,-.46), (-.25,-.51)],
     .295, .35, (.16,.08), CONCRETE_D, .04)


def rod(a, b):
    axis = kit._b(b)-kit._b(a)
    center = tuple((i+j)/2 for i, j in zip(a, b))
    bar = cyl(body, .047, axis.length+.03, center, GRAPHITE, sides=8, bevel=0)
    bar.rotation_mode = "QUATERNION"
    bar.rotation_quaternion = axis.to_track_quat("Z", "Y")


for start, elbow, end in [
        ((-.13,.72,-.14), (.45,.91,.17), (.63,1.095,.32)),
        ((-.28,.64,.11), (.31,.84,.44), (.65,.78,.65))]:
    rod(start, elbow)
    rod(elbow, end)
export("props/cover_scrap")
