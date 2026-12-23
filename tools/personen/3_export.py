# Maakt assets/personen/joe/joe.gltf: "hoog" (~28k driehoeken) en "laag" (~5k, 3 vlakken, kleuren per punt) op een skelet.
import bpy,sys,numpy as np
bpy.ops.wm.open_mainfile(filepath=sys.argv[1])
def act(o):
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
def dun(o,r):
    act(o);m=o.modifiers.new('d','DECIMATE');m.ratio=r;bpy.ops.object.modifier_move_to_index(modifier='d',index=0);bpy.ops.object.modifier_apply(modifier='d')
def img(mat):
    b=[n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0].inputs['Base Color']
    if not b.links:return None
    n=b.links[0].from_node
    while n.type!='TEX_IMAGE':n=[i for i in n.inputs if i.links][0].links[0].from_node
    return n.image
hoog=[o for o in bpy.data.objects if o.type=='MESH'];arm=bpy.data.objects['Rig']
done=set()
for o in hoog:
    for m in o.data.materials:
        i=img(m)
        if m.name.startswith('Shorts') and i and i.name not in done:   # grijs, zodat elke broekkleur kan
            p=np.array(i.pixels[:]).reshape(-1,4);l=p[:,:3]@[.3,.59,.11];l=np.clip(l/np.percentile(l,90),0,1);p[:,:3]=l[:,None];i.pixels[:]=p.ravel();i.update();done.add(i.name)
laag=[]
R={'Arms_Hand':.07,'Arms_Torso':.03,'Face':.06,'Legs_Legs':.1,'Legs_Feet':.15,'Shoes':.12,'Eyes':0,'Mouth':0,'Hair':.35,'Shorts':.25,'TShirt':.35}
for o in hoog:
    r=[v for k,v in R.items() if o.name.startswith(k)][0]
    if not r:continue
    c=o.copy();c.data=o.data.copy();bpy.context.scene.collection.objects.link(c)
    m=o.data.materials[0];i=img(m);n=len(c.data.vertices);col=np.ones((n,4))
    if i:   # textuurkleur per punt
        w,h=i.size;px=np.array(i.pixels[:]).reshape(h,w,4);uv=np.zeros(len(c.data.loops)*2);c.data.uv_layers[0].data.foreach_get('uv',uv);uv=uv.reshape(-1,2)
        vi=np.zeros(len(uv),int);c.data.loops.foreach_get('vertex_index',vi);q=px[(np.clip(uv[:,1]%1*h,0,h-1)).astype(int),(np.clip(uv[:,0]%1*w,0,w-1)).astype(int),:3]
        a=np.zeros((n,3));k=np.zeros(n);np.add.at(a,vi,q);np.add.at(k,vi,1);col[:,:3]=np.where((a/np.maximum(k,1)[:,None])<=.04045,(a/np.maximum(k,1)[:,None])/12.92,(((a/np.maximum(k,1)[:,None])+.055)/1.055)**2.4)
    at=c.data.color_attributes.new('Col','FLOAT_COLOR','POINT');at.data.foreach_set('color',col.ravel());c.data.color_attributes.active_color=at
    dun(c,r)
    naam='LaagShirt' if o.name.startswith('TShirt') else 'LaagBroek' if o.name.startswith('Shorts') else 'LaagHaar' if o.name.startswith('Hair') else 'LaagHuid' if not o.name.startswith('Shoes') else 'LaagHaar'
    mm=bpy.data.materials.get(naam)
    if not mm:
        mm=bpy.data.materials.new(naam);mm.use_nodes=True;nt=mm.node_tree;v=nt.nodes.new('ShaderNodeVertexColor');v.layer_name='Col';nt.links.new(v.outputs['Color'],[x for x in nt.nodes if x.type=='BSDF_PRINCIPLED'][0].inputs['Base Color'])
    c.data.materials.clear();c.data.materials.append(mm)
    while c.data.uv_layers:c.data.uv_layers.remove(c.data.uv_layers[0])
    laag.append(c)
for o in hoog:
    for k,r in {'Arms_Hand':.5,'Arms_Torso':.3,'Face':.5,'Legs_Legs':.5,'Shoes':.7,'Eyes':.5,'Mouth':.35}.items():
        if o.name.startswith(k):dun(o,r)
bpy.ops.object.select_all(action='DESELECT')
for o in laag:o.select_set(True)
bpy.context.view_layer.objects.active=laag[0];bpy.ops.object.join();L=laag[0];L.name='Laag';L.data.name='Laag'
T=lambda o:(o.data.calc_loop_triangles(),len(o.data.loop_triangles))[1]
print('LAAG',T(L),'HOOG',sum(T(o) for o in hoog))
for i in bpy.data.images:
    if i.size[0]:
        s=1024 if i==img(bpy.data.materials['Face']) else 512
        if i.size[0]>s:i.scale(s,s)
bpy.ops.export_scene.gltf(filepath=sys.argv[2],export_format='GLTF_SEPARATE',export_yup=True,export_image_format='AUTO',export_animations=False,export_vertex_color='ACTIVE')
