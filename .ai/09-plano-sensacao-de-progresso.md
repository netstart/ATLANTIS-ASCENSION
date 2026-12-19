# 09 — Plano de direção: a sensação de progresso

> Pedido do mantenedor (18/12/2026): "O jogo não transmite a sensação de progresso, principalmente durante as fases."
> Este documento é o plano de direção (game design, arte, áudio, UI e técnico) para resolver isso. Ele não muda o
> plano mestre. Ele acrescenta um eixo novo: **cada fase é uma subida**.

---

## 1. Diagnóstico: por que hoje a fase parece uma esteira

Evidências. Capturas da partida do bot (c1m1, semente 7) aos 10 s, 80 s e 160 s, e leitura do código:

| # | Problema | Evidência | Efeito no jogador |
|---|---|---|---|
| 1 | **O cenário não muda dentro da fase.** Ao longo da missão inteira há um único `backdrop` com paleta fixa. | `ocean_backdrop.gd`: a paleta vem do capítulo. As capturas aos 10, 80 e 160 s são quase idênticas. | Esteira. Não há lugar de onde se sai e lugar aonde se chega. |
| 2 | **Não há relógio visível.** A fase dura de 2 a 5,5 min e o HUD não mostra quanto falta. | `Sim.progress()` existe (`sim.gd:1185`), mas só a tela de derrota o lê. | "Quando isso acaba?". O cansaço chega antes do clímax. |
| 3 | **O ritmo é plano e sorteado.** `fill()` sorteia uma onda do capítulo a cada ~3,6 s, com a mesma densidade do início ao fim. | `gen_missions.py:121-139`: são 1.204 ondas de enchimento nas 40 missões. | Não há crescendo, nem respiro, nem "trecho vencido". |
| 4 | **Vencer uma onda não dá retorno.** | Não existe aviso de onda limpa nem bônus de formação. Só há popups de pontos. | Abater vira ruído. Não existe micro-meta. |
| 5 | **O poder cresce, mas não é celebrado.** O leque abre (3 feixes aos 10 s, ~7 aos 160 s; DPS de 60 a 175 em `weapons.json`). Mas o teto (3 ou 4) chega cedo, um acerto tira um nível sem contrapeso, coletar não tem cerimônia e a nave não muda durante a fase, porque a pintura segue o hangar. | Capturas de 10 s × 160 s. `ship_livery.gd`. `sim_player.gd:113-133`. | Depois do teto não há mais para onde crescer. Coletar um orbe não emociona. |
| 6 | **A música é plana.** Há uma faixa por capítulo, e a "intensidade" é só um equalizador no multiplicador. | `audio_manager.gd:179-200`. As operações `music_layer` e `checkpoint` estão planejadas e nunca foram feitas (`stage_script.gd:6`). | O ouvido não percebe a subida. |
| 7 | **A recompensa fica toda no fim.** Orichalcum, pérolas, estrelas e nota só aparecem na tela de resultado. | `results_screen.gd`. | Durante a fase o jogador não sente que está ganhando nada além de pontos. |
| 8 | **A dica do tutorial cobre o topo.** Ela tapa ~15% do campo justamente onde os inimigos entram. | Captura de 10 s. | Pequeno, mas suja a primeira impressão. |

**Conclusão do diretor.** O jogo tem *sistemas* de sobra: poderes, Ecos de Estilo, Arca, cidade, temporada. O que
falta é *dramaturgia*. Nenhum desses sistemas conta a história "eu estou subindo". O nome do jogo é **Ascension**, a
campanha sobe do abismo à órbita, e a fase não sobe nada.

---

## 2. A visão: "Cada fase é uma subida"

Uma frase guia todas as decisões:

> **O jogador começa a fase no escuro, fraco e fundo, e termina na luz, forte e no alto. E vê, ouve e sente cada
> metro dessa subida.**

Isso vale nos cinco sentidos do jogo:

| Canal | Início da fase | Meio | Fim |
|---|---|---|---|
| **Espaço** (cenário) | Fundo, escuro, neblina densa | Marcos passam (portões, estátuas); a luz cresce | Rompe a superfície ou a nuvem, e a paleta do próximo capítulo aparece |
| **Tempo** (HUD) | Medidor na altura do nó da fase na Carta | Marcos ficam para trás com carimbo | Medidor no topo: "SUPERFÍCIE" |
| **Poder** (nave) | Tiro fino, nave nua | Núcleos montam peças na nave | Nave completa, aura de Ascensão |
| **Som** | Música abafada, só pulso | As camadas abrem | Tema inteiro; o chefe derruba tudo para o silêncio |
| **Ganho** | Bandeja vazia | Pérolas e orichalcum caem na bandeja do HUD | A tela de resultado mostra quanto você subiu na Carta |

---

## 3. Os sete pilares

### Pilar A — O Profundímetro (progresso espacial visível)

**O que é.** Um medidor vertical fino, de 3 px, na borda **oposta aos botões** (direita para destros, esquerda para
canhotos). Vai de logo abaixo do HUD até acima da nave e mostra a rota da fase:

- **Marcador da nave**, um pequeno triângulo com o brilho da cor da nave, que sobe com `Sim.progress()`.
- **Ícones de marco** nos pontos de evento do roteiro: elite (losango), chefe intermediário (coroa pequena), clima
  (gota ou raio), cápsula de resgate (anel) e o fim (chefe grande ou "SUPERFÍCIE").
- **Altura na Carta**, ao lado do marcador. A **fonte única** é a Carta da Ascensão (`map_screen.gd`): 11 estratos
  de `STRATUM` = 760 unidades, do hadal (capítulo 10) embaixo até o capítulo 9 no topo, e o `y` de cada nó. A fase vai
  do `y` do seu nó até o `y` do nó seguinte. O número mostrado é essa altura convertida numa escala fixa da Carta
  (um único fator, sem números inventados por capítulo), com o rótulo do estrato: "Abismo", "Superfície",
  "Estratosfera", "Órbita". Assim o medidor da fase e o mapa contam a mesma subida.
