"""Lutadores: bonecos de blocos arredondados, no formato de avatar do Roblox, com 25 articulações.

Incluído por gerar_modelos.py. Frente para -Y (vira +Z no jogo). Lado esquerdo = +X. Altura base: 1,85 m.
O R15 do Roblox tem 15 peças; aqui há também pescoço, ombros, dedos, polegares e pontas dos pés.
"""
import math

import bpy
from mathutils import Euler, Matrix, Vector

# ---------------------------------------------------------------- esqueleto

LADOS = (("L", 1), ("R", -1))
OMBRO, COTOVELO, PULSO, NOS = 1.32, 1.05, 0.80, 0.70
QUADRIL, JOELHO, TORNOZELO = 0.80, 0.45, 0.13
BX, PX = 0.412, 0.15  # distância do braço e da perna até o centro

# O boneco nasce com braços e pernas afastados (repouso natural do ragdoll); as animações os trazem de volta.
_BRACO, _PERNA = (40, (0.40, 0, OMBRO)), (11, (PX, 0, QUADRIL))
ABERTURA = {"braco": _BRACO, "antebraco": _BRACO, "mao": _BRACO, "dedos": _BRACO, "polegar": _BRACO,
            "coxa": _PERNA, "canela": _PERNA, "pe": _PERNA, "ponta": _PERNA}


def giro_do_membro(osso):
    """Rotação que afasta o membro (e o pivô dela); None para o tronco e a cabeça."""
    parte, _, lado = osso.partition("_")
    if parte not in ABERTURA:
        return None
    graus, pivo = ABERTURA[parte]
    x = 1 if lado == "L" else -1
    return Matrix.Rotation(math.radians(-x * graus), 3, "Y"), Vector((x * pivo[0], pivo[1], pivo[2]))


def abrir(osso, ponto):
    g = giro_do_membro(osso)
    if not g:
        return Vector(ponto)
    return g[1] + g[0] @ (Vector(ponto) - g[1])


def ossos():
    o = {
        "quadril": ((0, 0, QUADRIL), (0, 0, 0.90), None),
        "tronco": ((0, 0, 0.90), (0, 0, 1.06), "quadril"),
        "peito": ((0, 0, 1.06), (0, 0, 1.36), "tronco"),
        "pescoco": ((0, 0, 1.40), (0, 0, 1.47), "peito"),
        "cabeca": ((0, 0, 1.47), (0, 0, 1.85), "pescoco"),
    }
    for s, x in LADOS:
        o["ombro_" + s] = ((x * 0.10, 0, 1.32), (x * 0.40, 0, 1.32), "peito")
        o["braco_" + s] = ((x * 0.40, 0, OMBRO), (x * BX, 0, COTOVELO), "ombro_" + s)
        o["antebraco_" + s] = ((x * BX, 0, COTOVELO), (x * BX, 0, PULSO), "braco_" + s)
        o["mao_" + s] = ((x * BX, 0, PULSO), (x * BX, 0, NOS), "antebraco_" + s)
        o["dedos_" + s] = ((x * BX, 0, NOS), (x * BX, 0, NOS - 0.09), "mao_" + s)
        o["polegar_" + s] = ((x * BX, -0.09, 0.77), (x * BX, -0.12, 0.70), "mao_" + s)
        o["coxa_" + s] = ((x * PX, 0, QUADRIL), (x * PX, 0, JOELHO), "quadril")
        o["canela_" + s] = ((x * PX, 0, JOELHO), (x * PX, 0, TORNOZELO), "coxa_" + s)
        o["pe_" + s] = ((x * PX, 0, TORNOZELO), (x * PX, -0.10, 0.04), "canela_" + s)
        o["ponta_" + s] = ((x * PX, -0.12, 0.05), (x * PX, -0.22, 0.05), "pe_" + s)
    return {nome: (abrir(nome, a), abrir(nome, b), pai) for nome, (a, b, pai) in o.items()}


# ---------------------------------------------------------------- malha

class Boneco:
    """Peças rígidas: cada uma pertence a um osso só, como num avatar do Roblox."""

    def __init__(self, material):
        self.material = material
        self.pecas = []  # (osso, objeto)

    def _guardar(self, osso, cor, o):
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        g = giro_do_membro(osso)
        if g:
            o.data.transform(Matrix.Translation(g[1]) @ g[0].to_4x4() @ Matrix.Translation(-g[1]))
        o.data.materials.append(self.material(cor))
        for f in o.data.polygons:
            f.use_smooth = True
        self.pecas.append((osso, o))

    def bloco(self, osso, cor, centro, tam, canto=0.03, rot=(0, 0, 0), afina=1.0, voltas=2):
        """Caixa de cantos redondos; afina < 1 estreita a parte de cima."""
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0))
        o = bpy.context.object
        for v in o.data.vertices:
            k = afina if v.co.z > 0 else 1.0
            v.co = Vector((v.co.x * tam[0] * k, v.co.y * tam[1] * k, v.co.z * tam[2]))
        mod = o.modifiers.new("canto", "BEVEL")
        mod.width = min(canto, min(tam) * 0.48)
        mod.segments = voltas
        mod.limit_method = "NONE"
        bpy.ops.object.modifier_apply(modifier="canto")
        o.rotation_euler = rot
        o.location = centro
        self._guardar(osso, cor, o)

    def junta(self, osso, cor, centro, largura, raio):
        """Rolo deitado que preenche o cotovelo/joelho quando ele dobra."""
        bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=raio, depth=largura, location=centro,
                                            rotation=(0, math.pi / 2, 0))
        self._guardar(osso, cor, bpy.context.object)


def pintar(obj):
    """O material do jogo multiplica pela cor do vértice; branco = sem mudança."""
    cores = obj.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for c in cores.data:
        c.color = (1.0, 1.0, 1.0, 1.0)
    obj.data.color_attributes.active_color = cores


def sombra_de(cor, k=0.72):
    return tuple(v * k for v in cor)


