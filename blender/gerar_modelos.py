"""Gera os modelos 3D do jogo (lutadores animados e objetos da cidade).

Uso: blender --background --python blender/gerar_modelos.py
Os arquivos .glb vao para jogo/modelos/.
"""
import math
import os
import sys

import bpy
from mathutils import Euler, Matrix, Vector

SAIDA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "jogo", "modelos")
MATERIAIS = {}


def limpar():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATERIAIS.clear()


def material(cor):
    if cor not in MATERIAIS:
        m = bpy.data.materials.new("c_%02x%02x%02x" % tuple(int(c * 255) for c in cor))
        m.use_nodes = True
        bsdf = m.node_tree.nodes["Principled BSDF"]
        linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in cor]
        bsdf.inputs["Base Color"].default_value = (*linear, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.9
        MATERIAIS[cor] = m
    return MATERIAIS[cor]


def finalizar(obj, cor, suave=True):
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj.data.materials.append(material(cor))
    if suave:
        for p in obj.data.polygons:
            p.use_smooth = True
    return obj


def bola(pos, raio, cor, escala=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=raio, location=pos)
    o = bpy.context.object
    o.scale = escala
    return finalizar(o, cor)


def tubo(a, b, r1, r2, cor, lados=10, suave=True):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=lados, radius1=r1, radius2=r2, depth=d.length, location=(a + b) / 2)
    o = bpy.context.object
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    return finalizar(o, cor, suave)


def caixa(pos, tam, cor, chanfro=0.03, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    o = bpy.context.object
    o.scale = tam
    o.rotation_euler = rot
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if chanfro > 0:
        mod = o.modifiers.new("chanfro", "BEVEL")
        mod.width = chanfro
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier="chanfro")
    o.data.materials.append(material(cor))
    return o


def juntar(objs, nome):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.object
    o.name = nome
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def exportar(nome, animado=False):
    os.makedirs(SAIDA, exist_ok=True)
    args = dict(filepath=os.path.join(SAIDA, nome + ".glb"), export_format="GLB", export_yup=True,
                export_animations=animado)
    if animado:
        args["export_animation_mode"] = "NLA_TRACKS"
        args["export_force_sampling"] = True
        args["export_vertex_color"] = "ACTIVE"
    bpy.ops.export_scene.gltf(**args)


# ---------------------------------------------------------------- lutadores

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from lutadores import abrir, animar, armadura, modelar  # noqa: E402


def com_peso(obj, osso):
    grupo = obj.vertex_groups.new(name=osso)
    grupo.add(range(len(obj.data.vertices)), 1.0, "REPLACE")


def lutador(nome, p):
    limpar()
    bpy.context.scene.render.fps = 30
    partes = modelar(p, material)
    for osso, obj in partes:
        if osso:
            com_peso(obj, osso)
    malha = juntar([o for _, o in partes], "Corpo")
    mod = malha.modifiers.new("normais", "WEIGHTED_NORMAL")  # faces planas, só os cantos arredondados
    mod.keep_sharp = False
    bpy.context.view_layer.objects.active = malha
    bpy.ops.object.modifier_apply(modifier="normais")
    x = -0.412 - 0.42 * 0.6 * (p["massa"] - 1)
    dedo = juntar([tubo(abrir("mao_R", (x, -0.025, 0.72)), abrir("mao_R", (x, -0.025, 0.56)), 0.026, 0.023,
                        p["pele"])], "Dedo")
    com_peso(dedo, "mao_R")
    arm = armadura()
    for m in (malha, dedo):
        m.parent = arm
        m.modifiers.new("esqueleto", "ARMATURE").object = arm
    animar(arm)
    for t in arm.animation_data.nla_tracks:
        t.mute = False
    print("TRIANGULOS", nome, sum(len(f.vertices) - 2 for f in malha.data.polygons))
    exportar("lutador_" + nome, True)


PELE_A, PELE_B, PELE_C = (0.83, 0.63, 0.51), (0.54, 0.36, 0.27), (0.82, 0.62, 0.49)
PRETO, BRANCO = (0.07, 0.06, 0.08), (0.90, 0.90, 0.88)

