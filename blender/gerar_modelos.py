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
CORES = {}  # nome do material -> cor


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
        CORES[m.name] = cor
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


def pintar_vertices(o):
    """Passa a cor do material para os vértices: o modelo inteiro vira um desenho só (muito mais leve).

    A base de cada peça fica um pouco mais escura, como se recebesse menos luz.
    """
    cor = CORES[o.data.materials[0].name]
    for a in list(o.data.color_attributes):
        o.data.color_attributes.remove(a)
    camada = o.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    alturas = [(o.matrix_world @ v.co).z for v in o.data.vertices]
    menor, alto = min(alturas), max(alturas) - min(alturas)
    forca = 0.20 * min(alto / 0.35, 1.0)
    for k, z in enumerate(alturas):
        luz = 1.0 - forca * (1.0 - (z - menor) / max(alto, 0.001)) ** 1.5
        camada.data[k].color = (cor[0] * luz, cor[1] * luz, cor[2] * luz, 1.0)
    o.data.materials.clear()
    o.data.materials.append(material((1.0, 1.0, 1.0)))
    o.data.color_attributes.active_color = camada


def juntar(objs, nome):
    bpy.context.view_layer.update()
    for o in objs:
        pintar_vertices(o)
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
                export_animations=animado, export_vertex_color="ACTIVE")
    if animado:
        args["export_animation_mode"] = "NLA_TRACKS"
        args["export_force_sampling"] = True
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
    # moradores nível 1: magros, roupa gasta e sobrancelha caída
    "servo": dict(boca="reta", bravo=-0.30, massa=0.78, traje="regata", pele=PELE_A, roupa=(0.40, 0.38, 0.33), calca=(0.27, 0.24, 0.20),
                  detalhe=(0.52, 0.48, 0.40), cabelo=(0.17, 0.11, 0.07), estilo="tigela", bota=(0.20, 0.16, 0.12)),
    "serva": dict(boca="reta", bravo=-0.30, massa=0.76, traje="regata", pele=PELE_B, roupa=(0.35, 0.36, 0.38), calca=(0.24, 0.23, 0.24),
                  detalhe=(0.48, 0.44, 0.38), cabelo=PRETO, estilo="longo", bota=(0.18, 0.15, 0.13)),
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


VIDRO, VIDRO_CLARO = (0.10, 0.17, 0.24), (0.42, 0.60, 0.72)
CROMO, ESCURO = (0.66, 0.68, 0.71), (0.10, 0.10, 0.12)


