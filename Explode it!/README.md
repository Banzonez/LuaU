# Explode it!

Um jogo de Roblox feito em Luau. A ideia é simples: você cria uma caixa de bloquinhos, pega a bazuca e vê quais pedaços voam quando o foguete bate. Também tem uma pistola para dar dano no impacto do projétil.

## Como jogar

| Controle | O que faz |
| --- | --- |
| Clique esquerdo | Dispara a arma equipada. |
| `Z` | Equipa a pistola. |
| `X` | Equipa a bazuca. |
| `R` | Recarrega. Clicar com a arma vazia também inicia a recarga. |
| Caixa de texto + Enter | Cria um bloco no formato `largura x altura x profundidade`. |

Para ver a destruição de perto, escreva **`8x5x8`** na caixa e aperte Enter. Isso monta 320 cubinhos de `1×1×1` no chão, com a face mais próxima a 10 studs de você. Equipe a bazuca e acerte a lateral. Só os cubinhos destrutíveis perto do impacto se soltam. O servidor aceita até 4.096 peças por caixa.

## Como rodar no Studio

1. Abra o place **Explode it!** no Roblox Studio com o plugin do Rojo instalado.
2. Na pasta que contém este README, rode:

   ```sh
   rojo serve
   ```

3. No Studio, abra o plugin do Rojo, clique em **Connect** e inicie o teste com **F5**.

O repositório contém os scripts e o mapeamento do Rojo. O mapa, os modelos e a interface ficam no place do Studio. O place precisa ter `Gun` e `RocketLauncher` em `ServerStorage`, `ExplosionVFX` em `ReplicatedStorage` e `ScreenGui` com `AmmoLabel` e `TextBox` em `StarterGui`. Se você gerar um place novo com `rojo build`, vai precisar levar esses objetos para ele. [Guia do Rojo](https://rojo.space/docs/v7/getting-started/new-game/)

## Onde mexer

| Quero mudar | Arquivo |
| --- | --- |
| Velocidade dos projéteis, intervalo entre tiros, raio e impulso da explosão | [`GunService.luau`](src/server/GunService.luau) |
| Munição máxima e tempo de recarga de cada arma | [`AMMOS.luau`](src/shared/AMMOS.luau) |
| Distância, tamanho e divisão dos blocos | [`BlockService.luau`](src/server/BlockService.luau) |
| Teclas das armas, HUD e efeito do disparo | [`GunHandler.client.luau`](src/server/GunHandler.client.luau) |
| Leitura do tamanho na caixa de texto | [`BlockConstructor.client.luau`](src/client/BlockConstructor.client.luau) |
| Arma inicial e montagem das ferramentas | [`Initialization.server.luau`](src/server/Initialization.server.luau) |

Para deixar um bloco do mapa destrutível, marque a peça ou o modelo com a tag `Explodible` no Studio. O construtor já marca os modelos que cria. O servidor move os projéteis e decide onde eles bateram. A pistola dá dano na chegada e a bazuca usa o ponto de impacto para procurar os blocos ao redor.