- **Fantasma "Quase lá".** Um traço coral no ponto onde o jogador morreu na última tentativa, e um traço dourado na
  altura do recorde de pontos. Passar do traço coral gera o momento **"Novo trecho!"**: um carimbo pequeno e um tom
  de sonar.
- Ao passar por um marco, o ícone pulsa e vira "conquistado" (contorno cheio), com um som curto de sonar
  ascendente.

**Por que funciona.** Responde "quanto falta?" sem texto, transforma cada chefe intermediário numa meta visível e
reaproveita a dor da derrota (o traço "Quase lá") como motivação.

**Técnico.** Só leitura da Sim, sem mudar o determinismo. Os marcos vêm dos eventos do `mission` já carregado
(`miniboss`, `boss`, `weather`, `capsule`, `end`). O relógio do roteiro pausa durante os chefes, então o medidor
para também, o que está correto: o chefe é "a porta".

### Pilar B — A paisagem sobe (cenário com arco dentro da fase)

1. **Gradiente de profundidade.** O `OceanBackdrop` ganha `progress` (0 a 1, só leitura). Ao longo da fase:
   - `deep` e `mid` clareiam até ~25%;
   - os raios de luz (`rays`) e as cáusticas crescem;
   - a neblina recua;
   - a densidade de partículas muda (menos neve marinha, mais bolhas subindo).
   
   **Regra dura:** a luminância nunca passa de `lit`. O teste de contraste de 4,5:1 em `tests/flow_tests.gd` precisa
   rodar em progress 0, 0,5 e 1.
2. **Marcos de trecho** (um por fronteira de seção, 3 por fase). É uma estrutura grande que passa sob a câmera a 0,5x
   de parallax, como um portão de Atlântida, a estátua de um titã, o casco de um navio afundado ou o anel de uma
   estação orbital. É a "placa de quilometragem" física. Há um catálogo por capítulo (3 marcos × 10 capítulos, feitos
   por procedimento como as `ruins`, sem asset novo de terceiros).
3. **Rompimento final.** Só na **última missão do capítulo** (m3, ou a rota escolhida). Nos últimos ~8% da fase (ou
   ao morrer o chefe final), a paleta faz uma transição de 1,5 s para a do **próximo** capítulo. Nas m1 e m2 a fase só
   clareia dentro da paleta do próprio capítulo, sem trocar:
   - **Rompimento de superfície:** um flash de espuma, uma linha d'água que desce pela tela e o som de "splash" grave.
   - **Rompimento de nuvem.**
   
   É o "chegamos" que fecha a fase e já mostra a próxima.
4. **Ocean Shift no meio.** O `ocean_shift` que já existe passa a acontecer sempre na fronteira da Escalada para o
   Clímax. Ele ganha a função dramática de "virada".

### Pilar C — Ritmo autoral em atos (a fase tem roteiro, não sorteio)

Cada missão passa a ter **4 trechos nomeados**. O `gen_missions.py` os monta a partir de uma **curva de
intensidade** em vez do `fill()` uniforme:

| Trecho | % da fase | Intensidade (ondas/s relativa) | Conteúdo |
|---|---|---|---|
| **I. Descida** (abertura) | 0–20% | 0,6 → 0,8 | Inimigos básicos do capítulo; ensina o padrão novo da fase |
| **II. Escalada** | 20–50% | 0,8 → 1,1, com 1 respiro | Entra o inimigo "da fase"; elite em 1/4; chefe intermediário no fim |
| **III. Virada** | 50–80% | 1,0 → 1,3 | Ocean Shift ou clima; combinações de inimigos; elite em 3/4 |
| **IV. Rompimento** (clímax) | 80–100% | 1,3 de pico, e então o silêncio | Onda final "parede", depois o chefe ou o set piece de saída |

- **Nomes de trecho** (i18n nos 11 idiomas), anunciados com uma faixa discreta de 1,2 s, mais o carimbo da
  profundidade. Exemplos para o capítulo 1, Atlântico: *Fenda Escura → Campo de Colunas → Portão de Coral → Luz da
  Superfície*. Não use texto grande no centro: o anúncio vai na altura do HUD, em versalete, como uma legenda de
  filme.
- **Ondas com ordem.** Os pools do capítulo ganham `tier` (1 básico, 2 médio, 3 pesado). O trecho I sorteia só do tier
  1, o II introduz o tier 2 e o III e o IV misturam tudo. O jogador *vê* os inimigos ficarem mais perigosos.
- **Respiros.** 2 a 3 s sem ondas depois de cada chefe intermediário e antes do Rompimento. O contraste é o que faz o
  pico parecer pico.
- **Trecho vencido.** Ao fechar um trecho, a tela mostra uma tarja de 1,5 s, *"PORTÃO DE CORAL — 92% abatidos · A"*,
  mais uma chuva curta de pérolas e um bônus. A nota do trecho (C a SS) usa a mesma régua do `grade.gd`, aplicada ao
  trecho. Isso transforma uma fase de 4 minutos em 4 metas de 1 minuto.
- **Bônus de formação.** Ao destruir a formação inteira (todos os `count` da onda), aparece "+FORMAÇÃO", a última nave
  da onda solta uma medalha e toca um tom que sobe dentro da corrente. Cada onda vira uma micro-meta.
- **Operação `checkpoint`** (já planejada, nunca feita), na forma barata: ao usar o "reviver", a nave renasce com a
  tela limpa de balas e 2 s de invencibilidade, **e o relógio continua**. Nada volta no tempo: rebobinar ou guardar o
  estado da Sim pesaria nos replays e no co-op. Voltar ao início do trecho fica como decisão separada, de risco alto,
  só se o playtest pedir.
