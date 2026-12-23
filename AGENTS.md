# AGENTS.md — Atlantis Ascension

> `CLAUDE.md` é um link simbólico para este arquivo. Edite só o `AGENTS.md`.

Toda sessão deve executar com `/ponytail ultra`.

A sessão principal planeja e revisa. A escrita de código fica com o executor.

Quebre o pedido em tarefas pequenas.
Tarefas independentes vão em paralelo.
Veio errado? Mande o executor corrigir.
Código direto só para ajuste de 1 ou 2 linhas.


Shoot'em up vertical 2.5D para **Android (retrato)** e **Steam (Windows/Linux, Steam Deck)**, feito em
**Godot 4.7.2 (GDScript tipado, renderer Compatibility)**, só com assets gratuitos e livres para uso comercial.

## Políticas obrigatórias

Toda contribuição segue estas políticas. Cada uma está em arquivo próprio:

| Política | Arquivo | Resumo |
|---|---|---|
| Regras de qualidade | [docs/policies/qualidade.md](docs/policies/qualidade.md) | Padrão de excelência, regras de código, desenho, arte, áudio, jogabilidade e definição de pronto |
| Política de testes | [docs/policies/testes.md](docs/policies/testes.md) | Unitários, integração e E2E só no Godot do PC; todas as resoluções-alvo; benchmarks; emulador só manual |
| Política de licenças | [docs/policies/licencas.md](docs/policies/licencas.md) | Só licenças livres com uso comercial; registro, cópia da licença e tela de créditos |
| Versionamento | [docs/policies/versionamento.md](docs/policies/versionamento.md) | SemVer em todo commit, versão igual em todos os lugares |

## Padrão de excelência profissional

Todo trabalho neste projeto deve ser entregue com qualidade premium que surpreenda o usuário. O agente age como um
profissional especialista: domínio técnico completo, atenção minuciosa aos detalhes e à experiência do jogador,
soluções elegantes, otimizadas e documentadas, código limpo e respeito às políticas acima. Excelência significa
entregar valor real, não apenas código que funciona. Detalhes em [docs/policies/qualidade.md](docs/policies/qualidade.md).

## Papéis

O agente atua ao mesmo tempo como:

- Desenvolvedor especialista de jogos e programador de gameplay.
- Game designer, level designer e designer de sistemas e economia.
- UI/UX designer (mobile retrato e desktop).
- Technical artist e integrador de pixel art.
- Concept artist, modelador e animador 2D, 2.5D e 3D.
- Roteirista, escritor de narrativa e narrative designer.
- Designer de som e compositor.
- Game tester e analista de qualidade.

Cada decisão considera todos os papéis. Exemplo: um padrão de tiro novo só está pronto quando é legível (arte), tem
som próprio (áudio), aviso antes do perigo (design), teste automatizado (QA) e cabe no orçamento de quadro (técnico).

## Documentos do projeto

| Documento | Conteúdo |
|---|---|
| [.ai/prompt.md](.ai/prompt.md) | Pedido original do projeto |
| [.ai/atlantis_ascension_conceito_jogo.md](.ai/atlantis_ascension_conceito_jogo.md) | Conceito, história e enredo |
| [.ai/00-plano-de-execucao.md](.ai/00-plano-de-execucao.md) | Plano aprovado para montar a documentação |
| [.ai/01-atlantis-ascension-game-plan.md](.ai/01-atlantis-ascension-game-plan.md) | **Plano mestre**: GDD, arquitetura, roadmap, testes |
| [.ai/02-catalogo-assets-licencas.md](.ai/02-catalogo-assets-licencas.md) | Assets escolhidos, licenças, downloads e o que criar |
| [.ai/03-progresso-implementacao.md](.ai/03-progresso-implementacao.md) | Checklist de progresso por fase |
| [.ai/04-pesquisa-mercado-e-retencao.md](.ai/04-pesquisa-mercado-e-retencao.md) | Pesquisa de jogos semelhantes e o que falta para ser completo e viciante |
| [.ai/06-pesquisa-efeitos-visuais.md](.ai/06-pesquisa-efeitos-visuais.md) | Efeitos de tiro, explosão, coleta e mapa nos jogos de referência; plugins avaliados |
| [.ai/07-pesquisa-diversao-e-surpresa.md](.ai/07-pesquisa-diversao-e-surpresa.md) | O que torna o jogo divertido, viciante e surpreendente: Ecos de Estilo, nota, Arca da Maré, "Quase lá" |
| [.ai/09-plano-sensacao-de-progresso.md](.ai/09-plano-sensacao-de-progresso.md) | Plano de direção: cada fase é uma subida (profundímetro, trechos, poder visível, música, ganho ao vivo e 13 ideias de outros jogos) |
| [docs/store/play-console.md](docs/store/play-console.md) | Publicação na Google Play: arquivos, respostas do Play Console e passos do mantenedor |