LUTADORES = {
    "heroi": dict(boca="sorriso", massa=1.0, traje="moletom", pele=PELE_C, roupa=(0.14, 0.15, 0.18), calca=(0.10, 0.11, 0.14),
                  detalhe=(0.70, 0.12, 0.10), cabelo=PRETO, estilo="franja", bota=(0.62, 0.10, 0.10)),
    "tico": dict(bravo=-0.12, massa=0.86, traje="uniforme", pele=PELE_A, roupa=BRANCO, calca=(0.13, 0.16, 0.27),
                 detalhe=(0.55, 0.10, 0.12), cabelo=(0.36, 0.22, 0.12), estilo="tigela", bota=(0.16, 0.12, 0.10)),
    "nara": dict(boca="sorriso", massa=0.86, traje="jaqueta", pele=PELE_B, roupa=(0.36, 0.15, 0.40), calca=(0.11, 0.11, 0.13),
                 camisa=(0.10, 0.10, 0.11), detalhe=(0.80, 0.35, 0.55), cabelo=(0.66, 0.20, 0.38), estilo="longo",
                 bota=(0.85, 0.83, 0.80)),
    "brutus": dict(bravo=0.34, massa=1.26, traje="regata", pele=PELE_A, roupa=(0.11, 0.11, 0.12), calca=(0.29, 0.27, 0.19),
                   detalhe=(0.45, 0.10, 0.08), cabelo=(0.24, 0.15, 0.09), barba=True, bota=(0.22, 0.16, 0.10)),
    "zeca": dict(boca="dentes", massa=1.02, traje="jaqueta", pele=PELE_C, roupa=(0.09, 0.33, 0.38), calca=(0.19, 0.24, 0.34),
                 camisa=BRANCO, detalhe=PRETO, cabelo=(0.83, 0.70, 0.40), estilo="topete", bota=(0.88, 0.88, 0.86)),
    "vulcano": dict(bravo=0.36, boca="dentes", massa=1.17, traje="nu", pele=PELE_B, roupa=PELE_B, calca=(0.42, 0.07, 0.05),
                    detalhe=(0.85, 0.66, 0.14), cabelo=(0.72, 0.24, 0.07), estilo="espetado", faixa=True,
                    bota=PRETO),
    "mestre": dict(bravo=0.10, massa=1.06, traje="terno", pele=PELE_C, roupa=(0.12, 0.12, 0.14), calca=(0.12, 0.12, 0.14),
                   detalhe=(0.40, 0.06, 0.08), cabelo=(0.80, 0.81, 0.85), estilo="coque", barba=True, bota=PRETO),
    # chefe: dono da loja de esteroides
    "dono": dict(bravo=0.40, boca="dentes", massa=1.62, traje="regata", pele=PELE_A, roupa=(0.30, 0.62, 0.16), calca=(0.09, 0.09, 0.11),
                 detalhe=(0.88, 0.68, 0.16), cabelo=(0.10, 0.08, 0.07), barba=True, oculos=True, corrente=True, bota=PRETO),
    # equipe alienígena
    "alien": dict(massa=1.48, traje="nu", pele=(0.30, 0.62, 0.32), roupa=(0.30, 0.62, 0.32), calca=(0.13, 0.13, 0.20),
                  detalhe=(0.55, 0.20, 0.85), cabelo=(0.16, 0.38, 0.20), alien=True, bota=(0.10, 0.10, 0.14)),
    "capitao": dict(massa=1.62, traje="nu", pele=(0.46, 0.26, 0.66), roupa=(0.46, 0.26, 0.66), calca=(0.10, 0.09, 0.12),
                    detalhe=(0.90, 0.72, 0.20), cabelo=(0.26, 0.12, 0.42), alien=True, corrente=True, bota=(0.62, 0.48, 0.14)),
}


# ------------------------------------------------------------------ objetos

def objeto(nome, fabrica):
    limpar()
    juntar(fabrica(), nome)
    exportar(nome)


def carro():
    azul, vidro = (0.85, 0.12, 0.10), (0.55, 0.80, 0.95)
    p = [caixa((0, 0, 0.62), (1.9, 3.9, 0.60), azul, 0.18),
         caixa((0, 0.25, 1.15), (1.70, 2.0, 0.55), azul, 0.24),
         caixa((0, 0.25, 1.18), (1.76, 1.65, 0.34), vidro, 0.08),
         caixa((0, 0.25, 1.18), (1.40, 2.05, 0.34), vidro, 0.08)]
    for x in (0.92, -0.92):
        for y in (1.25, -1.25):
            p.append(tubo((x - 0.14, y, 0.40), (x + 0.14, y, 0.40), 0.40, 0.40, PRETO, 14, False))
            p.append(tubo((x - 0.16, y, 0.40), (x + 0.16, y, 0.40), 0.18, 0.18, BRANCO, 10, False))
    for x in (0.60, -0.60):
        p.append(caixa((x, -1.95, 0.66), (0.35, 0.10, 0.18), (1.0, 0.92, 0.5), 0.02))
        p.append(caixa((x, 1.95, 0.66), (0.35, 0.10, 0.18), (0.5, 0.02, 0.02), 0.02))
    return p


