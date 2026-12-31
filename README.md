# Punhos da Metrópole

Jogo de luta 3D em estilo anime numa cidade destrutível. Godot 4.7 + modelos gerados no Blender.

## Jogar

```powershell
godot --path jogo
```

| Ação | Teclado / mouse | Controle |
|---|---|---|
| Mover / câmera | WASD / mouse | analógicos |
| Correr | W duas vezes seguidas e segurar | |
| Combo no chão (4 golpes) | botão esquerdo, clicando sem parar (ou J) | X |
| Jogar o rival para o alto | Espaço + botão esquerdo | A + X |
| Sequência aérea | pular e clicar sem parar | |
| Agarrar | segurar o botão direito (ou K) | Y |
| Girar o que está nas mãos (pessoa ou objeto) | A, D, A, D... segurando o botão direito | |
| Arremessar | soltar o botão direito | |
| Body slam no chão | agarrando, C | RB |
| Golpe para baixo (abre a rua para o esgoto) | no ar, Espaço + botão esquerdo | |
| Investida pelo pescoço | agarrando, W duas vezes (com força 7+, atravessa prédios e só para se você soltar o botão direito) | |
| Correr na parede | correndo, pular contra uma parede alta (velocidade 4+; de 15 em diante sobe sem limite); Espaço salta | |
| Queda livre com alguém | na investida, pular contra a parede e apertar Espaço lá em cima; cada 12 m somam mais um golpe | |
| Soco em corrida | correndo, botão esquerdo: lança conforme o nível e o NPC compra a briga | |
| Quebrar o caminho na parede | correndo na parede, botão esquerdo (paredes com força 7; o teto do esgoto, sempre) | |
| Soltar-se de um agarrão | botão direito (na investida de quem tem força 7+, segurar por 10 s) | Y |
| Defender | E | LB |
| Pular (segurar para o pulo inteiro; a altura cresce com a velocidade) / esquiva | Espaço / Shift | A / B |
| Desafiar um rival (emote) | F (ou 3 socos) | direcional baixo |
| Entrar na loja | G | direcional cima |
| Travar mira / pausa | Tab / Esc | R3 / Start |

Os rivais não atacam sozinhos: use o emote ou dê três socos (eles desviam e partem para cima).

O minimapa (canto superior esquerdo) gira com a câmera: amarelo = NPC, vermelho = rival, cinza = derrotado,
verde = loja, azul = rampa do esgoto; apagado = em outro nível. O chefe (laranja) aparece mesmo de longe.
A setinha vermelha aponta o inimigo mais próximo, com a distância. A velocidade de corrida cresce com o nível.

## História

Nessa cidade todo mundo nasce com um número em cima da cabeça: os fortes mandam e os fracos servem. O protagonista nasceu
nível 1 e descobre que é o único que consegue subir de nível.

- `scripts/historia.gd`: abertura e capítulos (1, 10, 20 e 30 derrotados), narrados no estilo dos vídeos curtos. Esc ou Enter pula;
  "REVER A HISTÓRIA", no menu, repete a abertura.
- `scripts/narrador.gd`: lê as frases com a voz em português do aparelho, quando há uma (desliga no menu).
- `scripts/servidao.gd`: quem tem nível 6 ou mais anda cercado de gente nível 1, que fica livre quando ele cai.
- `scripts/musica.gd`: trilha de fundo; os nomes dos arquivos estão em `jogo/musicas/LEIA-ME.md`.

## Treino, dinheiro e loja

Cada soco em objeto, árvore, boneco, parede ou na loja treina força e velocidade sozinho.
Vencer rivais paga dinheiro; a loja de esteroides da praça multiplica o ganho de treino por um tempo
(as doses se somam: x2 e depois x3 dão x5, com os tempos somados)
e nenhum golpe a destrói. Impact frames podem ser desligados no menu.

## Cidade e esgoto

Oitenta prédios em avenidas largas, com uma praça no centro e 30 NPCs espalhados. Embaixo de tudo há um esgoto
de 12 m de altura onde todos andam e lutam; entra-se pelas rampas (placa "ESGOTO", luz verde) ou abrindo o chão.

As paredes do esgoto se quebram com força 7, como os prédios; quem perde o alicerce desaba na rua. Golpe para baixo
e body slam cavam o piso, e o uppercut lá embaixo rompe o teto e joga o rival para a rua.

## Final da demo

Quem é derrotado fica apagado no chão para sempre. Quando os 30 caem, o dono da loja (nível 60) sai para a praça e
ataca quem chega perto. Vencê-lo libera o treino infinito x100, que dobra a cada novo derrotado, e começa a
cutscene final (Esc pula). O dono termina estirado sobre as ruínas da loja, onde as
naves cravam um pilar alienígena que nada quebra: bater nele treina 3x mais. Os alienígenas patrulham as ruas: quem entra no campo de visão deles
é caçado por todos os que o virem. Dá para despistá-los (12 s fora de vista). Perder para eles leva à cutscene da captura
(`scripts/captura.gd`) e à tela "CONTINUA NA PARTE DOIS". Depois do "FIM DA DEMO" dá para continuar na cidade invadida e enfrentar os cinco
alienígenas (níveis 80 a 120); os robôs gigantes e as naves são só cenário.

## Força e destruição

| Força | O que muda |
|---|---|
| 1 | quebra caixotes, lixeiras e barris |
| 3 | arranca bancos, postes e hidrantes |
| 4 | quebra árvores e vitrines; o fim do combo gera onda de choque |
| 5 | destrói carros e levanta pedras |
| 6 | levanta e arremessa carros; quebra o chafariz |
| 7 | abre buracos nas paredes, em volta de onde bate; o raio cresce com a força (cerca de 2,3 m com força 9 e 6 m com força 20); a investida atravessa prédios e o corpo arremessado abre buracos conforme a força de quem jogou |
| 9 | o fim do combo abre crateras |

Um prédio que perde a base (menos de 45% da parede de um andar, ou o centro sem apoio) tomba inteiro para o
lado aberto, encosta no vizinho sem atravessá-lo e fica apoiado ali. Caído, ainda pode ser quebrado a golpes.

## Desenvolvimento

- Gerar modelos: `blender --background --python blender/gerar_modelos.py` (só alguns: acrescente `-- carro banca` no fim; `-- objetos` refaz todos os objetos). Depois, `godot --headless --path jogo --import`
- Testes: `godot --headless --path jogo --fixed-fps 60 -- --teste`
- Versão web: `godot --headless --path jogo --export-release Web ../build/web/index.html`
  (precisa de `tools/web_nothreads_release.zip`, extraído dos export templates do Godot 4.7.2).
  Depois copie `build/web/*` para `Portfolio/public/luta-na-cidade/`.

Veja também `MELHORIAS.md` e `PROMPTS_TRIPO.md`.
