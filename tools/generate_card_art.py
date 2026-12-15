"""Build original, scalable screen-printed illustrations for the card catalogue.
Run from the repository root. No external packages or downloaded assets required.
"""
from pathlib import Path
import math
import random
import re

PALETTES = {'red': '#e65760', 'blue': '#539ed1', 'green': '#65aa75', 'yellow': '#dfaf49', 'purple': '#9b7dc2', 'orange': '#dd8350'}
INK = '#242135'
PAPER = '#f5e7c7'

def path(d, fill=PAPER, stroke=INK, sw=4):
    return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round" stroke-linecap="round"/>'
def circle(x,y,r,fill=PAPER,stroke=INK,sw=4):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>'
def poly(points, fill=PAPER, sw=4):
    return f'<polygon points="{points}" fill="{fill}" stroke="{INK}" stroke-width="{sw}" stroke-linejoin="round"/>'
def star(x,y,r,n=5):
    pts=[]
    for i in range(n*2):
        a=-math.pi/2+i*math.pi/n
        k=r if i%2==0 else r*.43
        pts.append(f'{x+math.cos(a)*k:.1f},{y+math.sin(a)*k:.1f}')
    return poly(' '.join(pts))

def motif(key, accent):
    if key == 'orb':
        return circle(100,114,57,accent)+circle(100,114,44,'none',PAPER,3)+circle(83,95,13)+path('M28 142 Q98 190 174 95 M27 132 Q98 169 170 84','none',PAPER,5)+star(155,42,14)
    if key == 'core':
        return circle(100,115,70,accent)+path('M59 66 L87 86 L73 120 L105 135 L92 176 M141 61 L117 96 L143 122 L126 163','none',INK,9)+circle(101,114,21)+path('M34 36 L44 52 M164 176 L174 192','none',PAPER,5)
    if key == 'glacier':
        return poly('13,137 55,49 86,82 113,23 184,138',accent)+poly('55,49 67,110 35,94')+poly('113,23 135,122 93,78')+path('M13 137 L184 138 L144 166 L94 198 L48 171 Z',accent)+path('M33 153 L162 153 M66 171 L134 171','none',PAPER,3)
    if key == 'prism':
        return poly('97,39 43,170 158,170',accent)+poly('97,39 97,150 43,170')+path('M3 96 L84 110','none',PAPER,5)+''.join(path(f'M104 114 L197 {128+j*12}','none',c,5) for j,c in enumerate(['#ed7774','#e4bc62','#7dc88e','#71b9d5','#b193d2'] if accent == '#9b87be' else [accent]*5))+path('M97 39 L97 150 L158 170','none',INK,3)
    if key == 'edge':
        return poly('103,20 61,132 102,161 141,132',accent)+poly('103,20 103,145 61,132')+path('M100 156 L100 197 M75 180 L125 180','none',PAPER,9)+poly('29,136 47,112 45,151',accent)+poly('160,164 176,136 180,182',accent)
    if key == 'spark':
        return star(100,112,65,8)+circle(100,112,24,accent)+path('M27 53 L46 70 M150 161 L176 188 M166 51 L149 69 M46 161 L26 181','none',PAPER,6)
    if key == 'laser':
        return path('M17 136 L66 87 L103 121 L54 170 Z',accent)+circle(81,103,23)+path('M95 88 L160 23 M108 101 L190 57','none',PAPER,7)+path('M102 95 L178 26','none',accent,12)+star(178,27,17)+path('M32 146 L25 180 L50 180 L61 158',accent)
    if key == 'echo':
        return path('M42 77 L68 77 L106 43 L106 183 L68 149 L42 149 Z',accent)+path('M124 81 Q151 113 124 146 M142 60 Q187 113 142 168','none',PAPER,7)
    if key == 'collapse':
        return circle(100,114,64,accent)+circle(100,114,40,INK)+path('M24 24 L67 69 L52 88 M178 27 L139 69 L158 89 M28 194 L68 154 L52 139 M177 192 L136 154 L155 134','none',PAPER,5)+star(100,114,21)
    if key == 'cycle':
        return path('M47 98 Q68 31 130 63 L122 43 L167 66 L134 101 L135 80 Q84 54 64 108 Z',accent)+path('M155 130 Q134 198 72 165 L80 185 L35 162 L68 127 L67 148 Q117 173 138 120 Z',accent)+path('M85 114 Q85 89 108 87 Q132 111 108 133 Z')
    if key == 'cascade':
        return poly('48,28 74,43 74,73 48,88 22,73 22,43',accent)+poly('106,86 132,101 132,131 106,146 80,131 80,101',accent)+poly('154,145 180,160 180,190 154,205 128,190 128,160',accent)+path('M90 42 Q142 39 150 87 M35 113 Q38 165 83 178','none',PAPER,5)+poly('150,102 138,82 162,82')+poly('99,179 77,168 77,190')
    if key == 'barrel':
        return path('M53 51 Q100 32 147 51 Q169 119 147 187 Q100 207 53 187 Q31 119 53 51 Z',accent)+path('M52 56 Q100 75 148 56 M48 80 Q100 100 152 80 M48 157 Q100 176 152 157 M52 184 Q100 204 148 184','none',INK,8)+path('M75 66 L72 186 M103 70 L103 193 M131 66 L135 186','none',PAPER,3)
    if key == 'avalanche':
        return poly('23,95 50,57 81,79 71,111 38,127',accent)+poly('100,128 131,87 178,112 181,163 138,190 105,169',accent)+poly('92,23 119,29 111,54 83,50')+path('M43 20 L35 39 M144 40 L135 61 M29 148 L20 170 M91 151 L82 180','none',PAPER,5)
    if key == 'weave':
        colors=['#ed7774','#e4bc62','#7dc88e','#71b9d5','#b193d2']
        return ''.join(path(f'M{30+j*30} 27 Q{80+j*20} 114 {30+j*30} 196','none',c,11) for j,c in enumerate(colors))+''.join(path(f'M20 {47+j*32} Q100 {85+j*18} 182 {47+j*32}','none',c,9) for j,c in enumerate(reversed(colors)))
    if key == 'cell':
        return poly('100,25 167,66 167,151 100,195 33,151 33,66',accent)+poly('100,25 167,66 100,108 33,66')+poly('100,108 167,66 167,151 100,195','#71b9d5')+poly('100,108 33,66 33,151 100,195','#ed7774')+star(100,109,23)
    if key == 'blast':
        return ''.join(poly(f'100,111 {x},{y} {x+17},{y+31}',accent) for x,y in [(26,28),(96,14),(160,35),(159,144),(95,169),(19,150)])+star(100,111,30)
    if key == 'cannon':
        return path('M42 130 L134 56 L159 85 L67 159 Z',accent)+path('M43 128 L20 156 L56 190 L78 160 Z')+circle(133,87,25,accent)+circle(133,87,14,INK)+circle(65,174,25,accent)+circle(65,174,8)+path('M156 55 L176 31 M171 80 L192 74','none',PAPER,5)
    if key == 'genius':
        return path('M68 193 L72 148 Q36 116 52 75 Q68 35 108 43 Q158 45 150 99 L170 122 L146 126 L140 157 L114 157 L112 193 Z',accent)+path('M66 89 Q66 59 87 69 Q98 49 109 70 Q137 62 136 89 Q145 107 123 112 L81 112 Q61 111 66 89 Z')+path('M103 68 L96 88 L111 101 M76 82 L86 95 M126 79 L118 93','none',accent,3)
    if key == 'deluge':
        return path('M30 158 L30 83 Q53 47 77 83 Q102 41 126 80 Q155 48 178 82 L178 158 Z',accent)+path('M17 167 Q39 143 62 166 T108 166 T154 166 T198 166 L198 204 L17 204 Z',accent)+''.join(path(f'M{x} 95 L{x-8} 129','none',PAPER,5) for x in [45,80,115,150])+path('M23 187 Q52 170 80 188 T139 188 T192 188','none',PAPER,4)
    if key in ['orb','ember','core']:
        return path('M60 155 C22 120 62 100 48 73 C84 94 89 53 99 30 C108 76 151 92 141 130 C168 157 137 192 99 190 C67 190 43 177 60 155',accent)+circle(100,139,32)+path('M83 146 Q100 109 118 144 Q105 168 83 146',accent)
    if key in ['laser','bolt','spark','surge']:
        return circle(100,111,57,accent)+poly('113,33 55,122 93,122 78,189 145,97 104,97')+path('M29 64 L47 77 M159 151 L178 166 M31 155 L49 147 M153 61 L172 46','none',PAPER,5)
    if key in ['ice','prism','glacier','edge']:
        return poly('100,27 154,91 139,168 93,191 48,147 54,76',accent)+path('M100 27 L83 97 L93 191 M54 76 L83 97 L154 91 M83 97 L139 168','none',INK,3)+poly('100,39 89,91 139,88',PAPER,2)+path('M48 174 L24 192 L71 194 M145 177 L174 193 L118 197',PAPER)
    if key in ['tide','deluge','storm','avalanche']:
        return path('M16 168 C34 169 34 139 60 135 C96 132 89 89 123 67 C160 43 194 73 163 101 C171 75 140 70 132 99 C119 140 177 159 184 174 L184 194 L16 194 Z',accent)+path('M22 179 C68 186 63 154 101 155 C129 155 140 180 179 180','none',PAPER,7)+path('M25 121 C45 116 48 92 73 92 M109 42 L123 26 M155 38 L166 24','none',PAPER,4)
    if key in ['growth','forest','vine','bloom','cycle','spore']:
        stem=path('M100 193 C105 160 84 127 105 63','none',PAPER,8)
        if key=='spore':
            return path('M84 182 L88 119 L116 119 L124 182 Z')+path('M28 119 Q31 41 100 40 Q167 42 177 119 Z',accent)+circle(72,79,10)+circle(130,92,14)+circle(107,62,7)+path('M34 192 Q100 176 172 192','none',PAPER,5)
        leaves=''
        for x,y,flip in [(99,160,1),(94,127,-1),(102,94,1)]:
            leaves+=path(f'M{x} {y} Q{x+flip*65} {y+1} {x+flip*56} {y-46} Q{x+flip*10} {y-48} {x} {y}',accent)
            leaves+=path(f'M{x} {y} L{x+flip*40} {y-31}','none',PAPER,3)
        if key=='bloom':
            for i in range(6):
                a=i*math.pi/3
                leaves+=circle(round(104+23*math.cos(a)),round(58+23*math.sin(a)),16,accent)
            leaves+=circle(104,58,14)
        if key=='forest':
            leaves=poly('29,156 52,100 41,100 64,43 89,100 78,100 100,156',accent)+poly('96,158 119,95 107,95 137,30 167,95 155,95 179,158',accent)+path('M64 151 L64 189 M137 150 L137 189','none',PAPER,7)
        return stem+leaves+path('M58 197 Q99 180 142 197','none',PAPER,5)
    if key in ['coin','touch','fever','vein','jackpot']:
        coins=''
        for x,y,r in [(62,161,29),(137,159,30),(101,111,39)]:
            coins+=circle(x,y,r,accent)+circle(x,y,r-7,'none',PAPER,2)+path(f'M{x-7} {y+12} L{x+8} {y-12} M{x-10} {y-10} L{x+10} {y-10} M{x-10} {y+10} L{x+10} {y+10}','none',PAPER,3)
        if key=='jackpot':
            coins+=path('M51 79 L40 35 L79 53 L101 23 L123 53 L163 35 L151 79 Z',accent)+circle(101,58,8,INK)
        elif key=='touch':
            coins+=path('M51 80 L64 28 L73 29 L72 59 L87 21 L96 25 L87 67 L108 31 L117 37 L99 81','none',PAPER,7)
        else: coins+=star(53,50,16)+star(147,50,12)
        return coins
    if key in ['vortex','maelstrom','echo','collapse','weave']:
        s=''
        for i in range(5):
            angle=i*72
            s+=f'<g transform="rotate({angle} 100 112)">'+path('M96 111 C25 76 42 10 92 24 C60 32 73 66 124 86 C170 103 181 156 138 185 C162 144 129 135 96 111',accent)+'</g>'
        return s+circle(100,112,20,INK)+circle(97,107,7,PAPER,'none')
    if key=='battery':
        return path('M70 45 L83 45 L83 29 L117 29 L117 45 L131 45 L131 190 L70 190 Z',accent)+poly('108,68 82,119 100,119 92,165 121,104 102,104')+path('M78 53 L124 53 M78 181 L124 181','none',PAPER,3)
    if key in ['ram','slam','riot','demolition']:
        return path('M45 138 L106 65 L146 104 L83 174 Z',accent)+path('M91 46 L116 24 L177 85 L155 110 Z')+path('M45 138 L62 156 M31 182 L13 189 M98 181 L108 200 M23 132 L8 124','none',PAPER,5)+star(58,184,19)
    if key in ['barrel','bomb','shell','blast']:
        return circle(100,132,55,accent)+path('M83 77 L83 62 L114 62 L114 77 Z')+path('M100 63 C126 49 116 32 142 32','none',PAPER,5)+star(153,32,18)+path('M66 110 Q52 135 68 154','none',PAPER,8)+poly('98,101 81,136 100,136 95,162 124,124 104,124',INK,2)
    if key in ['clockwork','cascade']:
        return circle(100,112,67,accent)+circle(100,112,53,PAPER)+path('M100 72 L100 112 L131 130','none',INK,7)+circle(100,112,6,INK)+''.join(path(f'M{100+math.cos(i*math.pi/6)*44:.1f} {112+math.sin(i*math.pi/6)*44:.1f} L{100+math.cos(i*math.pi/6)*49:.1f} {112+math.sin(i*math.pi/6)*49:.1f}','none',INK,3) for i in range(12))+path('M53 40 L32 18 M146 40 L168 18 M64 180 L52 197 M137 180 L149 197','none',PAPER,6)
    if key in ['mirror','genius','cannon']:
        return path('M57 190 L68 173 L68 50 Q100 14 134 50 L134 173 L145 190 Z',accent)+path('M78 58 Q100 36 123 58 L123 164 L78 164 Z')+path('M83 139 L117 77 M86 155 L118 98','none',accent,7)+circle(101,177,5,PAPER)
    if key=='harvest':
        return path('M62 192 L116 46','none',PAPER,9)+path('M85 62 Q158 3 182 91 Q140 58 85 62',accent)+path('M33 176 L67 143 L73 179 Z',accent)
    if key=='meteor':
        return path('M31 51 L147 111 L164 152 L118 178 Z',accent)+circle(133,145,38)+circle(144,137,9,accent)+circle(121,155,12,accent)+path('M40 23 L120 91 M20 88 L79 119','none',PAPER,7)
    if key=='frenzy':
        return path('M26 70 L69 83 L99 37 L126 82 L176 68 L157 157 L101 190 L44 158 Z',accent)+poly('54,108 86,118 67,136',INK)+poly('145,108 113,118 132,136',INK)+path('M70 157 L84 148 L100 159 L115 148 L131 157','none',PAPER,5)
    # Rainbow bridge/cell: an architectural illustration, with distinct arches.
    return path('M25 184 L25 102 Q100 -12 175 102 L175 184 L147 184 L147 111 Q100 37 53 111 L53 184 Z',accent)+''.join(path(f'M{38+i*8} 177 L{38+i*8} 106 Q100 {10+i*13} {162-i*8} 106 L{162-i*8} 177','none',c,5) for i,c in enumerate(['#ed7774','#e4bc62','#7dc88e','#71b9d5','#b193d2'] if accent == '#9b87be' else [accent]*5))+path('M16 191 L184 191','none',PAPER,5)