def modelar(p, material):
    c = Boneco(material)
    w = 1 + (p["massa"] - 1) * 0.6  # porte: engrossa as peças sem mexer nas juntas
    pele, roupa, calca = p["pele"], p["roupa"], p["calca"]
    detalhe, bota = p["detalhe"], p["bota"]
    traje = p["traje"]  # "moletom", "jaqueta", "uniforme", "terno", "regata" ou "nu"
    camisa = p.get("camisa", (0.93, 0.93, 0.91))
    preto = (0.07, 0.06, 0.08)
    corpo = pele if traje == "nu" else roupa
    mangas = traje in ("moletom", "jaqueta", "uniforme", "terno")
    longa = traje in ("moletom", "jaqueta", "terno")
    escura = sombra_de(corpo)
    lt, pt = 0.60 * w, 0.30 * w  # largura e profundidade do peito
    fr = -pt / 2                 # frente do peito

    # --- tronco em três blocos: quadril, cintura e peito
    c.bloco("quadril", calca, (0, 0, 0.825), (0.57 * w, 0.285 * w, 0.17), 0.045)
    c.bloco("quadril", preto, (0, 0, 0.905), (0.575 * w, 0.292 * w, 0.045), 0.012, voltas=1)
    c.bloco("quadril", (0.75, 0.70, 0.55), (0, fr * 0.99, 0.905), (0.07, 0.02, 0.05), 0.008, voltas=1)
    c.bloco("tronco", corpo, (0, 0, 0.99), (0.555 * w, 0.275 * w, 0.21), 0.05)
    c.bloco("peito", corpo, (0, 0, 1.225), (lt, pt, 0.36), 0.06)
    c.bloco("pescoco", pele, (0, 0, 1.43), (0.19 * w, 0.18 * w, 0.12), 0.05)

    if traje == "nu":  # músculos em placas baixas
        for x in (1, -1):
            c.bloco("peito", pele, (x * 0.135 * w, fr + 0.002, 1.275), (0.25 * w, 0.045, 0.17), 0.022)
            for k, z in enumerate((0.95, 1.015, 1.085)):
                c.bloco("tronco" if z < 1.06 else "peito", pele, (x * 0.062 * w, fr * 0.93, z),
                        (0.11 * w, 0.035, 0.056), 0.016)
    elif traje == "moletom":
        c.bloco("peito", roupa, (0, 0.13 * w, 1.40), (0.40 * w, 0.17, 0.15), 0.06, (0.35, 0, 0))  # capuz
        c.bloco("peito", escura, (0, -0.02, 1.405), (0.30 * w, 0.27 * w, 0.05), 0.02)
        c.bloco("tronco", escura, (0, fr * 0.95, 0.985), (0.34 * w, 0.03, 0.13), 0.014)       # bolso
        c.bloco("quadril", escura, (0, 0, 0.912), (0.585 * w, 0.30 * w, 0.05), 0.014)          # barra
        for x in (0.055, -0.055):
            c.bloco("peito", (0.92, 0.92, 0.92), (x, fr - 0.006, 1.30), (0.016, 0.014, 0.15), 0.005, voltas=1)
            c.bloco("peito", detalhe, (x, fr - 0.006, 1.215), (0.022, 0.018, 0.03), 0.005, voltas=1)
    elif traje == "regata":
        c.bloco("peito", pele, (0, fr + 0.004, 1.375), (0.22 * w, 0.03, 0.075), 0.014)
    if traje in ("jaqueta", "terno"):
        c.bloco("peito", camisa, (0, fr - 0.001, 1.235), (0.16 * w, 0.018, 0.33), 0.006, voltas=1)
        c.bloco("tronco", camisa, (0, fr * 0.93, 0.99), (0.13 * w, 0.018, 0.16), 0.006, voltas=1)
        for x in (1, -1):
            c.bloco("peito", escura, (x * 0.098 * w, fr - 0.010, 1.295), (0.055, 0.022, 0.20), 0.008,
                    (0, x * 0.22, 0), voltas=1)
    if traje == "jaqueta":
        c.bloco("peito", escura, (0, 0.03, 1.41), (0.29 * w, 0.27 * w, 0.055), 0.02)
        c.bloco("quadril", escura, (0, 0.004, 0.912), (0.585 * w, 0.297 * w, 0.05), 0.014)
        for x in (1, -1):  # listras do ombro
            c.bloco("braco_L" if x > 0 else "braco_R", detalhe, (x * (BX + 0.006), 0, 1.20),
                    (0.232 * w + 0.008, 0.245 * w, 0.03), 0.006, voltas=1)
    if traje in ("uniforme", "terno"):
        for x in (1, -1):
            c.bloco("peito", camisa, (x * 0.062, fr + 0.012, 1.398), (0.10, 0.05, 0.035), 0.01, (0, x * 0.35, 0), voltas=1)
        c.bloco("peito", detalhe, (0, fr - 0.012, 1.372), (0.055, 0.03, 0.042), 0.01, voltas=1)
        c.bloco("peito", detalhe, (0, fr - 0.013, 1.245), (0.062, 0.016, 0.22), 0.006, afina=0.6, voltas=1)
    if traje == "uniforme":
        c.bloco("peito", escura, (0.17 * w, fr - 0.002, 1.25), (0.11, 0.016, 0.10), 0.006, voltas=1)

    if p.get("corrente"):  # corrente de ouro
        for x in (1, -1):
            c.bloco("peito", detalhe, (x * 0.075 * w, fr - 0.022, 1.325), (0.030, 0.026, 0.19), 0.008, (0, x * 0.55, 0), voltas=1)
        c.bloco("peito", detalhe, (0, fr - 0.030, 1.225), (0.085, 0.030, 0.085), 0.014)

    # --- costuras e acabamento
    if traje not in ("nu",):
        for x in (1, -1):
            c.bloco("tronco", escura, (x * 0.279 * w, 0, 0.99), (0.012, 0.06, 0.17), 0.003, voltas=1)
    if traje == "regata":
        c.bloco("tronco", escura, (0, 0, 0.918), (0.562 * w, 0.282 * w, 0.03), 0.008, voltas=1)
        for x in (1, -1):
            c.bloco("peito", escura, (x * 0.235 * w, fr - 0.002, 1.30), (0.022, 0.012, 0.20), 0.004, (0, x * 0.12, 0), voltas=1)
    for x in (1, -1):  # bolsos da calça
        c.bloco("coxa_L" if x > 0 else "coxa_R", sombra_de(calca), (x * (PX * w + 0.135 * w), -0.03, 0.70), (0.018, 0.13, 0.12), 0.006, voltas=1)
        c.bloco("quadril", sombra_de(calca), (x * 0.13 * w, 0.146 * w, 0.80), (0.13, 0.014, 0.10), 0.005, voltas=1)

    # --- braços e pernas
    for s, x in LADOS:
        bx = x * (BX + 0.30 * (w - 1) + 0.12 * (w - 1))
        la, pa = 0.232 * w, 0.24 * w
        manga = roupa if mangas else pele
        punho = roupa if longa else pele
        br, an, ma, de = "braco_" + s, "antebraco_" + s, "mao_" + s, "dedos_" + s
        c.bloco(br, manga, (bx, 0, 1.225), (la, pa, 0.34), 0.06)
        c.junta(br, manga, (bx, 0, COTOVELO), la * 0.90, pa * 0.465)
        if traje == "uniforme":  # manga curta dobrada
            c.bloco(br, escura, (bx, 0, 1.10), (la * 1.06, pa * 1.06, 0.045), 0.012, voltas=1)
        c.bloco(an, punho, (bx, 0, 0.925), (la * 0.94, pa * 0.94, 0.25), 0.045)
        if longa:
            c.bloco(an, escura, (bx, 0, 0.818), (la * 0.98, pa * 0.98, 0.045), 0.014, voltas=1)
        elif traje in ("nu", "regata"):  # faixas de luta no pulso
            for k in range(2):
                c.bloco(an, detalhe, (bx, 0, 0.822 + k * 0.042), (la * 0.99, pa * 0.99, 0.036), 0.012, voltas=1)
        c.bloco(ma, pele, (bx, 0, 0.747), (la * 0.80, pa * 0.88, 0.115), 0.032)
        for k in range(4):
            c.bloco(de, pele, (bx, (-0.075 + k * 0.05) * w, 0.660), (la * 0.42, 0.046 * w, 0.105), 0.016, voltas=1)
        c.bloco("polegar_" + s, pele, (bx - x * 0.03, -pa * 0.47, 0.735), (0.055, 0.05, 0.10), 0.018,
                (0.35, 0, 0), voltas=1)

        lx = x * PX * w
        co, ca, pe, po = "coxa_" + s, "canela_" + s, "pe_" + s, "ponta_" + s
        lp, pp = 0.278 * w, 0.275 * w
        c.bloco(co, calca, (lx, 0, 0.625), (lp, pp, 0.36), 0.05)
        c.junta(co, calca, (lx, 0, JOELHO), lp * 0.90, pp * 0.465)
        c.bloco(ca, calca, (lx, 0, 0.305), (lp * 0.95, pp * 0.95, 0.30), 0.045)
        c.bloco(ca, sombra_de(calca), (lx, 0, 0.175), (lp * 0.98, pp * 0.98, 0.045), 0.014, voltas=1)
        sola = (0.88, 0.88, 0.86) if bota[0] > 0.5 else (0.17, 0.16, 0.16)
        c.bloco(pe, bota, (lx, -0.005, 0.10), (lp * 0.93, pp * 1.0, 0.135), 0.035)
        c.bloco(pe, sola, (lx, -0.005, 0.020), (lp * 0.97, pp * 1.04, 0.040), 0.012, voltas=1)
        c.bloco(po, bota, (lx, -0.175, 0.072), (lp * 0.91, 0.14, 0.085), 0.035)
        claro = (0.93, 0.93, 0.90) if max(bota) < 0.75 else (0.25, 0.25, 0.28)
        for k in range(3):  # cadarço
            c.bloco(pe if k == 0 else po, claro, (lx, -0.118 - k * 0.034, 0.158 - k * 0.018), (lp * 0.44, 0.016, 0.016), 0.004, (0.45, 0, 0), voltas=1)
        c.bloco(po, sola, (lx, -0.178, 0.020), (lp * 0.95, 0.15, 0.040), 0.012, voltas=1)

    cabeca(c, p)
    for _, o in c.pecas:
        pintar(o)
    return c.pecas


