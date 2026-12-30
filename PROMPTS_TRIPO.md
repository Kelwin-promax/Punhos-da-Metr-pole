# Trocando os modelos pelos do Tripo

Os modelos atuais foram feitos no Blender por script (`blender/gerar_modelos.py`).
Você pode trocar qualquer um sem mexer no código: gere no tripo3d.ai, exporte em `.glb`
e substitua o arquivo de mesmo nome em `jogo/modelos/`.

## Lutadores (`lutador_<nome>.glb`)

Atenção: os lutadores agora são corpos musculosos com esqueleto articulado (parecido com o R15 do Roblox)
(`quadril, tronco, peito, cabeca` e, de cada lado, `braco, antebraco, mao, coxa, canela, pe`), que o ragdoll usa.
Só troque por um modelo do Tripo se ele usar esse mesmo esqueleto.

Base para todos: *"anime fighting game character, full body, T-pose, cel shaded, low poly,
clean flat colors, no background"*, mais:

| Arquivo | Acrescentar ao prompt |
|---|---|
| lutador_heroi | young hero, spiky black hair, blue headband, orange tank top, navy pants, blue gloves |
| lutador_tico | small skinny boy, spiky brown hair, green shirt, white gloves |
| lutador_nara | athletic woman, long pink hair, purple outfit, pink gloves |
| lutador_brutus | huge muscular bald man with beard, grey shirt, brown pants, red gloves |
| lutador_zeca | cyan mohawk, teal vest, white pants, black gloves |
| lutador_vulcano | big fighter, fiery orange spiky hair, red outfit, golden headband |
| lutador_mestre | old martial arts master, white hair bun, white gi, black belt |

Cuidados:
- Altura de cerca de 1,85 m, pés na origem, de frente para +Z.
- O modelo precisa de esqueleto e animações com estes nomes:
  `calmo, andar, parado, correr, soco1, soco2, soco3, soco4, gancho, ar1, ar2, ar3, ar4, bloqueio, agarrar, segurar, arremessar, erguer, dano, levantar, emote, desvio, vitoria`.
  O auto-rig do Tripo não cria essas animações. O caminho é abrir o modelo no Blender,
  ligar a malha ao esqueleto deste projeto (pesos automáticos) e exportar.
  Um modelo sem elas aparece no jogo, mas parado.

## Objetos da cidade

Sem animação: é só substituir. Origem na base e tamanho parecido com o atual.

| Arquivo | Prompt |
|---|---|
| carro | low poly cartoon red sedan car |
| caixote | low poly wooden crate |
| lixeira | low poly green street trash can |
| barril | low poly blue metal barrel |
| hidrante | low poly red fire hydrant |
| banco | low poly wooden park bench |
| poste | low poly street lamp post |
| pedra | low poly grey boulder |
| boneco | low poly training dummy on wooden stand |
