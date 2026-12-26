# Opens the views Blender users open, so every shader they need gets built; quits by itself.
import bpy, sys, time
views = [(t, kw) for t, kw in (
    ('SOLID', dict(color_type='MATERIAL')), ('SOLID', dict(color_type='TEXTURE', show_shadows=True, show_cavity=True, cavity_type='BOTH')),
    ('SOLID', dict(color_type='RANDOM', light='MATCAP', show_xray=True)), ('SOLID', dict(light='FLAT', show_object_outline=True, show_xray=False, use_dof=True)),
    ('WIREFRAME', {}), ('MATERIAL', {}), ('RENDERED', {}))]
st = dict(i=0, t0=time.time())
def spaces():
    for w in bpy.context.window_manager.windows:
        for a in w.screen.areas:
            if a.type == 'VIEW_3D':
                yield w, a, a.spaces.active
def step():
    i = st['i']; st['i'] += 1
    print('LOOK step', i, 'after', int(time.time() - st['t0']), 's', flush=True)
    if i == 0:
        print('LOOK engine', bpy.context.scene.render.engine, 'views', [(s.shading.type) for _, _, s in spaces()], flush=True)
        return 5.0
    i -= 1
    if i >= len(views):
        bpy.ops.wm.quit_blender(); return None
    t, kw = views[i]
    if t == 'RENDERED':
        try: bpy.context.scene.render.engine = 'BLENDER_EEVEE_NEXT'
        except Exception as e: print('LOOK', e, flush=True)
    if i == 1:
        for o in list(bpy.context.view_layer.objects)[:80]:
            try: o.select_set(True)
            except Exception: pass
    for w, a, s in spaces():
        s.shading.type = t
        for k, v in kw.items():
            try: setattr(s.shading, k, v)
            except Exception as e: print('LOOK', k, e, flush=True)
        if t in ('MATERIAL', 'RENDERED'):
            s.shading.use_scene_lights = True; s.shading.use_scene_world = (t == 'RENDERED')
        a.tag_redraw()
    print('LOOK now', t, kw, flush=True)
    return 150.0 if t in ('MATERIAL', 'RENDERED') else 8.0
bpy.app.timers.register(step, first_interval=12.0, persistent=True)
