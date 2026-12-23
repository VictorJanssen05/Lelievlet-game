import sys
import bpy,numpy as np
bpy.ops.wm.open_mainfile(filepath=sys.argv[1])
o=[o for o in bpy.data.objects if o.name.startswith('Face')][0]
hi=o.vertex_groups['Head'].index
for v in o.data.vertices:
    f=float(np.clip((v.co.z-1.44+max(0,-v.co.y-.05)*1.0)/.05,0,1))
    if f<=0:continue
    for g in v.groups:
        g.weight=g.weight*(1-f)+(f if g.group==hi else 0)
    if hi not in [g.group for g in v.groups]:o.vertex_groups['Head'].add([v.index],f,'REPLACE')
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2])
