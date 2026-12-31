# Músicas de fundo

Coloque aqui os arquivos com estes nomes (`.ogg`, `.mp3` ou `.wav`). Eles recomeçam sozinhos quando acabam.
O que faltar usa a reserva; sem reserva, fica em silêncio.

| Arquivo | Onde toca | Se faltar, usa |
|---|---|---|
| `menu` | menu inicial | silêncio |
| `cidade` | andando pela cidade | silêncio |
| `luta` | luta contra um rival | `cidade` |
| `chefe` | luta contra o dono da loja e os alienígenas | `luta` |
| `invasao` | cidade invadida, depois do fim da demo | `cidade` |
| `historia` | reserva de todas as cenas narradas | silêncio |
| `abertura` | "Nessa cidade, todo mundo nasce com um número..." | `historia` |
| `primeiro`, `dez`, `vinte` | capítulos com 1, 10 e 20 fortes derrotados | `historia` |
| `dono` | o dono da loja sai para a praça | `historia` |
| `final` | cutscene da loja e da invasão | `historia` |
| `captura` | o jogador é levado para a nave | `final` |

Só com `menu`, `cidade`, `luta` e `historia` o jogo inteiro já tem trilha.
Depois de colocar os arquivos: `godot --headless --path jogo --import`.