def cabeca(c, p):
    pele, cor, detalhe = p["pele"], p["cabelo"], p["detalhe"]
    preto = (0.06, 0.05, 0.06)
    osso = "cabeca"
    z0 = 1.655  # centro
    c.bloco(osso, pele, (0, 0, z0), (0.40, 0.37, 0.385), 0.085, voltas=3)
    f = -0.185  # plano do rosto
    sobr = preto if max(cor) < 0.75 else sombra_de(cor, 0.6)
    bravo = p.get("bravo", 0.18)
    if p.get("alien"):  # olhos grandes e escuros, crista e mandíbula de placas
        for x in (1, -1):
            c.bloco(osso, preto, (x * 0.092, f - 0.002, 1.672), (0.125, 0.020, 0.085), 0.03, (0, x * 0.38, 0))
            c.bloco(osso, detalhe, (x * 0.092, f - 0.012, 1.672), (0.040, 0.012, 0.050), 0.012, (0, x * 0.38, 0), voltas=1)
            c.bloco(osso, cor, (x * 0.215, 0.03, 1.70), (0.05, 0.16, 0.10), 0.02, (0.4, 0, 0))
        for k in range(4):
            c.bloco(osso, cor, (0, -0.12 + k * 0.09, 1.875 - k * 0.012), (0.10, 0.085, 0.12 - k * 0.012), 0.02, (0.35, 0, 0), 0.5)
        c.bloco(osso, preto, (0, f, 1.560), (0.150, 0.012, 0.020), 0.006, voltas=1)
        c.bloco(osso, cor, (0, f + 0.010, 1.500), (0.24, 0.05, 0.05), 0.016)
        return
    if p.get("estilo") != "longo":  # orelhas
        for x in (1, -1):
            c.bloco(osso, pele, (x * 0.208, 0.015, 1.655), (0.035, 0.075, 0.105), 0.014, voltas=1)
    c.bloco(osso, sombra_de(pele, 0.86), (0, f - 0.006, 1.625), (0.036, 0.024, 0.040), 0.010, voltas=1)  # nariz
    for x in (1, -1):
        c.bloco(osso, preto, (x * 0.078, f, 1.668), (0.042, 0.012, 0.070), 0.02)
        c.bloco(osso, (0.97, 0.97, 0.97), (x * 0.078 + 0.009, f - 0.006, 1.685), (0.014, 0.006, 0.020), 0.006, voltas=1)
        c.bloco(osso, sobr, (x * 0.080, f - 0.002, 1.728), (0.085, 0.016, 0.018), 0.006, (0, -x * bravo, 0), voltas=1)
    boca = p.get("boca", "reta")
    if boca == "sorriso":  # meio sorriso de lado
        c.bloco(osso, preto, (-0.012, f, 1.572), (0.085, 0.012, 0.014), 0.005, voltas=1)
        c.bloco(osso, preto, (0.042, f, 1.581), (0.040, 0.012, 0.014), 0.005, (0, -0.65, 0), voltas=1)
    elif boca == "dentes":
        c.bloco(osso, preto, (0, f, 1.573), (0.125, 0.012, 0.046), 0.012)
        c.bloco(osso, (0.96, 0.96, 0.95), (0, f - 0.004, 1.574), (0.105, 0.010, 0.026), 0.006, voltas=1)
    else:
        c.bloco(osso, preto, (0, f, 1.573), (0.090, 0.012, 0.014), 0.005, voltas=1)

    if p.get("barba"):
        c.bloco(osso, cor, (0, -0.006, 1.522), (0.404, 0.372, 0.125), 0.080, voltas=3)
        c.bloco(osso, cor, (0, f + 0.004, 1.512), (0.17, 0.045, 0.085), 0.02)
        c.bloco(osso, cor, (0, f - 0.006, 1.605), (0.15, 0.024, 0.026), 0.01, voltas=1)
    if p.get("oculos"):
        for x in (1, -1):
            c.bloco(osso, preto, (x * 0.082, f - 0.012, 1.675), (0.135, 0.024, 0.075), 0.014)
        c.bloco(osso, preto, (0, f + 0.10, 1.700), (0.412, 0.25, 0.020), 0.006, voltas=1)
    estilo = p.get("estilo")
    if estilo:
        c.bloco(osso, cor, (0, 0.012, 1.812), (0.428, 0.405, 0.105), 0.055)            # topo
        c.bloco(osso, cor, (0, 0.140, 1.700), (0.424, 0.135, 0.26), 0.05)              # nuca
        for x in (1, -1):
            c.bloco(osso, cor, (x * 0.200, 0.03, 1.735), (0.030, 0.19, 0.15), 0.012)   # laterais

    def mecha(x, y, z, tam, rot, afina=0.25):
        c.bloco(osso, cor, (x, y, z), tam, 0.018, rot, afina)

    if estilo == "franja":  # mechas pontudas para baixo, repartidas
        for x, giro, alt in ((-0.165, 0.30, 0.13), (-0.095, 0.22, 0.12), (-0.025, 0.30, 0.095), (0.055, -0.28, 0.11),
                             (0.125, -0.25, 0.13), (0.180, -0.12, 0.15)):
            mecha(x, -0.192, 1.800 - alt * 0.32, (0.092, 0.055, alt), (math.pi, giro, 0))
        for x, y, g in ((-0.12, -0.05, -0.45), (0.0, -0.02, 0.15), (0.12, 0.02, 0.5), (0.03, 0.12, 0.25)):
            mecha(x, y, 1.875, (0.13, 0.13, 0.085), (0.25, g, 0), 0.3)
    elif estilo == "tigela":
        for k in range(5):
            mecha(-0.164 + k * 0.082, -0.192, 1.778, (0.080, 0.048, 0.085), (math.pi, 0, 0), 0.8)
        c.bloco(osso, cor, (0, 0.0, 1.862), (0.32, 0.30, 0.06), 0.03)
    elif estilo == "topete":
        for x, alt, g in ((-0.150, 0.13, -0.16), (-0.052, 0.17, -0.05), (0.050, 0.19, 0.06), (0.150, 0.14, 0.18)):
            mecha(x, -0.115, 1.885, (0.125, 0.20, alt), (-0.55, g, 0), 0.45)
            mecha(x * 0.9, 0.060, 1.870, (0.120, 0.20, alt * 0.7), (-0.70, g, 0), 0.45)
    elif estilo == "espetado":
        for x, y, g, t, alt in ((-0.14, -0.10, -0.55, 0.35, 0.17), (0.0, -0.13, 0.0, 0.45, 0.19), (0.14, -0.10, 0.55, 0.35, 0.17),
                                (-0.15, 0.06, -0.65, -0.1, 0.17), (0.0, 0.02, 0.0, 0.0, 0.22), (0.15, 0.06, 0.65, -0.1, 0.17),
                                (-0.07, 0.15, -0.25, -0.55, 0.17), (0.08, 0.15, 0.3, -0.55, 0.17)):
            mecha(x, y, 1.895, (0.14, 0.14, alt), (t, g, 0), 0.08)
    elif estilo == "longo":
        c.bloco(osso, cor, (0, 0.185, 1.50), (0.38, 0.10, 0.46), 0.045)
        for x in (1, -1):
            c.bloco(osso, cor, (x * 0.205, -0.06, 1.62), (0.05, 0.10, 0.36), 0.02)
            mecha(x * 0.105, -0.192, 1.778, (0.175, 0.05, 0.10), (math.pi, -x * 0.32, 0), 0.4)
    elif estilo == "coque":
        c.bloco(osso, cor, (0, 0.10, 1.905), (0.17, 0.17, 0.13), 0.05)
        c.bloco(osso, detalhe, (0, 0.095, 1.858), (0.13, 0.13, 0.03), 0.01, voltas=1)
    if p.get("faixa"):
        c.bloco(osso, detalhe, (0, 0.004, 1.768), (0.442, 0.418, 0.048), 0.016)
        for x in (0.03, -0.035):
            c.bloco(osso, detalhe, (x, 0.225, 1.66), (0.05, 0.018, 0.20), 0.006, (0.18, x * 4, 0), voltas=1)


