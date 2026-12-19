"""Textos da 1.42 "Rádio que nota o que você faz" (.ai/09-plano-sensacao-de-progresso.md, item O): falas curtas de
rádio ligadas ao que o jogador acabou de fazer (scripts/game/radio_reactions.gd). Cada fala é uma linha de
data/dialogue.json (id "react_<nome>", com quem fala, a expressão e o capítulo em que a voz já existe na história).
Vozes (plano mestre 3.2): Farol explica e torce; Maré é a pilota, direta e irônica; Thalassa fala em fragmentos
(só depois do capítulo 1); Duarte é o comando, seca (só do capítulo 6, depois de aparecer na história); o Protocolo
fala em maiúsculas de máquina. Curtas (até ~55 letras no português) para caber em 3 linhas no rádio de 270 pontos.
Ordem: pt_BR, en, es, de, fr, ru, id, ja, ko, zh_TW, zh_CN.
"""

STRINGS = {
    # Última vida: calma, não pânico.
    "dialogue.react_last_life": [
        "Respira. Um casco basta. Estou aqui com você.", "Breathe. One hull is enough. I'm right here with you.",
        "Respira. Un casco basta. Estoy aquí contigo.", "Atme durch. Eine Hülle reicht. Ich bin bei dir.",
        "Respire. Une coque suffit. Je suis là avec toi.", "Дыши. Хватит и одного корпуса. Я с тобой.",
        "Tarik napas. Satu lambung cukup. Aku di sini bersamamu.", "深呼吸。装甲は一つで足りる。私がついてる。",
        "숨 쉬어요. 선체 하나면 충분해요. 내가 같이 있어요.", "深呼吸。一層裝甲就夠了。我陪著你。", "深呼吸。一层装甲就够了。我陪着你。"],
    # Passou do traço "Quase lá" (onde caiu na última tentativa).
    "dialogue.react_near_mark": [
        "Foi aqui que caímos da última vez… e seguimos subindo!", "This is where we fell last time… and we keep climbing!",
        "Aquí caímos la última vez… ¡y seguimos subiendo!", "Hier sind wir letztes Mal gefallen… und wir steigen weiter!",
        "C'est ici qu'on est tombés la dernière fois… et on monte encore !",
        "Здесь мы упали в прошлый раз… а теперь летим выше!", "Di sinilah kita jatuh terakhir kali… dan kita terus naik!",
        "前回はここで落ちた…でも今は昇り続けてる！", "지난번엔 여기서 떨어졌지… 그래도 계속 올라간다!",
        "上次我們在這裡墜落…這次繼續往上！", "上次我们在这里坠落…这次继续往上！"],
    # Passou do melhor progresso já feito na fase.
    "dialogue.react_new_height": [
        "Nunca subimos tanto aqui. Daqui pra cima é céu novo.", "We've never climbed this high here. It's new sky from now on.",
        "Nunca subimos tanto aquí. De aquí arriba, cielo nuevo.", "So hoch waren wir hier nie. Ab jetzt ist alles Neuland.",
        "Jamais montés aussi haut ici. Au-dessus, c'est un ciel neuf.", "Так высоко мы здесь ещё не бывали. Дальше — новое небо.",
        "Belum pernah kita setinggi ini. Di atas sini langit baru.", "ここまで昇ったのは初めてだ。この先は未知の空だ。",
        "여기까지 올라온 건 처음이야. 이제부턴 새로운 하늘이다.", "從沒在這裡飛這麼高。再往上就是新的天空。", "从没在这里飞这么高。再往上就是新的天空。"],
    # Trecho III vencido à frente do Fantasma do recorde.
    "dialogue.react_ghost_ahead": [
        "Ritmo de recorde, piloto. O Fantasma ficou para trás.", "Record pace, pilot. The ghost is behind you.",
        "Ritmo de récord, piloto. El fantasma quedó atrás.", "Rekordtempo, Pilotin. Der Geist liegt hinter dir.",
        "Rythme de record, pilote. Le fantôme est derrière toi.", "Рекордный темп, пилот. Призрак позади.",
        "Kecepatan rekor, pilot. Hantunya tertinggal di belakang.", "記録ペースだ、パイロット。ゴーストは後ろだ。",
        "기록 페이스야, 파일럿. 유령은 뒤처졌어.", "紀錄級的節奏，飛行員。幽靈被甩在後面了。", "纪录级的节奏，飞行员。幽灵被甩在后面了。"],
    # Parcial de um trecho acima da do recorde (Duarte do capítulo 6; Farol antes).
    "dialogue.react_record_pace_duarte": [
        "Parcial acima do seu recorde. Mantenha esse ritmo.", "Split ahead of your record. Hold that pace.",
        "Parcial por encima de tu récord. Mantén ese ritmo.", "Zwischenzeit über deinem Rekord. Halte das Tempo.",
        "Partiel au-dessus de ton record. Garde ce rythme.", "Отрезок лучше рекорда. Держите темп.",
        "Catatan sementara di atas rekormu. Pertahankan.", "区間記録を更新中。そのペースを維持せよ。",
        "구간 기록 경신 중. 그 페이스 유지하도록.", "分段成績超越紀錄。保持這個節奏。", "分段成绩超越纪录。保持这个节奏。"],
    "dialogue.react_record_pace": [
        "Parcial acima do seu recorde! Segue assim.", "Split ahead of your record! Keep it up.",
        "¡Parcial por encima de tu récord! Sigue así.", "Zwischenzeit über deinem Rekord! Weiter so.",
        "Partiel au-dessus de ton record ! Continue comme ça.", "Отрезок лучше рекорда! Так держать.",
        "Catatan sementara di atas rekor! Terus begitu.", "区間で記録を上回った！その調子だ。",
        "구간 기록보다 빨라! 계속 그렇게.", "分段超越紀錄！繼續保持。", "分段超越纪录！继续保持。"],
    # Trecho com nota SS (Thalassa do capítulo 2; Farol antes).
    "dialogue.react_section_ss_thalassa": [
        "Nota SS… Atlântida não via um voo assim há eras.", "SS… Atlantis hasn't seen flying like this in ages.",
        "Nota SS… Atlántida no veía un vuelo así desde hace eras.", "SS… So flog man in Atlantis seit Äonen nicht.",
        "SS… L'Atlantide n'a pas vu un tel vol depuis des âges.", "SS… Атлантида веками не видела такого полёта.",
        "SS… Atlantis belum melihat terbang seperti ini selama berabad-abad.", "SS…これほどの飛翔、アトランティスは久しく見ていない。",
        "SS… 아틀란티스는 이런 비행을 오랫동안 보지 못했어.", "SS…亞特蘭提斯已經好幾個紀元沒見過這樣的飛行。",
        "SS…亚特兰蒂斯已经好几个纪元没见过这样的飞行。"],
    "dialogue.react_section_ss": [
        "Nota SS! Ninguém aqui na base acredita no que vê.", "SS rank! Nobody at the base believes their eyes.",
        "¡Nota SS! Nadie en la base cree lo que ve.", "Note SS! Auf der Basis traut keiner seinen Augen.",
        "Note SS ! Personne à la base n'en croit ses yeux.", "Ранг SS! На базе никто не верит своим глазам.",
        "Nilai SS! Tak ada di pangkalan yang percaya.", "SS評価！基地の誰も自分の目を疑ってる。",
        "SS 등급! 기지의 누구도 눈을 믿지 못해.", "SS 評價！基地裡沒人敢相信自己的眼睛。", "SS 评价！基地里没人敢相信自己的眼睛。"],
    # Trecho com nota S (Duarte do capítulo 6; Farol antes).
    "dialogue.react_section_s_duarte": [
        "Trecho nota S. O comando registrou.", "S-rank section. Command has logged it.", "Tramo con nota S. El mando lo registró.",
        "Abschnitt mit Note S. Das Kommando hat es vermerkt.", "Section notée S. Le commandement l'a noté.",
        "Участок на S. Командование отметило.", "Bagian nilai S. Komando sudah mencatatnya.", "区間評価S。司令部が記録した。",
        "구간 S 등급. 사령부가 기록했다.", "區段 S 評價。指揮部已記錄。", "区段 S 评价。指挥部已记录。"],
    "dialogue.react_section_s": [
        "Trecho nota S! Isso foi voo de manual.", "S-rank section! That was textbook flying.",
        "¡Tramo con nota S! Eso fue un vuelo de manual.", "Abschnitt mit Note S! Fliegen wie im Lehrbuch.",
        "Section notée S ! Un vol digne du manuel.", "Участок на S! Полёт как по учебнику.",
        "Bagian nilai S! Terbang seperti di buku panduan.", "区間評価S！教本どおりの飛行だ。",
        "구간 S 등급! 교과서 같은 비행이야.", "區段 S 評價！教科書級的飛行。", "区段 S 评价！教科书级的飞行。"],
    # Muralha atravessada sem perder casco (o Protocolo do capítulo 3; Farol antes) e com arranhões.
    "dialogue.react_wall_perfect_protocol": [
        "ANOMALIA: MURALHA ATRAVESSADA SEM DANO.", "ANOMALY: WALL CROSSED WITHOUT DAMAGE.", "ANOMALÍA: MURALLA CRUZADA SIN DAÑO.",
        "ANOMALIE: WALL OHNE SCHADEN DURCHQUERT.", "ANOMALIE : MURAILLE TRAVERSÉE SANS DÉGÂTS.",
        "АНОМАЛИЯ: СТЕНА ПРОЙДЕНА БЕЗ УРОНА.", "ANOMALI: TEMBOK DILEWATI TANPA KERUSAKAN.", "異常：損傷なしで壁を突破。",
        "이상 징후: 무손상 장벽 돌파.", "異常：無損穿越巨牆。", "异常：无损穿越巨墙。"],
    "dialogue.react_wall_perfect": [
        "Muralha atravessada sem um arranhão. Impecável.", "Through the wall without a scratch. Flawless.",
        "Muralla cruzada sin un rasguño. Impecable.", "Durch den Wall ohne einen Kratzer. Makellos.",
        "Muraille traversée sans une égratignure. Impeccable.", "Стена пройдена без единой царапины. Безупречно.",
        "Menembus tembok tanpa goresan. Sempurna.", "傷ひとつなく壁を突破。完璧だ。", "흠집 하나 없이 장벽 돌파. 완벽해.",
        "毫髮無傷穿越巨牆。無懈可擊。", "毫发无伤穿越巨墙。无懈可击。"],
    "dialogue.react_wall_rough": [
        "Passamos a muralha. Com arranhões, mas passamos.", "We made it through the wall. Scratched, but through.",
        "Cruzamos la muralla. Con rasguños, pero la cruzamos.", "Durch den Wall. Mit Kratzern, aber durch.",
        "On a passé la muraille. Avec des égratignures, mais passée.", "Стену прошли. С царапинами, но прошли.",
        "Tembok terlewati. Lecet, tapi lewat.", "壁を越えた。傷だらけだけど、越えた。", "장벽 통과. 긁혔지만, 통과했어.",
        "穿過巨牆了。有點擦傷，但過了。", "穿过巨墙了。有点擦伤，但过了。"],
    # Mar em Fúria (rank do Mar no topo).
    "dialogue.react_sea_fury": [
        "O oceano inteiro está contra nós. Perfeito.", "The whole ocean is against us. Perfect.",
        "Todo el océano está contra nosotros. Perfecto.", "Der ganze Ozean ist gegen uns. Perfekt.",
        "L'océan entier est contre nous. Parfait.", "Весь океан против нас. Отлично.", "Seluruh samudra melawan kita. Sempurna.",
        "海のすべてが敵だ。上等。", "바다 전체가 우리 적이야. 완벽해.", "整片海洋都與我們為敵。正好。", "整片海洋都与我们为敌。正好。"],
    # Chefe perto do fim: o Protocolo (chefe de fase de máquina) e o Farol.
    "dialogue.react_boss_final_low": [
        "INTEGRIDADE CRÍTICA. RECALCULANDO… RECALCULANDO…", "INTEGRITY CRITICAL. RECALCULATING… RECALCULATING…",
        "INTEGRIDAD CRÍTICA. RECALCULANDO… RECALCULANDO…", "INTEGRITÄT KRITISCH. NEUBERECHNUNG… NEUBERECHNUNG…",
        "INTÉGRITÉ CRITIQUE. RECALCUL… RECALCUL…", "ЦЕЛОСТНОСТЬ КРИТИЧЕСКАЯ. ПЕРЕСЧЁТ… ПЕРЕСЧЁТ…",
        "INTEGRITAS KRITIS. MENGHITUNG ULANG… MENGHITUNG ULANG…", "完全性、危険域。再計算中…再計算中…",
        "무결성 위험. 재계산 중… 재계산 중…", "完整性危急。重新計算中…重新計算中…", "完整性危急。重新计算中…重新计算中…"],
    "dialogue.react_boss_low": [
        "Ele está cedendo! Só mais um pouco!", "It's giving way! Just a little more!", "¡Está cediendo! ¡Solo un poco más!",
        "Er gibt nach! Nur noch ein bisschen!", "Il cède ! Encore un petit effort !", "Он сдаёт! Ещё чуть-чуть!",
        "Dia mulai goyah! Sedikit lagi!", "崩れかけてる！あと少しだ！", "무너지고 있어! 조금만 더!", "它撐不住了！再加把勁！",
        "它撑不住了！再加把劲！"],
    # Ascensão (Thalassa do capítulo 2; Maré antes).
    "dialogue.react_ascension_thalassa": [
        "Assim voavam os nossos. Suba, filha da maré.", "This is how my people flew. Rise, daughter of the tide.",
        "Así volaban los nuestros. Sube, hija de la marea.", "So flogen die Unseren. Steig auf, Tochter der Flut.",
        "C'est ainsi que volaient les nôtres. Monte, fille de la marée.", "Так летали наши. Поднимайся, дочь прилива.",
        "Begitulah kaum kami terbang. Naiklah, putri pasang.", "我らはこう飛んでいた。昇れ、潮の娘よ。",
        "우리 일족은 이렇게 날았지. 올라라, 조수의 딸이여.", "我們的族人曾這樣飛翔。升起吧，潮汐之女。", "我们的族人曾这样飞翔。升起吧，潮汐之女。"],
    "dialogue.react_ascension": [
        "Ascensão. Agora sim, estamos voando.", "Ascension. Now we're really flying.", "Ascensión. Ahora sí estamos volando.",
        "Aufstieg. Jetzt fliegen wir richtig.", "Ascension. Là, on vole vraiment.", "Вознесение. Вот теперь мы летим.",
        "Kenaikan. Sekarang baru terbang sungguhan.", "アセンション。これでこそ飛んでるって感じ。", "승천. 이제야 제대로 나는 거지.",
        "飛升。這才叫飛行。", "飞升。这才叫飞行。"],
    # Arma principal no nível máximo.
    "dialogue.react_weapon_max": [
        "Arma no máximo. Escuta só como ela canta!", "Weapon maxed. Listen to it sing!", "Arma al máximo. ¡Escucha cómo canta!",
        "Waffe auf Maximum. Hör nur, wie sie singt!", "Arme au maximum. Écoute-la chanter !", "Оружие на максимуме. Слышишь, как поёт?",
        "Senjata maksimal. Dengar dia bernyanyi!", "武器は最大。この歌声を聴いて！", "무기 최대치. 노래하는 소리 좀 들어봐!",
        "武器滿級。聽聽它的歌聲！", "武器满级。听听它的歌声！"],
    # Primeiro Atlante resgatado entra na escolta (substitui o "Atlante na escolta!" da 1.41 nessa vez).
    "dialogue.react_first_drone_thalassa": [
        "Um dos meus voa com você agora. Obrigada.", "One of my people flies with you now. Thank you.",
        "Uno de los míos vuela contigo ahora. Gracias.", "Einer der Meinen fliegt jetzt mit dir. Danke.",
        "L'un des miens vole avec toi maintenant. Merci.", "Один из моих теперь летит с тобой. Спасибо.",
        "Salah satu kaumku kini terbang bersamamu. Terima kasih.", "私の同胞が今、あなたと飛んでいる。ありがとう。",
        "내 동족이 이제 너와 함께 날아. 고마워.", "我的族人如今與你同飛。謝謝你。", "我的族人如今与你同飞。谢谢你。"],
    "dialogue.react_first_drone": [
        "Atlante na escolta! Agora tem quem cubra sua asa.", "Atlantean on escort! Someone's covering your wing now.",
        "¡Atlante en la escolta! Ahora alguien cubre tu ala.", "Atlanter in der Eskorte! Jetzt deckt jemand deine Flanke.",
        "Atlante en escorte ! Quelqu'un couvre ton aile.", "Атлант в эскорте! Теперь твоё крыло прикрыто.",
        "Atlantis mengawal! Kini ada yang melindungi sayapmu.", "アトランティス人が護衛に！翼を守ってくれる。",
        "아틀란티스인 호위 합류! 이제 날개를 지켜줄 거야.", "亞特蘭提斯人加入護航！有人掩護你的側翼了。",
        "亚特兰蒂斯人加入护航！有人掩护你的侧翼了。"],
    # Escolta cheia (3 Atlantes).
    "dialogue.react_squad_full": [
        "Esquadrilha completa! Três asas atlantes com você.", "Full squadron! Three Atlantean wings with you.",
        "¡Escuadrilla completa! Tres alas atlantes contigo.", "Staffel komplett! Drei atlantische Flügel bei dir.",
        "Escadrille complète ! Trois ailes atlantes avec toi.", "Звено в сборе! Три атлантских крыла с тобой.",
        "Skuadron lengkap! Tiga sayap Atlantis bersamamu.", "編隊完成！アトランティスの翼が三つ、共にある。",
        "편대 완성! 아틀란티스 날개 셋이 함께야.", "編隊齊全！三對亞特蘭提斯之翼與你同在。", "编队齐全！三对亚特兰蒂斯之翼与你同在。"],
    # Recuperou a bolha de poder depois de um tiro.
    "dialogue.react_comeback": [
        "Peguei de volta. Ninguém tira isso de mim.", "Got it back. Nobody takes that from me.",
        "Lo recuperé. Nadie me quita eso.", "Zurückgeholt. Das nimmt mir keiner.", "Récupéré. Personne ne me prend ça.",
        "Вернула. Этого у меня никто не отнимет.", "Kuambil lagi. Tak ada yang bisa merebutnya.", "取り返した。誰にも渡さない。",
        "되찾았어. 아무도 이건 못 뺏어.", "搶回來了。誰也別想拿走。", "抢回来了。谁也别想拿走。"],
    # Corrente no multiplicador máximo.
    "dialogue.react_chain_max": [
        "Corrente no máximo! A base inteira está assistindo.", "Max chain! The whole base is watching.",
        "¡Cadena al máximo! Toda la base está mirando.", "Maximale Kette! Die ganze Basis schaut zu.",
        "Chaîne au max ! Toute la base regarde.", "Цепь на максимуме! Вся база смотрит.",
        "Rantai maksimal! Seluruh pangkalan menonton.", "チェイン最大！基地中が見てるぞ。", "체인 최대! 기지 전체가 보고 있어.",
        "連鎖全滿！整個基地都在看。", "连锁全满！整个基地都在看。"],
    # Reviveu (Duarte do capítulo 6; Farol antes).
    "dialogue.react_revived_duarte": [
        "De volta ao ar. A missão não espera.", "Back in the air. The mission won't wait.", "De vuelta en el aire. La misión no espera.",
        "Zurück in der Luft. Die Mission wartet nicht.", "De retour en vol. La mission n'attend pas.",
        "Снова в воздухе. Задание не ждёт.", "Kembali mengudara. Misi tidak menunggu.", "空に復帰。任務は待ってくれない。",
        "다시 하늘로. 임무는 기다려주지 않는다.", "重返空中。任務不等人。", "重返空中。任务不等人。"],
    "dialogue.react_revived": [
        "De volta ao ar. Respira e sobe de novo.", "Back in the air. Breathe and climb again.",
        "De vuelta en el aire. Respira y sube otra vez.", "Zurück in der Luft. Atme durch und steig wieder.",
        "De retour en vol. Respire et remonte.", "Снова в воздухе. Вдохни и набирай высоту.",
        "Kembali mengudara. Tarik napas dan naik lagi.", "空に戻った。深呼吸して、また昇ろう。", "다시 하늘로. 숨 고르고 다시 올라가자.",
        "重返空中。深呼吸，再往上飛。", "重返空中。深呼吸，再往上飞。"],
    # Metade da fase sem perder casco.
    "dialogue.react_clean_half": [
        "Meia fase sem um arranhão. Lindo de ver.", "Halfway without a scratch. Beautiful.",
        "Media fase sin un rasguño. Precioso.", "Halbe Mission ohne Kratzer. Wunderschön.",
        "La moitié sans une égratignure. Magnifique.", "Полпути без единой царапины. Красота.",
        "Setengah misi tanpa goresan. Indah sekali.", "半分まで無傷。見事だ。", "절반까지 무손상. 아름다워.",
        "半程毫髮無傷。真漂亮。", "半程毫发无伤。真漂亮。"],
    # Muitos raspões na missão.
    "dialogue.react_grazes": [
        "Raspando nas balas… é assim que eu gosto.", "Skimming the bullets… just how I like it.",
        "Rozando las balas… así me gusta.", "Haarscharf an den Kugeln… genau so mag ich's.",
        "Frôler les balles… c'est comme ça que j'aime.", "Впритирку к пулям… вот так я люблю.",
        "Menyerempet peluru… begini yang kusuka.", "弾をかすめて…これが好きなの。", "총알을 스치며… 이게 내 스타일이지.",
        "擦著子彈飛…我就喜歡這樣。", "擦着子弹飞…我就喜欢这样。"],
    # Primeiro poder supremo (nível III) da missão (Thalassa do capítulo 2; Maré antes).
    "dialogue.react_supreme_thalassa": [
        "Esse poder… eu me lembro dele.", "That power… I remember it.", "Ese poder… lo recuerdo.", "Diese Macht… ich erinnere mich.",
        "Ce pouvoir… je m'en souviens.", "Эта сила… я её помню.", "Kekuatan itu… aku mengingatnya.", "その力…覚えている。",
        "그 힘… 기억나.", "那股力量…我記得。", "那股力量…我记得。"],
    "dialogue.react_supreme": [
        "Poder supremo. Quero ver o Protocolo copiar essa.", "Supreme power. Let the Protocol try copying that.",
        "Poder supremo. Que el Protocolo intente copiar eso.", "Höchste Macht. Soll das Protokoll das mal kopieren.",
        "Pouvoir suprême. Que le Protocole essaie de copier ça.", "Высшая сила. Пусть Протокол попробует повторить.",
        "Kekuatan tertinggi. Coba Protokol tiru itu.", "究極の力。プロトコルに真似できるもんならね。",
        "최강의 힘. 프로토콜이 따라 해 보라지.", "至高之力。看協議怎麼模仿。", "至高之力。看协议怎么模仿。"],
    # Clima severo vencido (weather_mastered).
    "dialogue.react_storm_tamed": [
        "Você domou a tempestade. Nenhum radar previa isso.", "You tamed the storm. No radar saw that coming.",
        "Domaste la tormenta. Ningún radar lo previó.", "Du hast den Sturm gezähmt. Kein Radar sah das kommen.",
        "Tu as dompté la tempête. Aucun radar ne l'avait prévu.", "Ты укротила бурю. Ни один радар такого не ждал.",
        "Kau menjinakkan badai. Tak ada radar yang menduganya.", "嵐を手なずけたな。どのレーダーも予想してなかった。",
        "폭풍을 길들였어. 어떤 레이더도 예상 못 했지.", "你馴服了風暴。沒有雷達料到這一幕。", "你驯服了风暴。没有雷达料到这一幕。"],
    # Atlantes resgatados na missão (Thalassa do capítulo 2; Farol antes).
    "dialogue.react_rescued_thalassa": [
        "Cada atlante salvo é uma luz que volta à cidade.", "Every Atlantean saved is a light returning to the city.",
        "Cada atlante salvado es una luz que vuelve a la ciudad.", "Jeder gerettete Atlanter ist ein Licht für die Stadt.",
        "Chaque Atlante sauvé est une lumière qui revient à la cité.", "Каждый спасённый атлант — огонёк, вернувшийся в город.",
        "Setiap Atlantis yang selamat adalah cahaya yang kembali ke kota.", "救われた同胞は一人ひとり、都に戻る灯だ。",
        "구한 아틀란티스인 하나하나가 도시로 돌아가는 빛이야.", "每救下一位亞特蘭提斯人，城中便多一盞燈。",
        "每救下一位亚特兰蒂斯人，城中便多一盏灯。"],
    "dialogue.react_rescued": [
        "Mais atlantes a salvo. A cidade vai lembrar disso.", "More Atlanteans safe. The city will remember this.",
        "Más atlantes a salvo. La ciudad lo recordará.", "Mehr Atlanter in Sicherheit. Die Stadt wird es nicht vergessen.",
        "Plus d'Atlantes à l'abri. La cité s'en souviendra.", "Ещё атланты спасены. Город это запомнит.",
        "Lebih banyak Atlantis selamat. Kota akan mengingatnya.", "また同胞が助かった。都は忘れないだろう。",
        "아틀란티스인들이 더 구조됐어. 도시는 기억할 거야.", "又有亞特蘭提斯人獲救。城市會記住的。", "又有亚特兰蒂斯人获救。城市会记住的。"],
    # Muitos abates na missão.
    "dialogue.react_kills": [
        "Já perdi a conta dos abates. O Protocolo, não.", "I've lost count of the kills. The Protocol hasn't.",
        "Ya perdí la cuenta de los derribos. El Protocolo, no.", "Ich habe die Abschüsse nicht mehr gezählt. Das Protokoll schon.",
        "J'ai perdu le compte des abattages. Pas le Protocole.", "Я сбилась со счёта. Протокол — нет.",
        "Aku sudah lupa hitungan. Protokol tidak.", "撃墜数はもう数えてない。プロトコルは数えてるけど。",
        "격추 수는 이미 잊었어. 프로토콜은 아니겠지만.", "我早就數不清擊落多少了。協議可沒忘。", "我早就数不清击落多少了。协议可没忘。"],
    # Chefe de meio de fase derrubado.
    "dialogue.react_guardian_down": [
        "Guardião no chão! Caminho livre, por enquanto.", "Guardian down! The way is clear, for now.",
        "¡Guardián abatido! Camino libre, por ahora.", "Wächter gefallen! Der Weg ist frei, vorerst.",
        "Gardien abattu ! La voie est libre, pour l'instant.", "Страж повержен! Путь свободен, пока что.",
        "Penjaga tumbang! Jalan aman, untuk sementara.", "ガーディアン撃破！ひとまず道は開けた。", "수호자 격추! 일단은 길이 열렸어.",
        "守護者倒下！暫時暢通無阻。", "守护者倒下！暂时畅通无阻。"],
}
