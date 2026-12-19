"""Textos da 1.45 "Bifurcação" (.ai/09-plano-sensacao-de-progresso.md, item S; scripts/sim/sim_fork.gd,
scripts/view/fork_gates.gd, scripts/game/hud_sections.gd e scripts/app/screens/map_screen.gd): no fim do trecho II
de toda m2 a corrente se divide em dois portões, e o trecho III vira a Corrente Calma (ondas mais leves) ou a Corrente
Funda (uma Muralha a mais e pérolas ×1,5). O jogo põe os títulos e as placas dos portões em caixa alta.

Nomes do trecho III de cada ramo: section.<m2>.3c (Calma) e section.<m2>.3d (Funda), como os de tools/i18n/sections.py
(até 22 caracteres em pt-BR, nenhum repetido, sem "Mergulho"); o resto da missão continua com section.<m2>.<1..4>.
Ordem: pt_BR, en, es, de, fr, ru, id, ja, ko, zh_TW, zh_CN.
"""

_BRANCHES = {
    # Capítulo 1 · Oceano (trecho III: Convés Partido)
    "c1m2": [
        ["Convés à Deriva", "Drifting Deck", "Cubierta a la Deriva", "Treibendes Deck", "Pont à la Dérive",
         "Дрейфующая палуба", "Dek Terapung", "漂う甲板", "떠도는 갑판", "漂流甲板", "漂流甲板"],
        ["Porão Inundado", "Flooded Hold", "Bodega Inundada", "Gefluteter Laderaum", "Cale Inondée",
         "Затопленный трюм", "Palka Terendam", "浸水した船倉", "침수된 선창", "淹沒船艙", "淹没船舱"],
    ],
    # Capítulo 2 · Atlântida (Estufa Perdida)
    "c2m2": [
        ["Estufa Serena", "Serene Hothouse", "Invernadero Sereno", "Stilles Glashaus", "Serre Sereine",
         "Тихая оранжерея", "Rumah Kaca Tenang", "静かな温室", "고요한 온실", "靜謐溫室", "静谧温室"],
        ["Raízes Profundas", "Deep Roots", "Raíces Profundas", "Tiefe Wurzeln", "Racines Profondes",
         "Глубокие корни", "Akar Dalam", "深き根", "깊은 뿌리", "深處之根", "深处之根"],
    ],
    # Capítulo 3 · Tempestade (Calmaria Falsa)
    "c3m2": [
        ["Calmaria Branda", "Gentle Lull", "Calma Suave", "Sanfte Flaute", "Accalmie Douce", "Мягкое затишье",
         "Teduh Lembut", "穏やかな凪", "잔잔한 고요", "溫和靜風", "温和静风"],
        ["Calmaria Traiçoeira", "Treacherous Lull", "Calma Traicionera", "Tückische Flaute", "Accalmie Perfide",
         "Коварное затишье", "Teduh Licik", "裏切りの凪", "배신의 고요", "險惡靜風", "险恶静风"],
    ],
    # Capítulo 4 · Vulcão (Martelo Rubro)
    "c4m2": [
        ["Forja Adormecida", "Sleeping Forge", "Forja Dormida", "Schlafende Schmiede", "Forge Endormie",
         "Спящая кузня", "Tempa Tertidur", "眠る鍛冶場", "잠든 대장간", "沉睡熔爐", "沉睡熔炉"],
        ["Veio de Magma", "Magma Vein", "Veta de Magma", "Magmaader", "Veine de Magma", "Жила магмы", "Urat Magma",
         "マグマの鉱脈", "마그마 광맥", "岩漿礦脈", "岩浆矿脉"],
    ],
    # Capítulo 5 · Cidade (Andares em Fuga)
    "c5m2": [
        ["Andares Lentos", "Slow Floors", "Pisos Lentos", "Langsame Etagen", "Étages Lents", "Медленные этажи",
         "Lantai Pelan", "ゆるやかな階層", "느린 층계", "緩行樓層", "缓行楼层"],
        ["Poço do Elevador", "Elevator Shaft", "Hueco del Ascensor", "Aufzugsschacht", "Cage d'Ascenseur",
         "Шахта лифта", "Lorong Lift", "エレベーター坑", "승강기 통로", "電梯豎井", "电梯竖井"],
    ],
    # Capítulo 6 · Gelo (Degraus do Trono)
    "c6m2": [
        ["Degraus de Neve", "Snowy Steps", "Escalones Nevados", "Verschneite Stufen", "Marches Enneigées",
         "Снежные ступени", "Tangga Bersalju", "雪の階段", "눈 덮인 계단", "積雪台階", "积雪台阶"],
        ["Cripta do Trono", "Throne Crypt", "Cripta del Trono", "Thronkrypta", "Crypte du Trône", "Склеп трона",
         "Kripta Takhta", "玉座の地下墓所", "왕좌의 지하묘", "王座地窖", "王座地窖"],
    ],
    # Capítulo 7 · Estratosfera (Duelo nas Alturas)
    "c7m2": [
        ["Céu de Brisa", "Breezy Sky", "Cielo de Brisa", "Luftiger Himmel", "Ciel de Brise", "Лёгкий бриз",
         "Langit Semilir", "そよ風の空", "산들바람 하늘", "微風之空", "微风之空"],
        ["Queda Livre", "Free Fall", "Caída Libre", "Freier Fall", "Chute Libre", "Свободное падение", "Terjun Bebas",
         "自由落下", "자유 낙하", "自由落體", "自由落体"],
    ],
    # Capítulo 8 · Órbita (Eclusa Estelar)
    "c8m2": [
        ["Eclusa Silenciosa", "Silent Airlock", "Esclusa Silenciosa", "Stille Schleuse", "Sas Silencieux",
         "Тихий шлюз", "Ruang Kedap Sunyi", "静かなエアロック", "고요한 에어록", "靜默氣閘", "静默气闸"],
        ["Vácuo Profundo", "Deep Vacuum", "Vacío Profundo", "Tiefes Vakuum", "Vide Profond", "Глубокий вакуум",
         "Hampa Dalam", "深き真空", "깊은 진공", "深層真空", "深层真空"],
    ],
    # Capítulo 9 · Núcleo (Pulso do Núcleo)
    "c9m2": [
        ["Pulso Lento", "Slow Pulse", "Pulso Lento", "Langsamer Puls", "Pouls Lent", "Медленный пульс",
         "Denyut Pelan", "ゆるやかな鼓動", "느린 맥박", "緩慢脈動", "缓慢脉动"],
        ["Câmara Ardente", "Burning Chamber", "Cámara Ardiente", "Glühende Kammer", "Chambre Ardente",
         "Пылающая камера", "Bilik Membara", "燃える炉室", "불타는 방", "熾熱腔室", "炽热腔室"],
    ],
    # Capítulo 10 · Fossa Hadal (Pressão Máxima)
    "c10m2": [
        ["Pressão Branda", "Easing Pressure", "Presión Suave", "Nachlassender Druck", "Pression Douce",
         "Ослабшее давление", "Tekanan Reda", "和らぐ水圧", "누그러진 수압", "舒緩水壓", "舒缓水压"],
        ["Abismo sem Fundo", "Bottomless Abyss", "Abismo sin Fondo", "Bodenloser Abgrund", "Abîme sans Fond",
         "Бездонный провал", "Jurang Tak Berdasar", "底なしの淵", "끝없는 심연", "無底深淵", "无底深渊"],
    ],
}