# ---------------------------------------------------------------- animações

# Rotações em graus nos eixos do mundo, relativas ao osso pai. X negativo leva braço/coxa para a frente
# e dobra o cotovelo; X positivo dobra o joelho. Braço esquerdo: Y negativo abre, positivo fecha.
APELIDOS = {"q": "quadril", "t": "tronco", "p": "peito", "c": "cabeca",
            "bl": "braco_L", "br": "braco_R", "al": "antebraco_L", "ar": "antebraco_R",
            "ml": "mao_L", "mr": "mao_R", "cl": "coxa_L", "cr": "coxa_R",
            "sl": "canela_L", "sr": "canela_R", "fl": "pe_L", "fr": "pe_R"}


def P(base=None, **k):
    r = dict(base or {})
    for chave, valor in k.items():
        r[APELIDOS[chave]] = valor
    return r


CALMO = P(q=(0, 2, -6), t=(0, -1, 3), p=(-2, -2, 3), c=(3, -3, 4),
          bl=(6, -7, 0), al=(-16, 0, 0), br=(-4, 7, 0), ar=(-18, 0, 0),
          cl=(-8, -5, 0), sl=(13, 0, 0), fl=(-5, 0, -10), cr=(0, 3, 0))
GUARDA = P(bl=(-42, 4, 0), al=(-108, 14, 0), br=(-28, -4, 0), ar=(-118, -16, 0),
           cl=(-28, -9, 0), sl=(34, 0, 0), fl=(-6, 0, 0), cr=(14, 10, 0), sr=(30, 0, 0), fr=(-40, 0, 0),
           q=(0, 0, -16), t=(5, 0, -4), p=(6, 0, -4), c=(4, 0, 22))
NO_AR = P(GUARDA, cl=(-55, -6, 0), sl=(80, 0, 0), cr=(-5, 6, 0), sr=(95, 0, 0), fl=(20, 0, 0), fr=(30, 0, 0))
ALTO = P(CALMO, bl=(-172, -8, 0), br=(-172, 8, 0), al=(-8, 0, 0), ar=(-8, 0, 0))

# golpes: preparação, extensão, um pouco além e volta
JAB = P(GUARDA, bl=(-92, 10, 0), al=(-4, 0, 0), br=(-22, -8, 0), ar=(-125, -18, 0),
        q=(0, 0, -30), t=(10, 0, -14), p=(8, 0, -20), c=(2, 0, 58), cl=(-36, -9, 0), sl=(44, 0, 0))
DIRETO = P(GUARDA, br=(-94, -12, 0), ar=(-4, 0, 0), bl=(-26, 8, 0), al=(-124, 18, 0),
           q=(0, 0, 14), t=(12, 0, 18), p=(8, 0, 24), c=(2, 0, -44), cr=(22, 8, 0), sr=(16, 0, 0), fr=(-30, 0, 30))
CRUZADO_PREP = P(GUARDA, bl=(-30, -62, 0), al=(-92, 0, 0), t=(4, 0, 16), p=(2, 0, 22), q=(0, 0, 0), c=(4, 0, -20))
CRUZADO = P(GUARDA, bl=(-86, 34, 0), al=(-82, 30, 0), t=(10, 0, -24), p=(8, 0, -30), q=(0, 0, -30), c=(0, 0, 66),
            br=(-18, -20, 0))
CHUTE_PREP = P(GUARDA, cr=(-80, 4, 0), sr=(122, 0, 0), t=(-6, 0, -10), p=(-4, 0, -12), bl=(-30, -30, 0))
CHUTE = P(GUARDA, cr=(-116, 6, 0), sr=(6, 0, 0), fr=(34, 0, 0), cl=(4, -6, 0), sl=(14, 0, 0), fl=(-14, 0, 0),
          t=(-16, 0, -20), p=(-12, 0, -22), q=(-6, 0, -24), c=(22, 0, 40), bl=(-20, -48, 0), al=(-60, 0, 0),
          br=(34, 30, 0), ar=(-50, 0, 0))

