import bpy, bmesh, json, os, math
import sys
if not bpy.app.background or "--" not in sys.argv:
    raise RuntimeError("Ejecuta Blender en segundo plano e indica el directorio de salida tras --")
out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
# Shaped salt-worn plank, chamfered on all edges.
profile=[(-.5,-.5),(.5,-.5),(.5,.385),(.37,.45),(.16,.472),(.12,.438),(.085,.479),(-.22,.5),(-.47,.456)]
mesh=bpy.data.meshes.new("Brastos")
n=len(profile)
mesh.from_pydata([(x,y,z) for y in [-.10,.10] for x,z in profile], [], [list(range(n)),list(range(2*n-1,n-1,-1))]+[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)])
bm=bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
bmesh.ops.bevel(bm,geom=list(bm.edges),offset=0.018,segments=1,affect='EDGES')
bmesh.ops.triangulate(bm,faces=list(bm.faces))
with open(os.path.join(out,'plank.json'),'w') as f:
    json.dump([[round(c,5) for c in (v.co.x,v.co.z,-v.co.y)] for face in bm.faces for v in reversed(face.verts)],f)
bm.free()
# Post with tarred iron clamps, twisted rope and a rough wood surface
def mat(name, color, rough=.78, wood=False):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    nd=m.node_tree.nodes
    link=m.node_tree.links.new
    s=nd.get("Principled BSDF")
    s.inputs["Base Color"].default_value=(*color,1)
    s.inputs["Roughness"].default_value=rough
    if wood:
        v=nd.new('ShaderNodeTexCoord')
        noise=nd.new('ShaderNodeTexNoise')
        scale=nd.new('ShaderNodeVectorMath')
        scale.operation='MULTIPLY'
        scale.inputs[1].default_value=(8,8,2)
        link(v.outputs['Generated'],scale.inputs[0])
        link(scale.outputs[0],noise.inputs[0])
        noise.inputs['Scale'].default_value=2.3
        ramp=nd.new('ShaderNodeValToRGB')
        ramp.color_ramp.elements[0].position=.35
        ramp.color_ramp.elements[0].color=(.065,.024,.01,1)
        ramp.color_ramp.elements[1].position=.7
        ramp.color_ramp.elements[1].color=(.53,.29,.12,1)
        link(noise.outputs[0],ramp.inputs[0])
        link(ramp.outputs[0],s.inputs[0])
    return m
def cylinder(z,r,h,m):
    bpy.ops.mesh.primitive_cylinder_add(vertices=10,radius=r,depth=h,location=(0,0,z))
    ob=bpy.context.object
    ob.data.materials.append(m)
    mod=ob.modifiers.new(name="Wear",type='BEVEL')
    mod.width=.022
    mod.segments=2
wood=mat('Cedar',(.25,.125,.045),wood=True)
iron=mat('Iron',(.07,.08,.08),.36)
hemp=mat('Hemp',(.46,.252,.093))
cylinder(0,.39,4,wood)
for z in (-1.71,1.79,-.85): cylinder(z,.413,.14,iron)
for offset in (0, math.pi):
    c=bpy.data.curves.new("Twist",'CURVE')
    c.dimensions='3D'
    c.bevel_depth=.046
    c.bevel_resolution=2
    spline=c.splines.new('POLY')
    spline.points.add(450)
    for i,pt in enumerate(spline.points):
        angle=i*math.pi/75
        phase=angle*11+offset
        r=.46+.034*math.cos(phase)
        pt.co=(r*math.cos(angle),r*math.sin(angle),.84+i*.00145+.034*math.sin(phase),1)
    ob=bpy.data.objects.new('Twine',c)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(hemp)
scene=bpy.context.scene
def aim(o):
    o.rotation_euler=(-o.location).to_track_quat('-Z','Y').to_euler()
for xyz,power,tint in [((3,-4,6),790,(1,.82,.59)),((-3,2,4),920,(1,.77,.43)),((-2,-4,1),155,(.57,.78,1))]:
    bpy.ops.object.light_add(type='AREA',location=xyz)
    ob=bpy.context.object
    ob.data.energy=power
    ob.data.size=3
    ob.data.color=tint
    aim(ob)
bpy.ops.object.camera_add(location=(0,-10,1.2))
scene.camera=bpy.context.object
aim(scene.camera)
scene.camera.data.type='ORTHO'
scene.camera.data.ortho_scale=4.18
scene.render.engine='CYCLES'
scene.cycles.samples=12
scene.cycles.use_denoising=False
scene.render.resolution_x=96
scene.render.resolution_y=320
scene.render.resolution_percentage=100
scene.render.film_transparent=True
scene.render.filepath=os.path.join(out,'acrobatics-post.png')
bpy.ops.render.render(write_still=True)