SPECIAL={'chromatic_bomb':'bomb','gold_fever':'fever','golden_touch':'touch','bomb_shell':'shell','rainbow_cell':'cell','rainbow_weave':'weave','glass_edge':'edge','glass_cannon':'cannon','fragile_genius':'genius','shatter_blast':'blast','gilded_vein':'vein','molten_core':'core','cursed_jackpot':'jackpot'}
for src in sorted(Path('resources/cards').glob('*.tres')):
    card=src.stem
    # These cards have dedicated illustrations maintained separately.
    if card in {'thermal_reactor', 'ice_bank', 'condenser', 'red_overload', 'blessed_jackpot'}:
        continue
    # Gameplay color is authoritative, including cards without a color in their name.
    color=int(re.search(r'^color = (-?\d+)$', src.read_text(), re.M)[1])
    accent=list(PALETTES.values())[color] if color >= 0 else '#9b87be'
    key=SPECIAL.get(card,card.split('_')[-1])
    rng=random.Random(card)
    lines=''
    for i in range(24):
        a=i*math.pi/12
        lines+=f'<path d="M100 112 L{100+math.cos(a)*210:.1f} {112+math.sin(a)*210:.1f}" stroke="{PAPER}" stroke-opacity=".12" stroke-width="{rng.randint(2,7)}"/>'
    # Individual scene composition and print texture stay deterministic per card.
    dots=''.join(f'<circle cx="{rng.randrange(8,192)}" cy="{rng.randrange(8,212)}" r=".8" fill="{PAPER}" opacity=".28"/>' for _ in range(110))
    image=f'''<svg xmlns="http://www.w3.org/2000/svg" width="200" height="220" viewBox="0 0 200 220">
<defs><clipPath id="frame"><rect x="3" y="3" width="194" height="214" rx="8"/></clipPath></defs>
<g clip-path="url(#frame)"><rect width="200" height="220" fill="{INK}"/>
<circle cx="100" cy="109" r="91" fill="{accent}" opacity=".28"/>{lines}
<path d="M0 192 Q45 167 95 192 T200 186 L200 220 L0 220Z" fill="{accent}" opacity=".4"/>
{motif(key,accent)}{dots}</g><rect x="3" y="3" width="194" height="214" rx="8" fill="none" stroke="{INK}" stroke-width="4"/>
<path d="M10 25 L10 10 L25 10 M175 10 L190 10 L190 25 M190 195 L190 210 L175 210 M25 210 L10 210 L10 195" fill="none" stroke="{PAPER}" stroke-width="2"/>
</svg>'''
    Path(f'assets/cards/{card}.svg').write_text(image)
print('Created card illustrations from gameplay colors')