# nome: [(quadro, pose, altura_do_quadril, giro_do_corpo_x)]  (30 quadros = 1 s)
ANIMACOES = {
    "calmo": [(0, CALMO, 0, 0),
              (30, P(CALMO, p=(-3, 0, 0), c=(2, 0, 0), bl=(8, -9, 0), br=(-2, 9, 0), al=(-19, 0, 0), ar=(-21, 0, 0)),
               0.006, 0),
              (60, CALMO, 0, 0)],
    "parado": [(0, GUARDA, -0.06, 0),
               (9, P(GUARDA, p=(9, 0, -4), bl=(-46, 4, 0), br=(-31, -4, 0), sl=(40, 0, 0), sr=(36, 0, 0)), -0.085, 0),
               (18, P(GUARDA, q=(0, 3, -16), p=(6, -2, -4), al=(-112, 14, 0)), -0.065, 0),
               (27, P(GUARDA, p=(8, 0, -4), bl=(-45, 4, 0), sl=(39, 0, 0), sr=(35, 0, 0)), -0.08, 0),
               (36, GUARDA, -0.06, 0)],
    "soco1": [(0, GUARDA, -0.06, 0), (1, P(GUARDA, bl=(-20, -6, 0), al=(-128, 14, 0), p=(6, 0, 6)), -0.07, 0),
              (4, JAB, -0.07, 0), (5, P(JAB, bl=(-95, 12, 0), p=(9, 0, -23)), -0.07, 0),
              (7, P(GUARDA, bl=(-60, 4, 0), al=(-80, 14, 0)), -0.065, 0), (10, GUARDA, -0.06, 0)],
    "soco2": [(0, JAB, -0.07, 0), (1, P(GUARDA, br=(-6, -10, 0), ar=(-132, -16, 0), p=(6, 0, -18)), -0.08, 0),
              (4, DIRETO, -0.09, 0), (5, P(DIRETO, br=(-97, -14, 0), p=(9, 0, 28)), -0.09, 0),
              (8, P(GUARDA, br=(-55, -6, 0), ar=(-80, -14, 0)), -0.07, 0), (11, GUARDA, -0.06, 0)],
    "soco3": [(0, DIRETO, -0.08, 0), (2, CRUZADO_PREP, -0.10, 0), (5, CRUZADO, -0.09, 0),
              (7, P(CRUZADO, bl=(-82, 46, 0), p=(8, 0, -36)), -0.09, 0), (12, GUARDA, -0.06, 0)],
    "soco4": [(0, CRUZADO, -0.09, 0), (3, CHUTE_PREP, -0.03, 0), (7, CHUTE, 0.0, 0),
              (9, P(CHUTE, cr=(-122, 6, 0), t=(-19, 0, -22)), 0.0, 0), (12, CHUTE_PREP, -0.04, 0),
              (17, GUARDA, -0.06, 0)],
    "gancho": [(0, GUARDA, -0.06, 0),
               (3, P(GUARDA, br=(22, 8, 0), ar=(-96, 0, 0), cl=(-62, -9, 0), sl=(92, 0, 0), cr=(8, 10, 0),
                     sr=(84, 0, 0), t=(20, 0, 10), p=(18, 0, 24), c=(-8, 0, -18)), -0.28, 0),
               (6, P(GUARDA, br=(-128, -8, 0), ar=(-72, 0, 0), t=(-8, 0, -8), p=(-6, 0, -20), q=(0, 0, 4),
                     cr=(12, 8, 0), sr=(6, 0, 0), fr=(24, 0, 0), sl=(12, 0, 0), cl=(-12, -6, 0), c=(-6, 0, 16)), 0.05, 0),
               (8, P(GUARDA, br=(-168, -6, 0), ar=(-30, 0, 0), t=(-12, 0, -10), p=(-10, 0, -24), c=(-10, 0, 20),
                     sr=(8, 0, 0), fr=(34, 0, 0)), 0.09, 0),
               (14, GUARDA, -0.06, 0)],
    "ar1": [(0, NO_AR, 0, 0), (3, P(NO_AR, bl=(-94, 10, 0), al=(-4, 0, 0), p=(10, 0, -24), t=(10, 0, -14),
                                    c=(0, 0, 50), cl=(-30, -6, 0), sl=(40, 0, 0)), 0, 0),
            (8, NO_AR, 0, 0)],
    "ar2": [(0, NO_AR, 0, 0), (3, P(NO_AR, br=(-96, -12, 0), ar=(-4, 0, 0), p=(10, 0, 30), t=(10, 0, 18),
                                    c=(0, 0, -20), cr=(-60, 6, 0), sr=(60, 0, 0)), 0, 0),
            (8, NO_AR, 0, 0)],
    "ar3": [(0, NO_AR, 0, 0), (2, P(NO_AR, cl=(-85, 0, 0), sl=(125, 0, 0), p=(-6, 0, 20)), 0, 0),
            (4, P(NO_AR, cl=(-108, -4, 0), sl=(6, 0, 0), fl=(34, 0, 0), t=(-16, 0, 16), p=(-12, 0, 22),
                  br=(-20, 46, 0), ar=(-60, 0, 0), c=(20, 0, -10)), 0, 0),
            (6, P(NO_AR, cl=(-112, -4, 0), sl=(14, 0, 0), t=(-18, 0, 18), p=(-12, 0, 24), c=(20, 0, -10)), 0, 0),
            (10, NO_AR, 0, 0)],
    "ar4": [(0, NO_AR, 0, 0),
            (4, P(NO_AR, bl=(-172, 16, 0), br=(-172, -16, 0), al=(-48, 0, 0), ar=(-48, 0, 0), t=(-14, 0, 14),
                  p=(-20, 0, 0), c=(8, 0, 0), sl=(110, 0, 0), sr=(115, 0, 0), q=(0, 0, 0)), 0.06, 0),
            (7, P(NO_AR, bl=(-46, 20, 0), br=(-46, -20, 0), al=(-6, 0, 0), ar=(-6, 0, 0), t=(28, 0, 0),
                  p=(30, 0, 0), c=(-16, 0, 0), cl=(-78, -6, 0), sl=(50, 0, 0), cr=(-40, 6, 0), sr=(60, 0, 0),
                  q=(8, 0, 0)), -0.05, 0),
            (9, P(NO_AR, bl=(-34, 20, 0), br=(-34, -20, 0), t=(32, 0, 0), p=(32, 0, 0), c=(-16, 0, 0),
                  al=(-10, 0, 0), ar=(-10, 0, 0)), -0.05, 0),
            (14, NO_AR, 0, 0)],
    "bloqueio": [(0, P(GUARDA, bl=(-74, 30, 0), br=(-70, -30, 0), al=(-116, 10, 0), ar=(-118, -10, 0),
                       t=(14, 0, -4), p=(12, 0, 0), c=(12, 0, 18), cl=(-40, -10, 0), sl=(56, 0, 0),
                       sr=(52, 0, 0)), -0.14, 0)],
    "agarrar": [(0, GUARDA, -0.06, 0),
                (2, P(GUARDA, bl=(-60, -46, 0), br=(-60, 46, 0), al=(-50, 0, 0), ar=(-50, 0, 0), p=(-4, 0, 0)), -0.08, 0),
                (5, P(GUARDA, bl=(-84, 16, 0), br=(-84, -16, 0), al=(-24, 20, 0), ar=(-24, -20, 0), t=(16, 0, 0),
                      p=(14, 0, 0), q=(0, 0, 0), c=(-12, 0, 0), cl=(-52, -8, 0), sl=(60, 0, 0)), -0.12, 0),
                (11, GUARDA, -0.06, 0)],
    "segurar": [(0, P(GUARDA, bl=(-72, 10, 0), br=(-72, -10, 0), al=(-42, 14, 0), ar=(-42, -14, 0), q=(0, 0, 0),
                      t=(-4, 0, 0), p=(-6, 0, 0), c=(0, 0, 0), cl=(-26, -14, 0), sl=(44, 0, 0), cr=(-6, 14, 0),
                      sr=(38, 0, 0), fr=(-28, 0, 0)), -0.12, 0)],
    "arremessar": [(0, ALTO, 0, 0),
                   (4, P(ALTO, bl=(-200, -10, 0), br=(-200, 10, 0), al=(-42, 0, 0), ar=(-42, 0, 0), t=(-14, 0, 0),
                         p=(-20, 0, 0), sl=(30, 0, 0), sr=(30, 0, 0), cl=(-16, -6, 0), cr=(-10, 6, 0)), -0.06, 0),
                   (8, P(CALMO, bl=(-84, -8, 0), br=(-84, 8, 0), al=(-8, 0, 0), ar=(-8, 0, 0), t=(24, 0, 0),
                         p=(22, 0, 0), c=(-16, 0, 0), cl=(-44, -6, 0), sl=(42, 0, 0), cr=(24, 6, 0)), -0.14, 0),
                   (11, P(CALMO, bl=(-38, -8, 0), br=(-38, 8, 0), t=(30, 0, 0), p=(28, 0, 0), c=(-18, 0, 0),
                          cl=(-48, -6, 0), sl=(52, 0, 0), cr=(20, 6, 0)), -0.17, 0),
                   (19, GUARDA, -0.06, 0)],
    "erguer": [(0, P(ALTO, p=(-6, 0, 0), al=(-24, 0, 0), ar=(-24, 0, 0)), 0, 0)],
    "desvio": [(0, CALMO, 0, 0),
               (4, P(CALMO, t=(-10, 14, 0), p=(-12, 26, 0), c=(6, -16, 0), cl=(-14, -6, 0), sl=(30, 0, 0),
                     sr=(36, 0, 0), bl=(-14, -26, 0)), -0.10, 0),
               (9, P(CALMO, t=(-8, 12, 0), p=(-10, 22, 0), c=(4, -12, 0), sl=(26, 0, 0), sr=(30, 0, 0)), -0.08, 0),
               (14, CALMO, 0, 0)],
    "dano": [(0, GUARDA, -0.06, 0),
             (2, P(GUARDA, t=(-14, 0, 6), p=(-20, 0, 12), c=(-26, 0, -6), bl=(-12, -42, 0), br=(-8, 42, 0),
                   al=(-58, 0, 0), ar=(-58, 0, 0), sl=(20, 0, 0)), -0.08, 0),
             (5, P(GUARDA, t=(-8, 0, 2), p=(-10, 0, 4), c=(8, 0, 10), al=(-90, 0, 0), ar=(-94, 0, 0)), -0.11, 0),
             (11, GUARDA, -0.06, 0)],
    "levantar": [(0, P(CALMO, bl=(-10, -44, 0), br=(-10, 44, 0), cl=(-16, -10, 0), sl=(24, 0, 0), cr=(-56, 8, 0),
                       sr=(70, 0, 0), c=(16, 0, 0)), -0.80, -88),
                 (7, P(CALMO, bl=(30, -30, 0), br=(36, 30, 0), al=(-20, 0, 0), ar=(-20, 0, 0), cl=(-70, -8, 0),
                       sl=(95, 0, 0), cr=(-84, 8, 0), sr=(116, 0, 0), t=(30, 0, 0), p=(22, 0, 0)), -0.60, -30),
                 (12, P(GUARDA, cl=(-86, -10, 0), sl=(112, 0, 0), cr=(10, 10, 0), sr=(104, 0, 0), t=(26, 0, 0),
                        p=(16, 0, 0), bl=(-60, -6, 0), al=(-60, 0, 0)), -0.42, 0),
                 (18, GUARDA, -0.06, 0)],
    # o emote de desafio: braço direito dobrado para cima (o dedo é uma peça que o jogo mostra só agora)
    "emote": [(0, CALMO, 0, 0),
              (5, P(CALMO, br=(14, 16, 0), ar=(-70, 0, 0), p=(2, 0, -8)), -0.01, 0),
              (11, P(CALMO, br=(-64, 34, 0), ar=(-112, 0, 0), p=(-6, 0, 12), c=(8, 0, -12), bl=(6, -16, 0)), 0, 0),
              (15, P(CALMO, br=(-56, 34, 0), ar=(-108, 0, 0), p=(-5, 0, 9), c=(6, 0, -10)), 0, 0),
              (32, P(CALMO, br=(-60, 34, 0), ar=(-112, 0, 0), p=(-6, 0, 11), c=(8, 0, -12)), 0, 0),
              (45, CALMO, 0, 0)],
    "vitoria": [(0, CALMO, 0, 0), (6, P(CALMO, t=(14, 0, 0), p=(14, 0, 0), sl=(40, 0, 0), sr=(40, 0, 0),
                                       cl=(-24, -6, 0), cr=(-24, 6, 0), al=(-90, 0, 0), ar=(-90, 0, 0)), -0.12, 0),
                (13, P(CALMO, bl=(-24, -86, 0), br=(-24, 86, 0), al=(-124, 0, 0), ar=(-124, 0, 0), t=(-6, 0, 0),
                       p=(-14, 0, 0), c=(-12, 0, 0), cl=(0, -10, 0), cr=(0, 10, 0)), 0.01, 0)],
}