- **Operação `music_layer`** (já planejada) nas fronteiras de trecho. Veja o Pilar E.

### Pilar D — Poder que se vê e se conquista (a fantasia de crescer)

1. **Abrir a curva de poder.** Hoje o nível 1 já é forte demais visualmente e o máximo chega cedo. A proposta é ir do
   tiro fino ao tiro de chefe:
   O leque atual (3 feixes no nível 1 até ~7 no teto) **fica como está**: a abertura não pode ficar mais fraca. O que
   muda é o que vem depois do teto:
   - **No teto (3 ou 4):** as "asas de fogo" laterais (as armas de asa da pintura passam a atirar; isso resolve a
     pendência de `.ai/03:613`, `firing`).
   - **Nível Ascensão (novo, um acima do teto, só dentro da fase):** liberado pelo núcleo do chefe intermediário com a arma no
     máximo. O tiro ganha cor dourada e um brilho de rastro, e a nave ganha aura.
   
   O DPS total é reequilibrado para que os tempos de `boss_timing.gd` fiquem na faixa atual (2 a 5,5 min).
2. **Nave que se monta durante a fase.** A pintura (`ship_livery.gd`) ganha uma camada **temporária da corrida**: a
   cada nível de arma conquistado na fase, acende uma peça a mais da evolução do hangar (por exemplo, hangar 3 mais 2
   níveis na fase mostra a peça do nível 5 em holograma ciano). A peça já existe em `gen_livery.py`, então não há arte
   nova, só um shader de holograma. A pintura definitiva do hangar continua sendo a recompensa de longo prazo, e a
   da fase é uma *prévia*. A prévia vende o upgrade permanente. Com o hangar já no nível 10 não há peça a mostrar: a
   pintura ganha só o brilho dourado da coroa, que cresce com o nível da arma.
3. **Cerimônia de upgrade** (0,4 s; a experiência do jogador está acima de tudo):
   - micro-pausa de 60 ms;
   - anel de luz saindo da nave;
   - um tom que sobe um semitom por nível, para o ouvido contar os níveis;
   - os pips de arma no HUD "estalam";
   - uma legenda de 1 s, *"NÍVEL 3 · TRIDENTE"*.
4. **Perder poder sem frustrar.** Ao levar dano, o nível perdido vira uma **bolha de poder** que flutua devagar para
   cima por 3 s e pode ser recapturada. Mantém a tensão e tira a punição seca. A mecânica é genérica, sem cópia de
   nenhum jogo.
5. **Sobrecarga.** Um orbe coletado com a arma no máximo deixa de ser desperdício: vira "SOBRECARGA", com 1 s de tiro
   dourado, uma medalha e mais carga de Corrente.

### Pilar E — A música sobe junto

Isso funciona com o OGG único atual, sem stems novos obrigatórios:

| Trecho | Tratamento |
|---|---|
| I. Descida | Filtro passa-baixa em ~900 Hz que **abre com `progress`** até o fim do trecho; volume −3 dB |
| II. Escalada | Filtro aberto; entra uma camada de percussão em laço (síntese própria, como em `mix_alert_audio.py`, sincronizada ao BPM da faixa) |
| III. Virada | Faixa inteira, mais um realce de agudos (o EQ atual vira piso, não teto) |
| Antes do chefe | **Queda para o silêncio**: 1,5 s só com pulso de sonar e sirene. O contraste é o que faz o chefe chegar |
| Rompimento | Estouro: tema do chefe ou, na saída, o jingle de vitória com a passagem para a superfície |

Cada trecho vencido toca um *stinger* curto (2 a 3 notas ascendentes, na tonalidade da faixa, por síntese). O ouvido
aprende "subi mais um degrau".

### Pilar F — Ganho sentido durante a fase, e não só no fim

1. **Bandeja do saque.** Abaixo da pontuação, uma linha pequena com ícones: orichalcum, pérolas e cápsulas
   resgatadas, contando ao vivo. É o mesmo cálculo de `economy.gd`, mostrado durante a corrida, sem mudar a regra.
2. **Estrelas ao vivo.** Quatro pips de estrela ao lado da pontuação:
   - "concluir" fica sempre aceso em contorno;
   - "sem dano" fica aceso e **trinca com som de vidro** no primeiro acerto;
   - "abatidos marcados" é um contador;
   - "objetivo" acende ao cumprir.
   
   Isso cria stakes durante a fase.
3. **Nota ao vivo por trecho** (Pilar C). O jogador sabe como está indo antes do resultado.
4. **Ecos de Estilo** que já existem ganham lugar fixo na fronteira de trecho, resumidos na tarja de "trecho
   vencido", em vez de competir com os tiros.

### Pilar G — Entre fases: a subida continua

1. **A tela de resultado abre com a subida.** Antes do placar, o Profundímetro aparece grande, o marcador sobe de
   do nó de partida ao de chegada da Carta em 1,2 s, com os marcos conquistados acendendo em sequência e a frase "Você subiu N" (altura da Carta). A tela
   segue como já é.
2. **O mapa anda.** Ao voltar para a Carta da Ascensão, a nave voa do nó vencido até o próximo nó, com rastro, e o nó
   novo "acende". Hoje o nó só aparece aberto.
3. **Barra do capítulo** no cartão de missão: "Capítulo 3 · 2/3 · −1.600 m até a superfície".
4. **Subida do hangar com cerimônia.** Ao subir o nível da nave, a peça nova da pintura se monta em câmera lenta, a
   mesma peça que o jogador viu em holograma durante a fase (Pilar D2). Fecha o laço "vi, quis, conquistei".

### Modos, co-op e ranking