## Site e políticas publicadas (obrigatório a cada nova versão)

Sempre que houver uma nova versão (commit com SemVer, ver [docs/policies/versionamento.md](docs/policies/versionamento.md)):

1. Verifique se a política de privacidade e os demais arquivos publicados em `D:\src\netstart.github.io` precisam de atualização: ao menos `atlantis/privacy-policy.md` (fonte) e `atlantis/privacy-policy.html` (gerada com `python -I tools/build_privacy_page.py` daqui), o `README.md` do site e a página do jogo no catálogo, se houver.
2. Se precisar, atualize esses arquivos, mantendo `.md` e `.html` com o mesmo conteúdo e a mesma data. Não apague nem renomeie `privacy-policy.html` nem `app-ads.txt` da raiz (são do Hyakki).
3. Faça commit no repositório do site com o hook de pre-commit ativo (não use `--no-verify`) e depois `git push origin main`. Se o push falhar por autenticação, informe o erro e o comando para o mantenedor rodar.
4. Se nada precisar mudar no site, diga isso na resposta da versão.

## Fatos do projeto

- **Engine:** Godot 4.7.2 stable, em `D:\Programs\godot\` (ou caminho em `$env:GODOT`). Android SDK em
  `D:\Programs\android-sdk\`. JDK 17 (Temurin) em `D:\Programs\jdk\jdk-17.0.21+9\`, só para o
  Gradle do Android (o Gradle 8.11.1 do Godot não roda em Java acima do 23; o JDK 27 do sistema não serve).
- **Orientação:** retrato no Android (`sensor_portrait`); paisagem no desktop com área de jogo 9:16 central.
- **Área de jogo:** 270 unidades de largura em todos os aparelhos e altura de 450 a 640, decidida pela tela no começo da
  missão e guardada no replay (replays antigos rodam em 450). Em retrato o campo (e o HUD) é ampliado, em escala
  fracionária com filtro nítido, até a largura inteira da área segura e vai até a borda de baixo; só quando a altura
  não cabe (tablet) a escala vem da altura e as laterais viram moldura. O HUD fica numa faixa acima ou sobre o topo do
  campo e os botões de ação empilhados no meio da borda esquerda (direita para canhotos). No PC deitado o campo (e o
  HUD) é ampliado até a altura da janela, centralizado; as laterais viram painéis. Sobras viram moldura.
- **Simulação:** passo fixo de 1/60 s, determinística por semente.
- **Catálogo de assets livres:** `D:\src\awsome-free-assets-to-games` (catálogos em Markdown na pasta `assets\`).
- **Assets baixados:** `D:\src\assets-downloaded\<fonte>\` (fora do repositório). Só o usado entra em `assets/`.
- **Arte própria do mantenedor:** `D:\src\assets-meus` (hoje só a arte do Hyakki; veja o `readme.md` de lá).
- **Idiomas:** pt-BR, en, es, de, fr, ru, id, ja, ko, zh-TW, zh-CN.
- **Lojas:** Google Play (grátis, anúncio recompensado opcional, cosméticos) e Steam (premium, sem anúncios).
- **Testes e CI:** os testes e checagens (`tools/run_checks.ps1`) rodam **só na máquina do desenvolvedor**, antes de
  cada commit e push (espere o "TUDO OK"). O GitHub Actions **não executa testes**: o workflow
  `.github/workflows/android-play.yml` só assina o AAB e publica na Play. Quem dá push é responsável por rodar as
  checagens localmente antes.
- **Publicação na Play:** push na `main` publica sozinho no teste fechado (`alpha`) se o `version/code` for novo;
  produção só por Actions → Android Play → Run workflow (`production`), promovendo a versão do teste fechado.
- **Pacote Android:** `io.github.netstart.atlantisascension` (provisório até o Play Console).

## Comandos

```powershell
# Abrir no editor
D:\Programs\godot\Godot_v4.7.2-stable_win64.exe --editor --path D:\src\ATLANTIS-ASCENSION
# Rodar o jogo (opções: -Editor, -Bot -Seed 7 -QuitAt 90, -Scene res://...)
powershell -ExecutionPolicy Bypass -File tools\run_game.ps1
# Todas as checagens (obrigatório antes de commitar; paralelo, opções -Jobs N e -TimeoutMinutes M)
powershell -ExecutionPolicy Bypass -File tools\run_checks.ps1
# Partida do bot, determinística
D:\Programs\godot\Godot_v4.7.2-stable_win64_console.exe --path . --fixed-fps 60 -- --bot --seed=7 --quit-at=90
# Licenças: baixar textos e snapshots, gerar índice e créditos, conferir
python -I tools\fetch_licenses.py
python -I tools\build_license_index.py
python -I tools\check_licenses.py
# Assets: copiar de D:\src\assets-downloaded só o que os manifestos tools\*_assets.json pedem
python -I tools\sync_assets.py
# Áudio do clima: recorta trovões e normaliza os laços baixados (precisa de numpy e soundfile; rode antes do sync)
python tools\cut_weather_audio.py
# Sons de coleta (medalha, pérola, cápsula) e de acerto em inimigo: mistura as camadas baixadas (numpy e soundfile; antes do sync)
python tools\mix_pickup_audio.py
# Sons dos poderes das naves (36 poderes, tons do medidor, recusa): síntese + camadas CC0 (numpy e soundfile; antes do sync)
python tools\mix_power_audio.py
# Sons de alerta e coleta (aviso e disparo do feixe, duelo, sonar, trompa, sirene, esfera, melhora, raspão): só síntese (numpy e ffmpeg; antes do sync; --measure mede)
python tools\mix_alert_audio.py
# Tema do menu: laço sem emenda do WAV gerado no Google Flow Music (numpy e soundfile; antes do sync)
python tools\prepare_menu_music.py
# Trilhas das fases e chefes: laço sem emenda, -14 LUFS e pico real até -1 dBTP, OGG q5 (numpy e ffmpeg; antes do sync)
python tools\prepare_battle_music.py
# Missões e chefes (fontes: tools\gen_missions.py e tools\gen_bosses_*.py; rode os chefes antes das missões)
python -I tools\gen_bosses_beta.py
python -I tools\gen_bosses_post.py
python -I tools\gen_bosses_mid.py
python -I tools\gen_missions.py
# Textos (fonte: tools\i18n\*.py)
python -I tools\build_i18n.py
# Capturas das telas e da partida para revisão visual (com janela)
D:\Programs\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://tests/screens_runner.tscn -- --shots=shots
D:\Programs\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://tests/game_shots_runner.tscn -- --shots=shots --at=30,60,140
# Folha da evolução do hangar e das avarias (15 naves x níveis 1 a 10, subindo, atirando, pintura e avaria)
D:\Programs\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://tests/livery_shots_runner.tscn -- --shots=shots
# Galeria do clima (cada estado de data/weather.json no auge, com relâmpago na tempestade)
D:\Programs\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://tests/weather_shots_runner.tscn -- --shots=shots
# Balanceamento: quanto o bot leva em cada luta de chefe e em cada fase (todas ou -- --only=c1m1,c9m3)
D:\Programs\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/boss_timing.gd
# Benchmarks (com janela, sem VSync): rolagem em todas as resoluções e partida com 1.000 balas (nave no nível 10)
D:\Programs\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://tests/scroll_bench.tscn -- --strict
D:\Programs\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://tests/game_bench.tscn -- --strict
# Arte gerada pelo projeto (balas, coletáveis, efeitos, ícone)
python -I tools\gen_sprites.py
# Explosão de 192 px com máscara circular, a partir de tools\art_src (numpy e Pillow)
python tools\mask_explosions.py
# Retratos dos personagens, a partir do Cyberpunk Portraits (CC0) baixado (precisa de numpy; --preview DIR grava a folha)
python tools\gen_portraits.py
# Naves HD (jogador e frotas; numpy e Pillow; grava assets\art\hd e registra no asset_index; --preview DIR folhas)
python tools\gen_hd_ships.py
# Submarino e navio de guerra do mar (procedural, MIT; numpy e Pillow; grava assets\art\hd\sea). Rode antes do
# fit_hitboxes; na primeira vez rode o Godot com --import e o gerador de novo (liga mipmaps nos .import)
python tools\gen_sea_ships.py
# Evolução da nave no hangar: uma peça HD por nível montada em cada nave, jatos, emblemas e rachadura (numpy e
# Pillow; rode depois do gen_hd_ships e do fit_hitboxes; --preview DIR grava as folhas)
python tools\gen_livery.py
# Caixas de colisão medidas na arte HD (data/hitboxes.json; numpy e Pillow; rode depois de mudar naves, inimigos ou chefes;
# --preview DIR grava as folhas com os círculos). Conferir no jogo: game_shots_runner.tscn -- --shots=shots --hitboxes
python tools\fit_hitboxes.py
# Arte dos poderes (projéteis, efeitos e os 36 ícones; numpy; --preview DIR grava a folha de revisão fora de assets)
python tools\gen_power_sprites.py
# Todos os builds (APK debug, AAB assinado com a chave de upload fora do repo, Windows, Linux)
powershell -ExecutionPolicy Bypass -File tools\build_release.ps1
# CI/CD (.github/workflows/android-play.yml): grava os secrets do GitHub a partir da chave de upload e do JSON da Play
powershell -ExecutionPolicy Bypass -File tools\setup_ci_secrets.ps1 -ServiceAccountJson D:\src\keys\atlantis-play-publisher.json
# Google Play: produtos das naves premium (cria/atualiza e ativa pela API; --dry-run só imprime; list lista)
python -I tools\play_products.py --dry-run
python tools\play_products.py apply --key D:\src\keys\atlantis-play-publisher.json
# Google Play: arte da ficha (capturas e destaque nos 11 idiomas) e página da política de privacidade
powershell -ExecutionPolicy Bypass -File tools\build_store_art.ps1
python -I tools\build_privacy_page.py
# Android SDK (você aceita as licenças do Google no terminal)
powershell -ExecutionPolicy Bypass -File tools\setup_android_sdk.ps1
```

## Como trabalhar

1. Leia o plano mestre e o checklist antes de começar.
2. Quebre o pedido em tarefas pequenas. Tarefas independentes podem ir em paralelo.
3. Siga a definição de pronto de [docs/policies/qualidade.md](docs/policies/qualidade.md).
4. Atualize [.ai/03-progresso-implementacao.md](.ai/03-progresso-implementacao.md) ao terminar cada item.
5. Nunca use arte, nomes, interface ou música dos jogos de referência. Inspiração de mecânica, sim; cópia, nunca.
6. Vigie todo processo longo (build, export, gradle, testes, benchmarks). Se ele ficar **8 minutos sem resposta ou
   sem progresso**, considere travado: sem saída nova, sem arquivo novo e sem uso de CPU. Nesse caso:
   1. Mate o processo e os filhos (Godot, `java`/gradle, o script que os chamou).
   2. Apague os `*.lock` de `android\build\.gradle`.
   3. Reinicie o comando do começo.
   4. Se travar de novo no mesmo ponto, investigue a causa antes de reiniciar outra vez.
7. Todo teste, captura ou benchmark que abre janela (runners em `tests/`, `tools/run_game.ps1`) deve **caber na
   tela do computador do mantenedor**, mantendo a proporção do aparelho simulado, para ele ver o jogo e avaliar
   visualmente durante o teste. A janela usa a maior escala que cabe na área útil do monitor, centralizada; a
   resolução simulada (layout, tela lógica e capturas em PNG) continua a do aparelho, sem mudar o resultado do teste.
   Nunca abra janela maior que o monitor.