def _passada(fase, correndo):
    """Pose de uma fração da passada (0..1), com quadril solto e ombros contrários."""
    a = fase * math.tau
    cos, sen = math.cos(a), math.sin(a)
    amp, joelho, braco, cotovelo = (56, 112, 66, 88) if correndo else (32, 60, 26, 20)
    k = {}
    for lado, sinal in (("l", 1), ("r", -1)):
        k["c" + lado] = (-amp * cos * sinal - (12 if correndo else 2), -2 * sinal, 0)
        k["s" + lado] = (8 + joelho * max(0.0, -sen * sinal) ** 1.2 + (16 if correndo else 3), 0, 0)
        k["f" + lado] = (-18 * cos * sinal + 14 * max(0.0, sen * sinal), 0, 0)
        k["b" + lado] = (braco * cos * sinal + (10 if correndo else 2), -(14 if correndo else 9) * sinal, 0)
        k["a" + lado] = (-cotovelo - 22 * max(0.0, -cos * sinal), 0, 0)
        k["m" + lado] = (-10 * cos * sinal, 0, 0)
    torcao = (14 if correndo else 10) * cos
    gingado = (4 if correndo else 6) * sen
    k.update(q=(4 if correndo else 0, gingado, -torcao), t=(16 if correndo else 3, -gingado * 0.6, torcao * 1.1),
             p=(12 if correndo else 1, -gingado * 0.5, torcao), c=(-22 if correndo else -1, gingado * 0.2, -torcao * 0.9))
    return P(**k)


for _nome, _dur, _corre in (("andar", 36, False), ("correr", 20, True)):
    ANIMACOES[_nome] = [(round(_dur * i / 8), _passada(i / 8, _corre),
                         (-0.085 if _corre else -0.035) + (0.095 if _corre else 0.028) * abs(math.sin(i / 8 * math.tau)), 0)
                        for i in range(9)]

# passo de luta: guarda alta, pulinhos curtos e ombro balançando
_PASSO_A = P(GUARDA, cl=(-42, -10, 0), sl=(48, 0, 0), cr=(20, 10, 0), sr=(22, 0, 0), q=(0, 5, -20), p=(9, -3, 4),
             bl=(-50, 6, 0), br=(-24, -6, 0))
_PASSO_B = P(GUARDA, cl=(-14, -9, 0), sl=(30, 0, 0), cr=(2, 10, 0), sr=(52, 0, 0), q=(0, -5, -10), p=(5, 3, -12),
             bl=(-38, 4, 0), br=(-34, -4, 0))
ANIMACOES["gingado"] = [(0, _PASSO_A, -0.10, 0), (4, GUARDA, -0.04, 0), (8, _PASSO_B, -0.10, 0),
                        (12, GUARDA, -0.04, 0), (16, _PASSO_A, -0.10, 0)]