- **Abismo Infinito.** Não há fim, então `progress()` não tem sentido. O medidor vira um contador de profundidade
  que sobe sem teto, com um traço no recorde de profundidade. Os trechos são as profundidades que o modo já anuncia.
- **Segunda Maré.** Usa os mesmos roteiros, então tem os mesmos trechos e o mesmo medidor. O fantasma "Quase lá" é
  guardado à parte por modo.
- **Co-op em rede local.** Tudo o que muda a Sim (bônus de formação e de trecho, bolha de poder, renascer limpo,
  `section`) precisa entrar no passo travado das duas máquinas, com teste de determinismo em co-op. A bolha de poder
  é de quem a perdeu (só ela recaptura). Cada jogador vê o próprio medidor e o próprio fantasma; os marcos são
  comuns.
- **Ranking do Play Games.** Os bônus de formação e de trecho mudam a pontuação e, com ela, o ranking. Ao lançar,
  registrar que os recordes de antes e de depois não são comparáveis; avaliar um ranking novo por temporada.
- **PC deitado.** No desktop os painéis laterais têm espaço de sobra: o medidor vai para o painel, grande, com os
  nomes dos trechos escritos. A faixa de 3 px é só do retrato.

---

## 3B. Mais melhorias, aprendidas com outros jogos

> Pedido do mantenedor (18/12/2026): "ainda é pouco, busque como em outros jogos". Cada item diz o que o jogo de
> referência faz, o que pegamos (só a **mecânica**, nunca arte, nome, interface ou música) e como fica no Atlantis.
> Itens que já existem no Atlantis foram deixados de fora ou entram como "subir de nível" do que já existe.

### O que já existe e só precisa aparecer

O jogo já tem quatro coisas que fazem o trabalho certo, mas o jogador não as percebe:

- **Rank oculto** (`sim.gd:82`, `:374`): sobe com o tempo e com a arma forte, e cai ao morrer.
- **Fantasma do Abismo** (`game.gd:48`): o recorde voa junto numa segunda Sim.
- **Bênçãos** com oferta de 1 entre 3 (`sim.gd:476`).
- **Revisões da Sim** (`sim_revision.gd`): replays e Fantasmas antigos rodam com as regras da época. Isso resolve o
  risco de replay da seção 8.

Vários itens abaixo apenas **mostram** o que já está lá.

### H. Parciais contra o recorde ao vivo

**Referência.** *Trackmania* e os cronômetros de speedrun (LiveSplit): em cada checkpoint o jogo mostra a diferença
para o recorde pessoal, azul quando você está à frente e vermelho quando está atrás.

**No Atlantis.** Em cada fronteira de trecho (Pilar C), o placar do jogador é comparado ao do **Fantasma** no mesmo
ponto, que já roda numa segunda Sim:

- mostra **"+12.400"** em ciano quando você está à frente e **"−3.100"** em coral quando está atrás, por 1,5 s, ao
  lado do carimbo do trecho;
- o marcador do Fantasma aparece no Profundímetro como um traço translúcido. Ver que você "ultrapassou o seu eu de
  ontem" é progresso puro;
- sem Fantasma (opção desligada), compara com as parciais gravadas: são 4 números por missão no save.

**Por quê.** Transforma cada trecho numa corrida contra si mesmo. Custo P, só visão. Entra na 1.40.0, junto com os
trechos.

### I. Bandeiras de onda gigante no medidor

**Referência.** *Plants vs. Zombies*: a barra de progresso da fase tem bandeiras que marcam as ondas grandes, com o
aviso "uma onda enorme se aproxima".

**No Atlantis.** O pico de cada trecho III e IV vira um evento autoral, a **Muralha**: uma onda densa de 8 a 10 s.

- No Profundímetro ela aparece como uma bandeira de coral desde o começo da fase. O jogador vê o perigo chegando.
- 3 s antes, toca a trompa (já existe em `mix_alert_audio.py`) e uma faixa avisa: *"MURALHA À FRENTE"*.
- Sobreviver sem perder vida dá "MURALHA ROMPIDA" e uma chuva de pérolas.

**Por quê.** Antecipação é metade do prazer. O medidor deixa de só informar e passa a criar expectativa. Custo P no
gerador de missões, mais o evento. Entra na 1.40.0.

### J. A esquadrilha cresce: os resgatados lutam com você

**Referências.**
- *Gradius*: as "opções", naves pequenas que seguem a sua e copiam o tiro.
- *Galaga*: resgatar a nave capturada dobra o seu poder.
- *Star Fox*: alas que voam junto.

**No Atlantis.** Cada cápsula resgatada na fase (`hazards.gd:96`) vira um **Atlante de escolta**, um drone pequeno
com o brilho da cápsula:

- segue a nave em fila, como as opções, e dispara um feixe fraco na direção do tiro principal;
- no máximo 3 por vez; a cápsula seguinte vira bônus de pontos;
- ao levar dano, o último drone se sacrifica no lugar de um nível de arma, com uma explosão em bolha e uma fala de
  rádio;
- ao fim da fase, os drones sobem para a cidade de Thalassa e aparecem na contagem de resgatados.

**Por quê.** A esquadrilha crescendo é o progresso mais visível que existe: você *vê* o seu poder aumentar na tela
inteira. E dá peso narrativo ao resgate, porque você salvou alguém e essa pessoa luta ao seu lado. Custo M; muda a
Sim (revisão nova) e precisa de teste em co-op (os drones são de quem resgatou). Entra na 1.41.0, no pacote do poder.

### K. Ressonância: experiência durante a fase e escolhas rápidas

**Referências.**
- *Vampire Survivors*: abates soltam gemas de experiência, a barra enche depressa e cada nível oferece 1 entre 3
  melhorias. Subir de nível a cada 20 ou 30 s é o motor do vício.
- *Radiant Silvergun*: a arma sobe de nível com o uso, e esse nível fica guardado entre as partidas.