STRINGS = {f"section.{mission}.3{suffix}": names for mission, rows in _BRANCHES.items()
           for suffix, names in zip(("c", "d"), rows)}

STRINGS.update({
    # Nome de cada ramo (faixa da escolha e Carta).
    "hud.fork_calm": ["Corrente Calma", "Calm Current", "Corriente Calma", "Ruhige Strömung", "Courant calme",
                      "Тихое течение", "Arus Tenang", "穏やかな海流", "잔잔한 해류", "平靜洋流", "平静洋流"],
    "hud.fork_deep": ["Corrente Funda", "Deep Current", "Corriente Profunda", "Tiefe Strömung", "Courant profond",
                      "Глубинное течение", "Arus Dalam", "深い海流", "깊은 해류", "深層洋流", "深层洋流"],
    # Placas curtas nos portões (ao lado da seta; cabem na metade do campo em retrato).
    "hud.fork_gate_calm": ["Calma", "Calm", "Calma", "Ruhig", "Calme", "Тихо", "Tenang", "穏やか", "잔잔", "平靜",
                           "平静"],
    "hud.fork_gate_deep": ["Funda", "Deep", "Profunda", "Tief", "Profond", "Глубь", "Dalam", "深海", "심해", "深層",
                           "深层"],
    # O que cada portão dá (embaixo da placa).
    "hud.fork_calm_desc": ["Ondas mais leves", "Lighter waves", "Oleadas más ligeras", "Leichtere Wellen",
                           "Vagues plus légères", "Волны полегче", "Gelombang lebih ringan", "敵の波が軽い",
                           "약한 적 무리", "敵潮較輕", "敌潮较轻"],
    "hud.fork_deep_desc": ["Muralha extra · pérolas ×1,5", "Extra Wall · pearls ×1.5", "Muralla extra · perlas ×1,5",
                           "Extra-Wall · Perlen ×1,5", "Muraille en plus · perles ×1,5", "Ещё стена · жемчуг ×1,5",
                           "Tembok ekstra · mutiara ×1,5", "壁が追加・真珠×1.5", "장벽 추가 · 진주 ×1.5",
                           "額外巨牆・珍珠×1.5", "额外巨墙・珍珠×1.5"],
    # Dica no alto enquanto a linha desce.
    "hud.fork_hint": ["Escolha um portão", "Pick a gate", "Elige una puerta", "Wähle ein Tor", "Choisis une porte",
                      "Выбери врата", "Pilih gerbang", "ゲートを選べ", "관문을 골라라", "選擇一道門", "选择一道门"],
    # Carta: a linha do cartão da missão com os dois lados (★ feito, ☆ por fazer).
    "map.fork": ["Bifurcação", "Fork", "Bifurcación", "Gabelung", "Bifurcation", "Развилка", "Percabangan", "分岐",
                 "갈림길", "分歧", "分歧"],
})