# salto: agacha, estica e recolhe uma perna; na queda, abre os braços
ANIMACOES["pular"] = [
    (0, P(GUARDA, cl=(-60, -8, 0), sl=(90, 0, 0), cr=(-20, 8, 0), sr=(80, 0, 0), t=(20, 0, 0), p=(16, 0, 0),
          bl=(24, -16, 0), br=(24, 16, 0), al=(-40, 0, 0), ar=(-40, 0, 0)), -0.12, 0),
    (4, P(CALMO, cl=(-12, -4, 0), sl=(12, 0, 0), cr=(8, 4, 0), sr=(16, 0, 0), fl=(34, 0, 0), fr=(34, 0, 0),
          bl=(-128, -26, 0), br=(-40, 40, 0), al=(-40, 0, 0), ar=(-60, 0, 0), t=(-8, 0, 0), p=(-12, 0, -8),
          c=(-10, 0, 0), q=(0, 0, -10)), 0.04, 0),
    (13, P(CALMO, cl=(-92, -8, 0), sl=(118, 0, 0), cr=(10, 6, 0), sr=(46, 0, 0), fl=(30, 0, 0), fr=(40, 0, 0),
           bl=(-70, -40, 0), br=(20, 46, 0), al=(-70, 0, 0), ar=(-35, 0, 0), t=(8, 0, 6), p=(6, 0, 10),
           q=(0, 0, -18), c=(8, 0, 8)), 0.02, 0)]
ANIMACOES["cair"] = [(0, P(CALMO, cl=(-34, -10, 0), sl=(40, 0, 0), cr=(-6, 10, 0), sr=(62, 0, 0), fl=(20, 0, 0),
                           fr=(30, 0, 0), bl=(-46, -62, 0), br=(-30, 62, 0), al=(-30, 0, 0), ar=(-30, 0, 0),
                           t=(6, 0, 0), p=(2, 0, 0), c=(14, 0, 0), q=(0, 0, -8)), 0.0, 0)]

# chute rodado: o quadril dá a volta inteira e a perna chega no quadro 7
ANIMACOES["soco4"] = [
    (0, CRUZADO, -0.09, 0),
    (3, P(CHUTE_PREP, q=(0, 0, -170), c=(4, 0, 50), bl=(-40, -20, 0), br=(-60, 20, 0)), -0.02, 0),
    (7, P(CHUTE, q=(-6, -16, -384), cr=(-104, 34, 0), c=(20, 6, 46)), 0.02, 0),
    (9, P(CHUTE, q=(-6, -18, -402), cr=(-110, 30, 0), t=(-19, 0, -22), c=(20, 6, 56)), 0.02, 0),
    (12, P(CHUTE_PREP, q=(0, 0, -388)), -0.05, 0),
    (17, P(GUARDA, q=(0, 0, -376)), -0.06, 0)]


# --- a história: quem serve e quem manda
_SERVO = P(CALMO, t=(14, 0, 0), p=(16, 0, 0), c=(34, 0, 0), q=(0, 0, 0), bl=(-26, 6, 0), br=(-26, -6, 0),
           al=(-34, 0, -34), ar=(-34, 0, 34))
_JOELHOS = P(q=(4, 0, 0), t=(16, 0, 0), p=(18, 0, 0), c=(34, 0, 0), bl=(-52, -4, 0), br=(-52, 4, 0), al=(-14, 0, 0),
             ar=(-14, 0, 0), cl=(-34, -7, 0), cr=(-34, 7, 0), sl=(120, 0, 0), sr=(120, 0, 0), fl=(72, 0, 0), fr=(72, 0, 0))
_CRUZADOS = P(CALMO, q=(0, 0, 0), t=(-3, 0, 0), p=(-8, 0, 0), c=(4, 0, 0), bl=(-26, 8, 0), br=(-48, -8, 0),
              al=(-74, 0, -80), ar=(-62, 0, 84), cl=(-2, -10, 0), sl=(4, 0, 0), fl=(-2, 0, 0), cr=(-2, 10, 0), sr=(4, 0, 0))
ANIMACOES["cabisbaixo"] = [(0, _SERVO, 0, 0), (32, P(_SERVO, p=(19, 0, 0), c=(37, 0, 0)), 0, 0), (64, _SERVO, 0, 0)]
ANIMACOES["ajoelhado"] = [(0, _JOELHOS, -0.47, 0), (32, P(_JOELHOS, p=(23, 0, 0), c=(38, 0, 0)), -0.47, 0), (64, _JOELHOS, -0.47, 0)]
ANIMACOES["cruzados"] = [(0, _CRUZADOS, 0, 0), (34, P(_CRUZADOS, p=(-11, 0, 0), c=(7, 0, 0)), 0, 0), (68, _CRUZADOS, 0, 0)]
ANIMACOES["carregar"] = [(q, P(pose, bl=(-58, 4, 0), br=(-58, -4, 0), al=(-34, 0, 0), ar=(-34, 0, 0), t=(-6, 0, 0),
                               p=(-4, 0, 0), c=(16, 0, 0)), alt, 0) for q, pose, alt, _ in ANIMACOES["andar"]]
# vira as palmas para cima e olha para elas, sem acreditar
ANIMACOES["maos"] = [(0, CALMO, 0, 0), (12, P(CALMO, q=(0, 0, 0), bl=(-30, 4, 0), br=(-30, -4, 0), al=(-76, 0, -14),
                                               ar=(-76, 0, 14), p=(8, 0, 0), c=(34, 0, 0)), 0, 0),
                     (40, P(CALMO, q=(0, 0, 0), bl=(-33, 4, 0), br=(-33, -4, 0), al=(-80, 0, -14), ar=(-80, 0, 14),
                            p=(9, 0, 0), c=(36, 0, 0)), 0, 0)]
ANIMACOES["apontar"] = [(0, CALMO, 0, 0), (6, P(CALMO, q=(0, 0, 8), br=(-92, -4, 0), ar=(-4, 0, 0), p=(2, 0, 10), c=(4, 0, -14),
                                                 cl=(-24, -8, 0), sl=(26, 0, 0)), 0, 0),
                        (30, P(CALMO, q=(0, 0, 8), br=(-90, -4, 0), ar=(-4, 0, 0), p=(3, 0, 10), c=(5, 0, -14),
                               cl=(-24, -8, 0), sl=(26, 0, 0)), 0, 0)]


# quantos quadros cada parte se atrasa em relação ao quadril (arrasto e sobra de movimento)
ATRASO = {"quadril": 0.0, "tronco": 0.6, "peito": 1.1, "cabeca": 2.4, "braco": 1.2, "antebraco": 2.2, "mao": 3.2,
          "coxa": 0.0, "canela": 0.6, "pe": 1.4}

# quanto cada animação fecha a mão (graus): punho cerrado em quase tudo, mão aberta nas demais
PUNHO = {"calmo": 28, "andar": 35, "agarrar": 25, "segurar": 62, "arrastar": 62, "erguer": 12, "arremessar": 20,
         "pular": 30, "cabisbaixo": 40, "ajoelhado": 15, "carregar": 10, "maos": 10, "cair": 8, "desvio": 22, "levantar": 8}
SEM_CHAO = ("ar1", "ar2", "ar3", "ar4", "pular", "cair", "levantar", "ajoelhado")


def limite(v, a, b):
    return max(a, min(b, v))


def mundo_de(graus):
    return Euler([math.radians(v) for v in graus], "XYZ").to_matrix()