def cunha(pos, tam, cor, topo=(1.0, 1.0), chanfro=0.03, desvio=0.0):
    """Caixa com a parte de cima mais estreita (topo) e deslocada em y (desvio)."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    o = bpy.context.object
    for v in o.data.vertices:
        alto = v.co.z > 0
        v.co = Vector((v.co.x * tam[0] * (topo[0] if alto else 1), v.co.y * tam[1] * (topo[1] if alto else 1) + (desvio if alto else 0),
                       v.co.z * tam[2]))
    if chanfro > 0:
        mod = o.modifiers.new("chanfro", "BEVEL")
        mod.width = chanfro
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier="chanfro")
    o.data.materials.append(material(cor))
    return o


def roda(x, y, raio=0.36):
    """Roda de oito lados, com aro e parafusos quadrados."""
    s = 1 if x > 0 else -1
    p = [tubo((x - s * 0.24, y, raio), (x, y, raio), raio, raio, ESCURO, 8, False),
         tubo((x, y, raio), (x + s * 0.02, y, raio), raio * 0.64, raio * 0.58, CROMO, 8, False),
         caixa((x + s * 0.025, y, raio), (0.02, raio * 0.95, 0.07), (0.30, 0.31, 0.34), 0),
         caixa((x + s * 0.025, y, raio), (0.02, 0.07, raio * 0.95), (0.30, 0.31, 0.34), 0),
         caixa((x + s * 0.03, y, raio), (0.03, 0.13, 0.13), CROMO, 0.01)]
    return p


def carro(cor=(0.74, 0.11, 0.09), estilo="sedan"):
    sombra = tuple(c * 0.55 for c in cor)
    van = estilo == "van"
    p = [caixa((0, 0, 0.30), (1.70, 3.70, 0.20), ESCURO, 0.03),                       # assoalho
         cunha((0, 0, 0.56), (1.92, 3.92, 0.40), cor, (0.97, 0.985), 0.07),            # lataria
         caixa((0, 0, 0.42), (1.945, 2.0, 0.07), sombra, 0.01)]                       # friso da soleira
    if van:
        teto_z, base, topo, y, desvio = 1.10, (1.80, 2.95, 0.70), (0.90, 0.88), 0.38, 0.10
    else:
        teto_z, base, topo, y, desvio = 1.00, (1.74, 2.15, 0.52), (0.80, 0.66), 0.22, 0.04
        p.append(cunha((0, -1.30, 0.785), (1.66, 1.10, 0.10), cor, (0.94, 0.94), 0.03))   # capô
        p.append(cunha((0, 1.62, 0.785), (1.66, 0.52, 0.10), cor, (0.94, 0.90), 0.03))    # porta-malas
        p.append(caixa((0, -1.30, 0.838), (0.55, 0.85, 0.02), sombra, 0))
    # cabine de vidro com colunas e teto da cor do carro
    p.append(cunha((0, y, teto_z), base, VIDRO, topo, 0.02, desvio))
    p.append(caixa((0, y + desvio, teto_z + base[2] / 2 + 0.01), (base[0] * topo[0] + 0.03, base[1] * topo[1] + 0.05, 0.07), cor, 0.025))
    lado, incl = base[0] / 2, math.atan2(base[0] * (1 - topo[0]) / 2, base[2])
    meio_x = base[0] * (1 + topo[0]) / 4
    colunas = (-0.62, 0.30, 1.20) if van else (0.12,)
    for s in (1, -1):
        for cy in colunas:
            p.append(caixa((s * (meio_x + 0.004), cy + 0.1, teto_z), (0.05, 0.09, base[2] * 0.98), cor, 0, (0, -s * incl, 0)))
        for f in (1, -1):  # colunas dos cantos
            y0 = y + f * base[1] / 2
            y1 = y + desvio + f * base[1] * topo[1] / 2
            c0, c1 = Vector((s * (lado - 0.02), y0, teto_z - base[2] / 2)), Vector((s * (lado * topo[0] - 0.02), y1, teto_z + base[2] / 2))
            p.append(tubo(c0, c1, 0.055, 0.055, cor, 4, False))
        p.append(caixa((s * 0.965, -0.72, 0.90), (0.17, 0.10, 0.12), cor, 0.02))      # retrovisor
        for cy in ((-0.45, 0.62) if not van else (-0.55, 0.75)):                      # portas e maçanetas
            p.append(caixa((s * 0.957, cy, 0.60), (0.012, 0.018, 0.34), sombra, 0))
            p.append(caixa((s * 0.965, cy + 0.22, 0.68), (0.02, 0.16, 0.035), CROMO, 0))
        for wy in (1.22, -1.22):
            p.append(caixa((s * 0.90, wy, 0.46), (0.13, 0.90, 0.46), ESCURO, 0.08))    # caixa de roda
            p += roda(s * 0.965, wy)
        # faróis e lanternas quadrados
        p.append(caixa((s * 0.66, -1.955, 0.62), (0.42, 0.07, 0.16), ESCURO, 0.01))
        p.append(caixa((s * 0.72, -1.985, 0.625), (0.22, 0.04, 0.11), (1.0, 0.97, 0.82), 0))
        p.append(caixa((s * 0.52, -1.985, 0.625), (0.09, 0.04, 0.11), (1.0, 0.62, 0.15), 0))
        p.append(caixa((s * 0.70, 1.965, 0.64), (0.38, 0.05, 0.15), (0.78, 0.05, 0.05), 0.01))
        p.append(caixa((s * 0.60, 1.985, 0.64), (0.10, 0.03, 0.09), (0.95, 0.92, 0.88), 0))
    for f in (1, -1):
        p.append(caixa((0, f * 1.96, 0.40), (1.86, 0.16, 0.17), (0.20, 0.20, 0.22), 0.03))  # para-choque
        p.append(caixa((0, f * 2.045, 0.42), (0.46, 0.02, 0.13), (0.92, 0.92, 0.90), 0))    # placa
    p.append(caixa((0, -1.955, 0.62), (0.74, 0.05, 0.17), (0.07, 0.07, 0.08), 0))
    for z in (0.57, 0.62, 0.67):
        p.append(caixa((0, -1.98, z), (0.70, 0.03, 0.018), CROMO, 0))
    alto = teto_z + base[2] / 2 + 0.05
    if estilo == "taxi":
        p.append(cunha((0, y, alto + 0.09), (0.62, 0.24, 0.18), (0.98, 0.94, 0.80), (0.8, 0.8), 0.02))
        for s in (1, -1):
            for k in range(14):
                p.append(caixa((s * 0.966, -0.98 + k * 0.15, 0.515 + 0.05 * (k % 2)), (0.012, 0.15, 0.05), ESCURO, 0))
    elif estilo == "policia":
        p.append(caixa((0, y, alto + 0.03), (1.10, 0.22, 0.05), ESCURO, 0.01))
        p.append(caixa((0.32, y, alto + 0.11), (0.44, 0.20, 0.12), (0.90, 0.08, 0.08), 0.02))
        p.append(caixa((-0.32, y, alto + 0.11), (0.44, 0.20, 0.12), (0.10, 0.25, 0.95), 0.02))
        for s in (1, -1):
            p.append(caixa((s * 0.964, 0.05, 0.60), (0.014, 1.45, 0.30), (0.93, 0.93, 0.92), 0))
    elif van:
        for s in (1, -1):
            p.append(caixa((s * 0.56, 0.45, alto + 0.06), (0.05, 2.0, 0.05), ESCURO, 0))
        for cy in (-0.25, 0.45, 1.15):
            p.append(caixa((0, cy, alto + 0.09), (1.20, 0.06, 0.04), ESCURO, 0))
        p.append(caixa((0.05, 0.75, alto + 0.22), (0.80, 0.62, 0.24), (0.48, 0.30, 0.16), 0.02))
    return p


def caixote():
    m, claro, e = (0.62, 0.43, 0.23), (0.69, 0.49, 0.27), (0.40, 0.26, 0.13)
    p = [caixa((0, 0, 0.45), (0.80, 0.80, 0.80), (0.30, 0.20, 0.10), 0)]
    for k in range(5):  # tábuas com frestas
        d = -0.32 + k * 0.16
        c = m if k % 2 else claro
        for s in (1, -1):
            p.append(caixa((d, s * 0.41, 0.45), (0.145, 0.04, 0.82), c, 0))
            p.append(caixa((s * 0.41, d, 0.45), (0.04, 0.145, 0.82), c, 0))
        p.append(caixa((d, 0, 0.86), (0.145, 0.82, 0.04), c, 0))
    for s in (1, -1):
        for z in (0.06, 0.84):
            p.append(caixa((0, s * 0.435, z), (0.92, 0.05, 0.11), e, 0.01))
            p.append(caixa((s * 0.435, 0, z), (0.05, 0.92, 0.11), e, 0.01))
        for t in (1, -1):
            p.append(caixa((s * 0.42, t * 0.42, 0.45), (0.10, 0.10, 0.90), e, 0.012))
        p.append(caixa((0, s * 0.436, 0.45), (0.10, 0.03, 0.98), e, 0, (0, 0.78, 0)))
        p.append(caixa((s * 0.436, 0, 0.45), (0.03, 0.10, 0.98), e, 0, (0.78, 0, 0)))
    return p


def lixeira():
    v, e, c = (0.15, 0.36, 0.24), (0.09, 0.21, 0.15), (0.24, 0.50, 0.34)
    p = [cunha((0, 0, 0.48), (0.62, 0.62, 0.86), v, (1.14, 1.14), 0.04), caixa((0, 0, 0.04), (0.58, 0.58, 0.08), ESCURO, 0.01),
         cunha((0, 0, 1.00), (0.76, 0.76, 0.18), e, (0.62, 0.62), 0.03), caixa((0, 0, 0.89), (0.78, 0.78, 0.07), c, 0.015),
         caixa((0, -0.345, 0.62), (0.30, 0.03, 0.26), (0.90, 0.90, 0.86), 0), caixa((0, -0.362, 0.62), (0.13, 0.02, 0.13), c, 0, (0, 0.78, 0))]
    for s in (1, -1):
        for k in (-0.2, 0, 0.2):
            p.append(caixa((s * 0.335, k, 0.46), (0.035, 0.05, 0.68), e, 0))
            p.append(caixa((k, 0.335, 0.46), (0.05, 0.035, 0.68), e, 0)) if s > 0 else None
    return [o for o in p if o]


def barril():
    r, e = (0.13, 0.29, 0.56), (0.09, 0.19, 0.38)
    p = [tubo((0, 0, 0.02), (0, 0, 1.03), 0.40, 0.40, r, 8, False), tubo((0, 0, 1.0), (0, 0, 1.035), 0.33, 0.33, e, 8, False),
         caixa((0.16, 0.05, 1.05), (0.12, 0.12, 0.05), CROMO, 0.01)]
    for z in (0.04, 0.36, 0.70, 1.0):
        p.append(tubo((0, 0, z - 0.035), (0, 0, z + 0.035), 0.435, 0.435, e, 8, False))
    p.append(caixa((0, -0.385, 0.53), (0.27, 0.03, 0.27), (0.95, 0.75, 0.10), 0, (0, 0.785, 0)))
    p.append(caixa((0, -0.402, 0.55), (0.045, 0.02, 0.16), ESCURO, 0))
    return p


def hidrante():
    r, e, a = (0.80, 0.15, 0.09), (0.52, 0.08, 0.06), (0.92, 0.76, 0.22)
    p = [caixa((0, 0, 0.04), (0.48, 0.48, 0.08), e, 0.02), cunha((0, 0, 0.36), (0.36, 0.36, 0.58), r, (0.86, 0.86), 0.05),
         caixa((0, 0, 0.64), (0.42, 0.42, 0.07), e, 0.02), cunha((0, 0, 0.75), (0.34, 0.34, 0.16), r, (0.55, 0.55), 0.03),
         caixa((0, 0, 0.86), (0.12, 0.12, 0.08), a, 0.015), caixa((0, -0.21, 0.42), (0.20, 0.10, 0.20), r, 0.02),
         caixa((0, -0.27, 0.42), (0.14, 0.05, 0.14), a, 0.01)]
    for s in (1, -1):
        p.append(caixa((s * 0.22, 0, 0.46), (0.12, 0.17, 0.17), r, 0.02))
        p.append(caixa((s * 0.285, 0, 0.46), (0.05, 0.12, 0.12), a, 0.01))
    return p


def banco():
    m, n, f = (0.50, 0.30, 0.15), (0.57, 0.35, 0.18), (0.13, 0.14, 0.16)
    p = []
    for k, y in enumerate((-0.24, -0.10, 0.04, 0.18)):
        p.append(caixa((0, y, 0.48), (1.80, 0.115, 0.055), m if k % 2 else n, 0.012))
    for k, z in enumerate((0.64, 0.78, 0.92)):
        p.append(caixa((0, 0.29 + k * 0.035, z), (1.80, 0.05, 0.115), n if k % 2 else m, 0.012))
    for x in (0.72, -0.72):
        p += [caixa((x, -0.22, 0.23), (0.08, 0.08, 0.46), f, 0.012), caixa((x, 0.22, 0.23), (0.08, 0.08, 0.46), f, 0.012),
              caixa((x, 0, 0.43), (0.08, 0.56, 0.06), f, 0.01), caixa((x, 0.35, 0.70), (0.08, 0.05, 0.56), f, 0.01, (-0.24, 0, 0)),
              caixa((x, -0.02, 0.68), (0.08, 0.50, 0.05), f, 0.012), caixa((x, -0.24, 0.57), (0.06, 0.05, 0.22), f, 0),
              caixa((x, 0, 0.03), (0.12, 0.60, 0.05), f, 0.01)]
    return p


def poste():
    c, e, l = (0.17, 0.20, 0.23), (0.11, 0.13, 0.15), (1.0, 0.94, 0.72)
    p = [caixa((0, 0, 0.06), (0.42, 0.42, 0.12), e, 0.02), cunha((0, 0, 0.36), (0.28, 0.28, 0.50), c, (0.7, 0.7), 0.02),
         cunha((0, 0, 2.15), (0.14, 0.14, 3.20), c, (0.7, 0.7), 0.012), caixa((0, 0, 1.35), (0.19, 0.19, 0.07), e, 0.01),
         caixa((0, -0.34, 3.78), (0.08, 0.86, 0.08), c, 0.012), caixa((0, -0.17, 3.60), (0.05, 0.42, 0.05), e, 0, (-0.75, 0, 0)),
         cunha((0, -0.72, 3.76), (0.30, 0.52, 0.12), e, (0.7, 0.8), 0.02), caixa((0, -0.72, 3.69), (0.23, 0.42, 0.04), l, 0),
         caixa((0, 0, 3.86), (0.13, 0.13, 0.10), e, 0.01)]
    for s in (1, -1):  # flâmulas da cidade
        p.append(caixa((s * 0.25, 0, 2.62), (0.34, 0.025, 0.85), (0.78, 0.36, 0.09) if s > 0 else (0.13, 0.25, 0.42), 0))
        p.append(caixa((s * 0.22, 0, 3.06), (0.42, 0.04, 0.04), e, 0))
        p.append(caixa((s * 0.25, 0, 2.72), (0.17, 0.035, 0.17), (0.94, 0.91, 0.82), 0, (0, 0.785, 0)))
    return p


def semaforo():
    c, e, a = (0.20, 0.22, 0.24), (0.07, 0.07, 0.08), (0.86, 0.62, 0.10)
    p = [caixa((0, 0, 0.06), (0.42, 0.42, 0.12), e, 0.02), cunha((0, 0, 2.0), (0.17, 0.17, 3.9), c, (0.8, 0.8), 0.015),
         caixa((0, -1.15, 3.80), (0.10, 2.4, 0.10), c, 0.012), caixa((0.14, 0, 1.35), (0.14, 0.20, 0.30), a, 0.015)]
    for y, z in ((-2.05, 3.55), (-0.95, 3.55)):
        p.append(caixa((0, y, z), (0.22, 0.32, 0.86), a, 0.02))
        for s in (1, -1):
            p.append(caixa((s * 0.115, y, z), (0.02, 0.27, 0.80), e, 0))
            for k, cor in enumerate(((0.95, 0.13, 0.10), (0.42, 0.30, 0.06), (0.05, 0.25, 0.12))):
                p.append(caixa((s * 0.13, y, z + 0.25 - k * 0.25), (0.02, 0.17, 0.17), cor, 0))
                p.append(caixa((s * 0.17, y, z + 0.35 - k * 0.25), (0.11, 0.20, 0.025), e, 0))
    p.append(caixa((0, 0.02, 2.75), (0.05, 0.95, 0.24), (0.08, 0.32, 0.22), 0.01))
    p.append(caixa((0, 0.02, 2.75), (0.06, 0.78, 0.07), (0.92, 0.93, 0.90), 0))
    return p


def pedra():
    p = []
    for pos, tam, rot, cor in (((0, 0, 0.42), (1.25, 1.05, 0.84), (0.10, 0.12, 0.3), (0.42, 0.41, 0.42)),
                               ((0.28, -0.16, 0.72), (0.78, 0.74, 0.74), (0.35, 0.22, 0.9), (0.48, 0.47, 0.48)),
                               ((-0.42, 0.18, 0.30), (0.70, 0.80, 0.58), (0.2, -0.3, 0.6), (0.37, 0.36, 0.38)),
                               ((0.05, 0.42, 0.24), (0.55, 0.42, 0.46), (0.3, 0.1, 0.2), (0.45, 0.44, 0.44))):
        p.append(caixa(pos, tam, cor, 0.13, rot))
    return p


def boneco():
    m, c, e, r = (0.38, 0.25, 0.14), (0.78, 0.63, 0.40), (0.60, 0.46, 0.27), (0.72, 0.13, 0.10)
    p = [caixa((0, 0, 0.05), (1.0, 0.24, 0.10), m, 0.02), caixa((0, 0, 0.051), (0.24, 1.0, 0.10), m, 0.02),
         caixa((0, 0, 0.50), (0.15, 0.15, 0.85), m, 0.015), cunha((0, 0, 1.22), (0.52, 0.40, 0.76), c, (1.16, 1.0), 0.07),
         caixa((0, 0, 1.40), (1.24, 0.15, 0.15), m, 0.02), caixa((0, 0, 1.86), (0.38, 0.36, 0.38), c, 0.07)]
    for z in (0.95, 1.12, 1.58):
        p.append(caixa((0, 0, z), (0.60 if z < 1.5 else 0.64, 0.43, 0.045), e, 0.01))
    for k, t in enumerate((0.30, 0.20, 0.09)):  # alvo quadrado
        p.append(caixa((0, -0.205 - k * 0.008, 1.32), (t, 0.02, t), r if k != 1 else (0.93, 0.90, 0.82), 0))
    for s in (1, -1):
        p.append(caixa((s * 0.52, 0, 1.40), (0.20, 0.21, 0.21), c, 0.04))
        for g in (0.78, -0.78):
            p.append(caixa((s * 0.085, -0.185, 1.89), (0.10, 0.015, 0.024), ESCURO, 0, (0, g, 0)))
    return p


def arvore(variante=0):
    tronco, claro = (0.26, 0.18, 0.12), (0.33, 0.23, 0.15)
    folhas = [((0.13, 0.27, 0.11), (0.19, 0.36, 0.14), (0.28, 0.46, 0.18)), ((0.16, 0.29, 0.10), (0.27, 0.42, 0.13), (0.40, 0.53, 0.18))][variante]
    p = [caixa((0, 0, 0.17), (1.9, 1.9, 0.34), (0.44, 0.41, 0.38), 0.03), caixa((0, 0, 0.36), (2.0, 2.0, 0.08), (0.56, 0.53, 0.49), 0.02),
         caixa((0, 0, 0.39), (1.66, 1.66, 0.06), (0.16, 0.12, 0.08), 0), cunha((0, 0, 1.25), (0.40, 0.40, 1.80), tronco, (0.72, 0.72), 0.05),
         cunha((0, 0, 0.52), (0.60, 0.60, 0.30), tronco, (0.6, 0.6), 0.04)]
    for a, b, r in (((0, 0, 1.9), (0.75, 0.2, 2.8), 0.10), ((0, 0, 2.0), (-0.65, 0.35, 2.9), 0.10), ((0, 0, 2.0), (0.1, -0.7, 2.9), 0.09), ((0, 0, 1.9), (0, 0.05, 3.3), 0.13)):
        p.append(tubo(a, b, r, r * 0.6, claro, 5, False))
    # copa: blocos inclinados em três tons, os claros em cima
    copa = [((0, 0, 3.10), 1.75, 1), ((0.85, 0.25, 2.85), 1.15, 0), ((-0.80, 0.40, 2.90), 1.20, 0), ((0.10, -0.85, 2.80), 1.15, 0),
            ((-0.45, -0.60, 3.40), 1.05, 1), ((0.60, -0.45, 3.45), 1.10, 1), ((0.35, 0.65, 3.50), 1.10, 1), ((-0.55, 0.35, 3.70), 0.95, 2),
            ((0.10, 0.0, 4.05), 1.15, 2), ((0.55, 0.10, 3.95), 0.70, 2), ((-0.25, -0.40, 4.05), 0.70, 2), ((-1.05, -0.20, 2.95), 0.70, 1),
            ((1.05, -0.35, 3.05), 0.65, 1), ((0.0, 1.05, 2.95), 0.75, 0)]
    for k, (pos, t, tom) in enumerate(copa):
        k += variante * 5
        giro = (0.35 * math.sin(k * 2.1), 0.35 * math.cos(k * 1.7), k * 0.9)
        p.append(caixa(pos, (t, t * (0.85 + 0.1 * (k % 3)), t * 0.78), folhas[tom], t * 0.13, giro))
    for k in range(26):  # raminhos soltos quebram o contorno dos blocos
        a, h = k * 2.4, 2.6 + (k * 0.37) % 1.6
        r = 1.42 - 0.45 * abs(h - 3.1)
        p.append(caixa((r * math.cos(a), r * math.sin(a), h), (0.30, 0.22, 0.10), folhas[k % 3], 0, (k * 0.7, k * 0.4, a)))
    return p


def arbusto():
    v, w, x = (0.15, 0.29, 0.12), (0.21, 0.37, 0.15), (0.28, 0.45, 0.18)
    p = [caixa((0, 0, 0.13), (2.2, 0.78, 0.26), (0.48, 0.45, 0.42), 0.02), caixa((0, 0, 0.28), (2.28, 0.86, 0.06), (0.60, 0.57, 0.52), 0.012),
         caixa((0, 0, 0.60), (2.0, 0.60, 0.62), v, 0.07)]
    for k in range(9):
        p.append(caixa((-0.86 + k * 0.215, 0.05 * (-1) ** k, 0.88 + 0.03 * (k % 3)), (0.32, 0.56, 0.20), w if k % 2 else x, 0.04, (0.12 * (-1) ** k, 0.15, k * 0.5)))
    for k in range(12):
        c = ((0.93, 0.42, 0.50), (0.97, 0.80, 0.28), (0.95, 0.94, 0.90))[k % 3]
        p.append(caixa((-0.9 + k * 0.163, (-0.31 if k % 2 else 0.31) , 0.55 + (k * 0.17) % 0.35), (0.10, 0.07, 0.10), c, 0, (0.3, 0.785, k)))
    return p


def banca():
    v, e, c = (0.13, 0.34, 0.38), (0.08, 0.20, 0.23), (0.90, 0.86, 0.76)
    p = [caixa((0, 0, 0.07), (2.5, 1.7, 0.14), (0.30, 0.30, 0.31), 0.02), caixa((0, 0.12, 1.20), (2.3, 1.35, 2.15), v, 0.03),
         caixa((0, 0, 2.36), (2.62, 1.92, 0.16), e, 0.03), cunha((0, 0, 2.53), (2.3, 1.6, 0.20), v, (0.7, 0.6), 0.02),
         caixa((0, -0.57, 1.45), (1.9, 0.06, 1.05), (0.95, 0.80, 0.50), 0), caixa((0, -0.72, 0.88), (2.1, 0.42, 0.08), c, 0.012),
         caixa((0, -0.60, 0.50), (2.1, 0.12, 0.68), e, 0.01), caixa((0, -0.98, 2.42), (1.7, 0.06, 0.30), c, 0.01)]
    for k in range(6):  # letreiro em traços e revistas
        p.append(caixa((-0.55 + k * 0.22, -1.02, 2.42), (0.13, 0.02, 0.15), e, 0))
    cores = ((0.80, 0.18, 0.14), (0.15, 0.35, 0.68), (0.93, 0.70, 0.18), (0.30, 0.55, 0.28), (0.60, 0.25, 0.55))
    for k in range(7):
        p.append(caixa((-0.84 + k * 0.28, -0.72, 0.96), (0.21, 0.30, 0.07), cores[k % 5], 0))
        p.append(caixa((-0.84 + k * 0.28, -0.615, 1.62), (0.20, 0.03, 0.28), cores[(k + 2) % 5], 0))
        p.append(caixa((-0.84 + k * 0.28, -0.615, 1.26), (0.20, 0.03, 0.28), cores[(k + 4) % 5], 0))
    for k in range(8):  # toldo listrado
        p.append(caixa((-1.12 + k * 0.32, -1.02, 2.17), (0.32, 0.62, 0.05), c if k % 2 else (0.78, 0.20, 0.13), 0, (0.42, 0, 0)))
    return p


def chafariz():
    c, e, a, b = (0.72, 0.69, 0.63), (0.55, 0.52, 0.47), (0.14, 0.45, 0.60), (0.72, 0.90, 0.95)
    p = [caixa((0, 0, 0.10), (7.0, 7.0, 0.20), e, 0.03), caixa((0, 0, 0.42), (5.7, 5.7, 0.10), a, 0)]
    for s in (1, -1):
        for eixo in (0, 1):
            pos, tam = [0, 0, 0.45], [6.4, 0.55, 0.55]
            pos[1 - eixo] = s * 2.95
            tam = tam if eixo == 0 else [0.55, 6.4, 0.55]
            p.append(caixa(pos, tam, c, 0.03))
            pos2 = list(pos); pos2[2] = 0.76
            p.append(caixa(pos2, [t + 0.16 for t in tam[:2]] + [0.10], e, 0.02))
        for t in (1, -1):
            p.append(caixa((s * 2.95, t * 2.95, 0.55), (0.82, 0.82, 0.80), c, 0.04))
            p.append(cunha((s * 2.95, t * 2.95, 1.10), (0.62, 0.62, 0.34), e, (0.3, 0.3), 0.02))
    z = 0.4
    for larg, alt, bacia in ((1.25, 1.0, 2.9), (0.80, 0.85, 1.8), (0.45, 0.70, 0.95)):
        p.append(cunha((0, 0, z + alt / 2), (larg, larg, alt), c, (0.75, 0.75), 0.04))
        z += alt
        p.append(cunha((0, 0, z), (bacia * 0.72, bacia * 0.72, 0.22), e, (1.38, 1.38), 0.03))
        p.append(caixa((0, 0, z + 0.115), (bacia * 0.88, bacia * 0.88, 0.03), a, 0))
        for s in (1, -1):  # água caindo das bordas
            queda = min(alt + 0.15, z - 0.45)
            for k in (-0.28, 0, 0.28):
                p.append(caixa((s * bacia * 0.505, k * bacia, z - queda / 2 + 0.1), (0.03, bacia * 0.13, queda), b, 0))
                p.append(caixa((k * bacia, s * bacia * 0.505, z - queda / 2 + 0.1), (bacia * 0.13, 0.03, queda), b, 0))
        z += 0.12
    p.append(cunha((0, 0, z + 0.28), (0.20, 0.20, 0.55), b, (0.3, 0.3), 0))
    return p


# "-- dono alien" gera só esses modelos; sem nada, gera todos
SO = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for nome, dados in LUTADORES.items():
    if not SO or nome in SO:
        lutador(nome, dados)
for nome, fabrica in [("carro", carro), ("carro_azul", lambda: carro((0.12, 0.27, 0.47))), ("carro_branco", lambda: carro((0.80, 0.80, 0.78))),
                      ("carro_taxi", lambda: carro((0.93, 0.66, 0.08), "taxi")), ("carro_policia", lambda: carro((0.10, 0.12, 0.17), "policia")),
                      ("carro_van", lambda: carro((0.24, 0.40, 0.33), "van")), ("caixote", caixote), ("lixeira", lixeira), ("barril", barril),
                      ("hidrante", hidrante), ("banco", banco), ("poste", poste), ("semaforo", semaforo), ("pedra", pedra), ("boneco", boneco),
                      ("arvore", arvore), ("arvore2", lambda: arvore(1)), ("arbusto", arbusto), ("banca", banca), ("chafariz", chafariz)]:
    if not SO or nome in SO or "objetos" in SO:
        objeto(nome, fabrica)
print("MODELOS GERADOS EM", SAIDA)