**No Atlantis, em duas camadas.**

1. **Ressonância da fase.**
   - Abates soltam **essência**: pontos de luz pequenos e imantados, que voam sozinhos para a nave, sem exigir
     coleta.
   - A essência enche um anel fino em volta do botão de PODER.
   - Cada anel cheio dá um **nível de Ressonância** com uma melhoria pequena e automática, sem pausa: +5% de
     cadência, ímã maior, tiro mais largo ou Corrente mais rápida, mais a cerimônia do Pilar D3.
   - A cada 3 níveis entra a oferta de bênção que já existe (1 entre 3), no lugar dos pontos fixos do roteiro.
   - Meta de ritmo: um nível a cada 25 a 40 s, ou seja, 5 a 8 por fase.
   
   É a sensação de "subir de nível" repetida a fase toda.
2. **Maestria da arma.**
   - Cada abate com uma arma soma experiência **permanente** àquela arma, guardada no save.
   - Os níveis de maestria (1 a 10) dão bônus pequenos e cosméticos: cor do tiro, rastro, som de impacto. O
     balanceamento muda pouco.
   - A tela de resultado mostra a barra subindo: *"Tridente: 340/500 → nível 4"*.

**Por quê.** Com a maestria, **nenhuma partida é perdida**: mesmo derrotado, você sai mais perto de algo. A
Ressonância dá um "ding" a cada meio minuto. Custo M e M. Muda a Sim e a economia; testar com o bot que a curva de
`boss_timing.gd` se mantém. Entra numa versão própria, a 1.44.0.

### L. A fúria do oceano à vista

**Referências.**
- *Battle Garegga*: o rank sobe com o seu poder e deixa o jogo mais difícil, mas é invisível, e por isso frustra.
- *Risk of Rain*: a dificuldade sobe com o tempo e o jogo **mostra** isso numa barra ("Fácil… Difícil… HAHAHA").
  O jogador sente que o mundo está escalando junto.

**No Atlantis.** O `rank` que já existe vira o **Mar**, com 5 estados: *Calmo → Agitado → Revolto → Tempestade →
Fúria*.

- Fica num ícone de onda pequeno ao lado do multiplicador, que muda de forma e de cor.
- Em cada degrau há um aviso curto, e o mar do cenário reage: mais espuma, mais ondulação na água.
- **Recompensa explícita:** cada degrau multiplica as pérolas (×1, ×1,25, ×1,5, ×1,75, ×2). Hoje o rank só pune; com
  isso, passa a ser *risco escolhido*.

**Por quê.** A escalada fica sentida e justa, e o jogador entende por que ficou difícil: "eu estou forte, o mar
reagiu". Custo P na visão; a recompensa em pérolas é uma mudança pequena na Sim. Entra na 1.42.0.

### M. Velocidade é progresso

**Referências.**
- *Sonic* e *F-Zero*: a sensação de avanço vem do movimento.
- *Ikaruga* e *Rez*: no fim do nível a câmera acelera para o chefe.
- A análise de ritmo de Mark Davies: um impulso de movimento que fica sempre lento impede o jogador de sentir
  progressão.

**No Atlantis.**

- **Sprint de subida.** No trecho IV, a rolagem visual do cenário acelera até 1,6×, com bolhas em riscos, linhas de
  velocidade nas bordas (opacidade baixa, fora do campo central) e um som de corrente de água. A Sim não muda: a
  rolagem do cenário é só visão.
- **Respiro de deriva.** Depois de cada chefe intermediário, a rolagem desacelera por 2 s.

O contraste lento/rápido marca as fronteiras sem nenhum texto. Custo P. Entra na 1.40.0.

### N. O tiro toca a música

**Referência.** *Rez*:
- a música ganha uma camada a cada nível vencido;
- os sons dos seus abates caem no tempo e no tom da música, e você sente que está *tocando* a faixa;
- o avatar evolui com o progresso e regride ao levar dano.

**No Atlantis.**

1. Os sons de abate e de coleta de pérola são **quantizados para a próxima colcheia** da faixa (no máximo 60 ms de
   espera) e **afinados** na escala da faixa: cada faixa ganha `bpm` e `key` em `data/`.
2. Uma corrente longa vira uma melodia ascendente: cada abate da corrente sobe um grau da escala.
3. O avatar à moda do *Rez* já está coberto: é a pintura da fase do Pilar D2 e os drones do item J.

**Risco.** A latência de áudio no Android. Medir no aparelho e, se passar de 40 ms, ligar só no PC. Custo M. Entra
na 1.42.0, com a música.

### O. Rádio que nota o que você faz

**Referências.**
- *Hades*: os personagens comentam o que acabou de acontecer na sua partida (a morte anterior, o recorde, a arma
  escolhida). O jogador sente que o mundo percebeu.
- *Ace Combat*: os alas comentam o combate ao vivo ("bom abate!").

**No Atlantis.** Cerca de 30 falas curtas de rádio, ligadas a eventos, usando o sistema de diálogo e os retratos que
já existem. Só em respiros (regra P1 nº 21 de `.ai/04`). Exemplos:

- passou do traço "Quase lá": *"Foi aqui que caímos ontem… e seguimos subindo!"*
- à frente do Fantasma no trecho III: *"Ritmo de recorde, piloto."*
- arma no máximo: *"O Tridente está cantando!"*
- primeiro drone resgatado: *"Obrigada! Vou cobrir sua asa."*
- Mar em Fúria: *"O oceano inteiro está contra nós. Perfeito."*
- última vida: uma fala de calma, não de pânico.

Ficam nos 11 idiomas. **Por quê:** é o progresso narrado, e custa pouco. Custo P (texto e gatilhos). Entra na
1.42.0.

### P. Corrente Dourada: a fase bônus no meio da fase

**Referências.**
- *Galaga*: o "estágio de desafio", uma formação que não atira, com bônus por acertar todas.
- *Sonic*: os estágios especiais, que são a recompensa de quem joga bem.

**No Atlantis.**

- Depois do chefe intermediário, se o jogador terminou o trecho II sem perder vida, abre-se uma **Corrente Dourada**
  de 12 s. Um cardume de peixes-luz dourados nada em desenhos coreografados, no tempo da música, e não atira.
- Acertar todos dá **"CORRENTE PERFEITA"**, com orichalcum e uma medalha grande.
- A música troca para uma variação clara da faixa.

**Por quê.** É um respiro que é também recompensa e muda o ritmo (Stout: o ritmo é a razão entre intensidade e
descanso). Ser *condicionado a jogar bem* faz o jogador querer chegar lá. Custo M: padrões novos, um inimigo
inofensivo e o evento no gerador. Entra na 1.44.0.

### Q. O ganho cai na tela

**Referências.**
- *Diablo* e *Destiny*: o item que cai tem um feixe de luz da cor da raridade, visível de longe. A raridade se vê
  antes de se pegar.
- *Sky Force*: as estrelas caem dos inimigos e você as recolhe durante a fase; elas viram melhorias.

**No Atlantis.** O que hoje só aparece no resultado passa a **cair fisicamente**:

- os **fragmentos de nave** saem do chefe como um cristal com feixe dourado;
- o **núcleo** do chefe intermediário sai com feixe ciano;
- as **páginas do diário** e os **glifos** saem com feixe violeta.

Cada um tem um som e uma vibração próprios. A bandeja do saque (Pilar F1) recebe o item com uma pequena animação
de voo até o HUD. Custo P; é visão sobre itens que já existem. Entra na 1.42.0.

### R. A chegada com contagem

**Referência.** *Sonic* e *Mario* no fim da fase: a placa de chegada e a contagem de bônus (tempo, anéis) somando
no placar com um tique-tique, *ainda no mundo do jogo*, antes de qualquer menu.

**No Atlantis.** Enquanto a nave sobe no pós-burner da saída (`game.gd:898`), a contagem acontece **sobre o
cenário**:

- Bônus de Resgate, Sem Dano, Muralhas e Trechos A+ somam no placar, com tique e tom subindo;
- termina com o rompimento da superfície (Pilar B3) e o corte para o resultado.

O resultado passa a ser a *confirmação*, não a primeira notícia. Custo P. Entra na 1.43.0.

### S. Bifurcação no meio da fase

**Referências.**
- *Darius*: ao fim de cada zona você escolhe para onde seguir, e o caminho forma uma árvore.
- *Star Fox 64*: uma rota alternativa se abre por desempenho.

**No Atlantis.** Hoje as rotas Superfície e Abismo só existem na m3 dos capítulos 3 a 8. A proposta é uma
bifurcação curta em toda m2:

- no fim do trecho II, a corrente se divide em **dois portões visíveis no cenário**;
- o jogador escolhe só pela posição, indo para a esquerda ou para a direita;
- o trecho III muda: *Corrente Calma* (mais leve) ou *Corrente Funda* (Muralha extra, pérolas ×1,5);
- o Profundímetro mostra o garfo, e o mapa da campanha marca qual lado você já fez.

**Por quê.** Dá agência, rejogabilidade e "ainda não vi o outro lado". Custo G: o dobro de conteúdo no trecho III das
m2, mais gerador, mais testes. Entra por último, na 1.45.0.

### T. Melhor momento no resultado

**Referências.**
- *Overwatch*: o "play of the game" no fim da partida.
- *Rocket League*: o replay do gol.

Ver o próprio feito de novo é a maior recompensa de habilidade que existe.

**No Atlantis.** A Sim é determinística e o replay já é gravado. O resultado mostra um **clipe de 4 s do melhor
momento**: a maior corrente, o golpe final ou o raspão mais longo, escolhido pelos eventos de estilo. O clipe sai de
um rebobinamento rápido do replay.

- **No PC:** simula até o quadro sem desenhar.
- **No Android:** grava em memória um buffer circular dos últimos 4 s de *estado da visão* (posições, não a Sim)
  durante a fase.

Pode virar o cartão compartilhável (`.ai/07` §3.7 nº 5). Custo M a G. Entra na 1.45.0, depois de medir o custo no
aparelho.

---

### Tabela-resumo das melhorias novas

| Item | Referência | Sensação que cria | Custo | Versão |
|---|---|---|---|---|
| H. Parciais contra o recorde | Trackmania, LiveSplit | "Estou ganhando de mim mesmo" | P | 1.40.0 |
| I. Bandeiras de Muralha | Plants vs. Zombies | Antecipação, "vem aí" | P | 1.40.0 |
| M. Velocidade é progresso | Sonic, F-Zero, Rez | Avanço físico | P | 1.40.0 |
| J. Esquadrilha que cresce | Gradius, Galaga, Star Fox | Poder visível e narrativo | M | 1.41.0 |
| L. Mar à vista (rank) | Battle Garegga, Risk of Rain | O mundo escala junto, risco escolhido | P | 1.42.0 |
| N. O tiro toca a música | Rez | Fluxo, "eu faço a música" | M | 1.42.0 |
| O. Rádio que nota | Hades, Ace Combat | O mundo percebe meu progresso | P | 1.42.0 |
| Q. O ganho cai na tela | Diablo, Destiny, Sky Force | Ganhar durante a fase | P | 1.42.0 |
| R. Chegada com contagem | Sonic, Mario | Fechamento com festa | P | 1.43.0 |
| K. Ressonância e Maestria | Vampire Survivors, Radiant Silvergun | "Ding" a cada 30 s; nenhuma partida perdida | M+M | 1.44.0 |
| P. Corrente Dourada | Galaga, Sonic | Recompensa por jogar bem; respiro | M | 1.44.0 |
| S. Bifurcação na m2 | Darius, Star Fox 64 | Agência, "o outro lado" | G | 1.45.0 |
| T. Melhor momento | Overwatch, Rocket League | Orgulho, compartilhar | M–G | 1.45.0 |

### Fontes consultadas

- Sky Force Reloaded, medalhas por fase e estrelas que caem: [Nintendo Life](https://www.nintendolife.com/reviews/switch-eshop/sky_force_reloaded), [Hardcore Gamer](https://hardcoregamer.com/reviews/review-sky-force-reloaded/281943/).
- Rez, camadas de música e evolução do avatar: [PlayStation Blog, Área 5](https://blog.eu.playstation.com/2017/10/20/classic-levels-deconstructed-tetsuya-mizuguchi-musician-adam-freeland-dissect-rez-infinites-area-5), [PopMatters](https://www.popmatters.com/93815-za-critique-rez-hd-2496025606.html).
- Radiant Silvergun, arma que sobe com o uso: [Wikipedia](https://en.wikipedia.com/wiki/Radiant_Silvergun), [GamesRadar](https://www.gamesradar.com/radiant-silvergun-review/).
- Battle Garegga, rank invisível: [Hardcore Gaming 101](https://www.hardcoregaming101.net/battle-garegga/).
- Vampire Survivors, gemas e nível de 1 entre 3: [Hardcore Gamer](https://hardcoregamer.com/reviews/review-vampire-survivors/428995/), [The Conversation](https://theconversation.com/vampire-survivors-how-developers-used-gambling-psychology-to-create-a-bafta-winning-game-203613).
- Parciais por checkpoint: [Openplanet Split Times](https://openplanet.dev/plugin/splittimes), [speedrun.com, LiveSplit em Trackmania](https://www.speedrun.com/tmuf/guides/9asrx).
- Barra de progresso com bandeiras: [Plants vs. Zombies Wiki](https://plantsvszombies.wiki.gg/wiki/Progress_bar).
- Ritmo e rampas de intensidade: [Game Developer, Trinity parte 6](https://www.gamedeveloper.com/design/trinity-part-6-intensity-ramps), [Game Developer, ritmo de níveis](https://www.gamedeveloper.com/design/examining-game-pace-how-single-player-levels-tick), [Game Developer, shmups com sentido](https://gamedeveloper.com/design/designing-smart-meaningful-shmups).

---

## 4. O que **não** fazer

- Não pôr barra de progresso horizontal no topo: o topo já é do placar e é onde os inimigos entram.
- Não pôr texto grande no centro do campo: os anúncios vão na faixa do HUD, curtos, em versalete.
- Não clarear o cenário acima do teto `lit`: as balas inimigas perdem contraste.
- Não carregar o nível de arma de uma fase para outra. A subida *dentro* da fase é o que queremos sentir, e começar
  fraco é parte da dramaturgia.
- Não criar moeda nova. A bandeja mostra as que já existem.
- Não usar nome, arte, música nem interface de jogos de referência. A inspiração é só de mecânica (medidor de rota,
  atos, bolha de poder).

---

## 5. Roteiro de entrega (versões)

Cada etapa é jogável sozinha e mede o efeito antes da próxima. A ordem vai do maior efeito com menor risco para o
maior risco:

| Versão | Nome | Pilares | Muda a Sim? | Risco |
|---|---|---|---|---|
| **1.39.0** | Ver a subida | A (Profundímetro com marcos e "Quase lá"), B1 (gradiente), dica do tutorial mais baixa | Não, só a visão | Baixo |
| **1.40.0** | Trechos com nome | C (gerador por curva, nomes, trecho vencido, formação, `checkpoint`), B2 e B3 (marcos e rompimento) | Sim (missões regeneradas) | Médio: balanceamento e replays |
| **1.41.0** | Sentir o poder | D (curva nova, pintura da fase, cerimônia, bolha, sobrecarga, nível 5) | Sim | Médio: balanceamento |
| **1.42.0** | Música e ganho ao vivo | E (filtro, percussão, silêncio pré-chefe, stingers), F (bandeja, estrelas, nota) | Só a operação `music_layer` | Baixo |
| **1.43.0** | A subida continua | G (resultado com subida, mapa que anda, barra do capítulo, cerimônia do hangar), R (chegada com contagem) | Não | Baixo |
| **1.44.0** | Subir de nível | K (Ressonância e Maestria), P (Corrente Dourada) | Sim (revisão nova) | Médio: economia |
| **1.45.0** | Caminhos e glória | S (bifurcação na m2), T (melhor momento) | Sim (S) | Alto: conteúdo e desempenho |

Os itens novos das versões já existentes: a **1.40.0** ganha H (parciais), I (Muralhas) e M (velocidade); a
**1.41.0** ganha J (esquadrilha); a **1.42.0** ganha L (Mar à vista), N (tiro na música), O (rádio) e Q (o ganho cai
na tela).

Na 1.39.0 o Profundímetro deriva os marcos dos eventos atuais, sem regenerar missões. É o ganho imediato.

---

## 6. Tarefas para o executor (pequenas e paralelizáveis)

Legenda: **∥** pode correr em paralelo com as outras do mesmo bloco.

### 1.39.0 — Ver a subida
1. ∥ **HudDepthGauge** (`scripts/ui/hud_depth_gauge.gd`, novo):
   - medidor vertical do lado oposto aos botões (no PC, no painel lateral);
   - altura lida dos nós da Carta (`map_screen.gd`), extraída para uma função comum;
   - no Abismo Infinito, contador sem teto;
   - marcos a partir dos eventos da missão;
   - marcador com `Sim.progress()`;
   - rótulo do estrato (Abismo, Superfície, Estratosfera, Órbita);
   - pulso e som de sonar ao passar um marco.
   
   Testes: posição monotônica, lado certo para canhotos e cabe em todas as resoluções-alvo.
2. ∥ **Fantasma "Quase lá"**: gravar `last_death_progress` e `best_progress` por missão em `save`; traço coral e
   dourado; evento "Novo trecho!". Teste de persistência.
3. ∥ **Gradiente do backdrop**: `OceanBackdrop.progress` interpolando `deep`, `mid`, `rays`, `caustics` e partículas.
   Estender o teste de contraste para progress 0, 0,5 e 1 em todas as paletas.
4. ∥ **Dica do tutorial**: menor, abaixo da faixa de entrada dos inimigos, sem cobrir mais de 8% do campo.
5. Capturas com `game_shots_runner` em 10/60/120/fim para comparar antes e depois. Benchmark `game_bench --strict`.

### 1.40.0 — Trechos com nome
6. **Gerador por curva** (`tools/gen_missions.py`):
   - `sections()` com 4 trechos, curva de intensidade, `tier` nos pools e respiros;
   - operações `section` (id, nome) e `checkpoint`.
   
   Rodar os chefes e as missões. `boss_timing.gd` dentro de 2 a 5,5 min.
7. ∥ **Operações `section`/`checkpoint` na Sim** (`stage_script.gd`): renascer limpo, relógio contínuo; teste em
   co-op. Teste de
   determinismo e de replay. Os replays antigos guardam a versão do roteiro, e quem roda é a versão gravada; ou então
   versionar as missões.
8. ∥ **Nomes de trecho**: 40 missões × 4 trechos em `tools/i18n/*.py`, nos 11 idiomas.
9. ∥ **Trecho vencido e bônus de formação** (Sim: pontuação; visão: tarja e stinger). Testes de pontuação.
10. ∥ **Marcos de trecho e rompimento** no backdrop (procedural, 3 por capítulo), mais o som de "splash" e de nuvem.

### 1.41.0 — Sentir o poder
11. **Curva de arma nova** em `weapons.json` e `sim_player.gd`: níveis 1 a 4 mais o 5 Ascensão; asas atirando (`firing`
    no WorldView). Reequilibrar com `boss_timing.gd`.
12. ∥ **Bolha de poder** (Sim): o nível perdido flutua por 3 s e pode ser recapturado. Teste.
13. ∥ **Pintura da fase em holograma** (`ship_livery.gd` e shader). Folha com `livery_shots_runner`.
14. ∥ **Cerimônia de upgrade e Sobrecarga** (visão e áudio): tom por nível gerado em `mix_power_audio.py`.

### 1.42.0 — Música e ganho ao vivo
15. ∥ **Automação de música** em `audio_manager.gd`: filtro ligado a `progress`, operação `music_layer`, silêncio antes
    do chefe e stingers (síntese em `mix_alert_audio.py`).
16. ∥ **Bandeja do saque e estrelas ao vivo** no HUD (`game_hud.gd`), com o som de vidro trincando.
17. ∥ **Nota por trecho** na tarja de trecho vencido.

### 1.43.0 — A subida continua
18. ∥ **Resultado com a subida** (`results_screen.gd`).
19. ∥ **Mapa que anda** (`map_screen.gd`) e barra do capítulo (`mission_card.gd`).
20. ∥ **Cerimônia de nível no hangar**.

Toda tarefa segue a definição de pronto de `docs/policies/qualidade.md`:
- teste automatizado;
- capturas nas resoluções-alvo;
- orçamento de quadro;
- i18n nos 11 idiomas;
- som próprio;
- licença registrada se entrar asset novo.

---

## 7. Como saber que deu certo

| Métrica | Como medir | Meta |
|---|---|---|
| "Sei quanto falta" | Playtest: pausar no meio e perguntar "quanto falta?" | Erro abaixo de 15% |
| Curva de densidade | Teste novo: ondas por segundo por trecho, crescente com respiros | Trecho IV ≥ 1,6× trecho I |
| Diferença de poder visível | Captura no nível 1 e no 5 lado a lado; pixels de tiro do jogador | ≥ 3× |
| Duração | `boss_timing.gd` | Todas as fases em 2 a 5,5 min |
| Contraste | `flow_tests.gd` em progress 0, 0,5 e 1 | ≥ 4,5:1 |
| Quadro | `game_bench --strict` com o medidor e os marcos | Sem regressão |
| Retenção curta | Tentativas seguidas depois de uma derrota (telemetria local do "Quase lá") | Sobe |

---

## 8. Riscos

- **Replays.** Regenerar missões (1.40.0) e mudar regras (J, K, L, P, S) muda o resultado das entradas gravadas.
  O mecanismo já existe: subir `SimRevision.CURRENT` e manter a regra antiga atrás da revisão. Os roteiros de
  missão também precisam ser versionados, ou guardados no replay, para os Fantasmas antigos continuarem iguais.
- **Excesso de sistemas.** Com H a T são muitas novidades. A regra de direção é: **uma sensação nova por versão**,
  testada com o mantenedor jogando antes da próxima. Se um item não melhorar a sensação de progresso no teste, sai.
- **Balanceamento.** As tarefas 6 e 11 mexem em densidade e DPS juntas. Rodar `boss_timing.gd` em todas as fases
  depois de cada uma, nunca as duas no mesmo commit.
- **Poluição do HUD.** Medidor, bandeja e estrelas somam informação. Regra: cada elemento novo tem ≤ 3 px de espessura
  ou ≤ 10 px de altura e opacidade de ~70% quando nada acontece.
- **Desempenho no Android.** Os marcos procedurais usam só retângulos, como as `ruins` atuais, e o gradiente é uma
  interpolação de cor por quadro, sem shader novo pesado.