def completar(nome, g):
    """Move as juntas extras (pescoço, ombros, dedos, ponta do pé) a partir da pose principal."""
    c = g["cabeca"]
    g["pescoco"], g["cabeca"] = [v * 0.4 for v in c], [v * 0.6 for v in c]
    fecho = PUNHO.get(nome, 92)
    for s, x in LADOS:
        b = g["braco_" + s]
        sobe = 16 * limite((abs(b[0]) - 50) / 110, 0, 1) + 0.12 * abs(b[1])  # ombro acompanha o braço que levanta
        avanca = 14 * limite(-b[0] / 90, -0.6, 1)                            # e avança junto com o soco
        g["ombro_" + s] = (0, -x * sobe, -x * avanca)
        aperto = 92 if nome == "emote" and s == "R" else fecho
        g["dedos_" + s] = (0, x * aperto, 0)
        g["polegar_" + s] = (0, x * aperto * 0.45, 0)
        inclina = g["coxa_" + s][0] + g["canela_" + s][0] + g["pe_" + s][0]
        g["ponta_" + s] = (0 if nome in SEM_CHAO else -limite(inclina, 0, 42), 0, 0)


def altura_no_chao(g):
    """Altura do quadril que encosta o pé mais baixo exatamente no chão."""
    q = mundo_de(g["quadril"])
    menor = 9.0
    for s, x in LADOS:
        coxa = q @ mundo_de(g["coxa_" + s])
        canela = coxa @ mundo_de(g["canela_" + s])
        pe = canela @ mundo_de(g["pe_" + s])
        ponta = pe @ mundo_de(g["ponta_" + s])
        tornozelo = (q @ Vector((x * PX, 0, 0)) + coxa @ Vector((0, 0, JOELHO - QUADRIL))
                     + canela @ Vector((0, 0, TORNOZELO - JOELHO)))
        dobra = tornozelo + pe @ Vector((0, -0.12, 0.05 - TORNOZELO))
        for lado in (0.12, -0.12):
            for z in (tornozelo + pe @ Vector((lado, 0.13, -TORNOZELO)), dobra + ponta @ Vector((lado, 0, -0.05)),
                      dobra + ponta @ Vector((lado, -0.12, -0.05))):
                menor = min(menor, z.z)
    return -(QUADRIL + menor)

CICLICAS = ("calmo", "parado", "andar", "correr", "gingado", "arrastar",
            "cabisbaixo", "ajoelhado", "cruzados", "carregar")


def amostrar(chaves, t, ciclica):
    """Curva suave (Hermite) que passa pelas poses; nos extremos ela desacelera em vez de passar do ponto."""
    tempos = [k[0] for k in chaves]
    fim = tempos[-1]
    if len(chaves) == 1 or fim == 0:
        return chaves[0][1]
    t = t % fim if ciclica else max(0.0, min(fim, t))
    i = max(0, min(len(tempos) - 2, next((n for n, v in enumerate(tempos) if v > t), len(tempos) - 1) - 1))

    def tangente(n, c):
        if ciclica and n in (0, len(tempos) - 1):
            antes, depois = chaves[-2], chaves[1]
            ta, td = antes[0] - fim, depois[0]
            aqui_t, aqui = 0, chaves[0][1][c]
        elif n in (0, len(tempos) - 1):
            return 0.0
        else:
            antes, depois = chaves[n - 1], chaves[n + 1]
            ta, td = antes[0], depois[0]
            aqui_t, aqui = tempos[n], chaves[n][1][c]
        va, vd = antes[1][c], depois[1][c]
        if (vd - aqui) * (aqui - va) <= 0:
            return 0.0
        return (vd - va) / (td - ta)

    t0, t1 = tempos[i], tempos[i + 1]
    h = t1 - t0
    u = (t - t0) / h
    saida = []
    for c in range(len(chaves[0][1])):
        p0, p1 = chaves[i][1][c], chaves[i + 1][1][c]
        m0, m1 = tangente(i, c) * h, tangente(i + 1, c) * h
        saida.append((2 * u**3 - 3 * u**2 + 1) * p0 + (u**3 - 2 * u**2 + u) * m0
                     + (-2 * u**3 + 3 * u**2) * p1 + (u**3 - u**2) * m1)
    return saida


def animar(arm):
    arm.animation_data_create()
    descanso = {b.name: b.matrix_local.to_3x3() for b in arm.data.bones}
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    for nome, quadros in ANIMACOES.items():
        acao = bpy.data.actions.new(nome)
        arm.animation_data.action = acao
        anterior = {}
        ciclica = nome in CICLICAS
        # nos golpes o atraso é pequeno, para o impacto continuar no tempo certo
        peso = 1.0 if ciclica else 0.4
        alturas = [(k[0], (k[2], k[3])) for k in quadros]
        curvas = {pb.name: [(k[0], k[1].get(pb.name, (0, 0, 0))) for k in quadros] for pb in arm.pose.bones}
        for quadro in range(int(quadros[-1][0]) + 1):
            altura, giro = amostrar(alturas, quadro, ciclica)
            graus = {}
            for pb in arm.pose.bones:
                atraso = ATRASO.get(pb.name.partition("_")[0], 0.0) * peso
                graus[pb.name] = amostrar(curvas[pb.name], quadro - atraso, ciclica)
            completar(nome, graus)
            if nome in SEM_CHAO:
                altura *= 0.79  # as poses foram medidas com pernas mais compridas
            else:
                altura = altura_no_chao(graus) + max(0.0, altura) * 0.8
                if nome in ("correr", "arrastar"):  # os dois pés saem do chão no meio da passada
                    altura += 0.05 * abs(math.sin(quadro / quadros[-1][0] * math.tau))
            q0 = graus["quadril"]
            graus["quadril"] = (q0[0] + giro, q0[1], q0[2])
            for pb in arm.pose.bones:
                mundo = mundo_de(graus[pb.name])
                if pb.name.startswith("braco"):  # o ombro só desloca o braço, sem mudar a direção do golpe
                    mundo = mundo_de(graus["ombro_" + pb.name[-1]]).inverted() @ mundo
                g = giro_do_membro(pb.name)
                if g:
                    # braço/coxa: volta à posição natural antes da pose; os de baixo acompanham o eixo girado
                    raiz = pb.name.partition("_")[0] in ("braco", "coxa")
                    mundo = mundo @ g[0].inverted() if raiz else g[0] @ mundo @ g[0].inverted()
                r = descanso[pb.name]
                q = (r.inverted() @ mundo @ r).to_quaternion()
                if pb.name in anterior:
                    q.make_compatible(anterior[pb.name])
                anterior[pb.name] = q
                pb.rotation_quaternion = q
                pb.keyframe_insert("rotation_quaternion", frame=quadro)
                if pb.name == "quadril":
                    pb.location = r.inverted() @ Vector((0, 0, altura))
                    pb.keyframe_insert("location", frame=quadro)
        arm.animation_data.action = None
        trilha = arm.animation_data.nla_tracks.new()
        trilha.name = nome
        trilha.strips.new(nome, int(quadros[0][0]), acao)
        trilha.mute = True
    for pb in arm.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)


def armadura():
    dados = bpy.data.armatures.new("esqueleto")
    arm = bpy.data.objects.new("Esqueleto", dados)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for nome, (cab, cau, pai) in ossos().items():
        b = dados.edit_bones.new(nome)
        b.head, b.tail = cab, cau
        if pai:
            b.parent = dados.edit_bones[pai]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm
