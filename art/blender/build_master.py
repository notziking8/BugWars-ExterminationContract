# Assemble every enemy .blend into one master project, lined up in a row on a studio floor,
# and render a group shot. Usage: python build_master.py <dir containing <Name>/<Name>.blend> <out.blend>
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bw_kit as K
from bw_kit import V, bpy

ORDER = [("SwarmStinger", 6), ("HunterStalker", 11), ("ToxicHiveStalker", 9), ("AcidBrute", 12), ("ArmoredBeetle", 16), ("Broodmother", 40)]


def main(src, out):
    K.reset()
    x = 0.0
    for name, width in ORDER:
        path = os.path.join(src, name, name + ".blend")
        if not os.path.exists(path):
            print("missing", path)
            continue
        with bpy.data.libraries.load(path, link=False) as (data_from, data_to):
            data_to.collections = [c for c in data_from.collections if c == "COL_" + name]
        for col in data_to.collections:
            bpy.context.scene.collection.children.link(col)
            x += width / 2
            for ob in col.objects:
                if ob.parent is None:
                    ob.location.x += x
            x += width / 2 + 3
    K.studio([], 40)
    cx = x / 2
    bpy.ops.wm.save_as_mainfile(filepath=out)
    K.render_views("BugWars_Enemies", os.path.dirname(out), V((cx, -2, 5)), x * 0.42,
                   views={"lineup": (-0.25, -1, 0.3)}, res=(1800, 700), samples=40)
    print("saved", out)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