def caixote():
    m, e = (0.72, 0.50, 0.26), (0.45, 0.29, 0.13)
    p = [caixa((0, 0, 0.45), (0.86, 0.86, 0.86), m, 0.02)]
    for z in (0.05, 0.85):
        for y in (0.42, -0.42):
            p.append(caixa((0, y, z), (0.92, 0.09, 0.10), e, 0.01))
            p.append(caixa((y, 0, z), (0.09, 0.92, 0.10), e, 0.01))
    for x in (0.42, -0.42):
        for y in (0.42, -0.42):
            p.append(caixa((x, y, 0.45), (0.10, 0.10, 0.90), e, 0.01))
    return p


def lixeira():
    v, e = (0.20, 0.50, 0.30), (0.12, 0.30, 0.18)
    return [tubo((0, 0, 0), (0, 0, 0.95), 0.32, 0.40, v, 12, False),
            tubo((0, 0, 0.95), (0, 0, 1.04), 0.44, 0.44, e, 12, False),
            tubo((0, 0, 1.04), (0, 0, 1.12), 0.12, 0.08, e, 8, False)]


def barril():
    r, e = (0.15, 0.35, 0.75), (0.75, 0.75, 0.78)
    p = [tubo((0, 0, 0), (0, 0, 1.05), 0.40, 0.40, r, 14, False)]
    for z in (0.08, 0.52, 0.97):
        p.append(tubo((0, 0, z - 0.04), (0, 0, z + 0.04), 0.43, 0.43, e, 14, False))
    return p


def hidrante():
    r = (0.90, 0.20, 0.10)
    return [tubo((0, 0, 0), (0, 0, 0.65), 0.20, 0.18, r), bola((0, 0, 0.66), 0.20, r, (1, 1, 0.75)),
            tubo((0, 0, 0.75), (0, 0, 0.88), 0.07, 0.07, (0.95, 0.80, 0.20)),
            tubo((-0.30, 0, 0.42), (0.30, 0, 0.42), 0.09, 0.09, r), tubo((0, 0, 0), (0, 0, 0.08), 0.27, 0.27, r)]


def banco():
    m, f = (0.65, 0.40, 0.18), (0.20, 0.20, 0.23)
    p = []
    for y in (-0.18, 0.02, 0.22):
        p.append(caixa((0, y, 0.48), (1.8, 0.17, 0.07), m, 0.015))
    for z in (0.75, 0.96):
        p.append(caixa((0, 0.34, z), (1.8, 0.07, 0.16), m, 0.015))
    for x in (0.75, -0.75):
        p.append(caixa((x, 0.02, 0.22), (0.10, 0.50, 0.44), f, 0.02))
        p.append(caixa((x, 0.36, 0.60), (0.10, 0.08, 0.90), f, 0.02))
    return p


def poste():
    c, l = (0.25, 0.27, 0.32), (1.0, 0.92, 0.55)
    return [tubo((0, 0, 0), (0, 0, 3.8), 0.12, 0.08, c), tubo((0, 0, 0), (0, 0, 0.3), 0.22, 0.20, c),
            tubo((0, 0, 3.75), (0, -0.65, 3.95), 0.06, 0.05, c), bola((0, -0.72, 3.88), 0.20, l, (1, 1, 0.7))]


def pedra():
    c = (0.52, 0.50, 0.55)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.75, location=(0, 0, 0.55))
    o = bpy.context.object
    for i, v in enumerate(o.data.vertices):
        v.co *= 1.0 + 0.22 * math.sin(i * 12.9898) * math.cos(i * 4.1414)
    o.scale = (1.1, 0.95, 0.8)
    return [finalizar(o, c, False)]


def boneco():
    m, c, r = (0.55, 0.35, 0.18), (0.85, 0.70, 0.45), (0.80, 0.12, 0.10)
    return [tubo((0, 0, 0), (0, 0, 0.18), 0.55, 0.50, m), tubo((0, 0, 0.15), (0, 0, 0.9), 0.09, 0.09, m),
            tubo((0, 0, 0.85), (0, 0, 1.60), 0.34, 0.34, c, 14), bola((0, 0, 1.60), 0.34, c, (1, 1, 0.45)),
            bola((0, 0, 1.92), 0.20, c), tubo((0, 0, 1.15), (0, 0, 1.30), 0.36, 0.36, r, 14),
            tubo((-0.55, 0, 1.38), (0.55, 0, 1.38), 0.06, 0.06, m)]


# "-- dono alien" gera só esses modelos; sem nada, gera todos
SO = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for nome, dados in LUTADORES.items():
    if not SO or nome in SO:
        lutador(nome, dados)
for nome, fabrica in [("carro", carro), ("caixote", caixote), ("lixeira", lixeira), ("barril", barril),
                      ("hidrante", hidrante), ("banco", banco), ("poste", poste), ("pedra", pedra),
                      ("boneco", boneco)]:
    if not SO or nome in SO:
        objeto(nome, fabrica)
print("MODELOS GERADOS EM", SAIDA)
