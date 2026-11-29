"""Compile the original hand-drawn shorelines into selectable vector cells."""
import json
from pathlib import Path

REGIONS = [
    ("Boreália", 5, "#d9a86c", (203, 57),
     [(47,132),(68,115),(92,117),(113,91),(147,93),(173,78),(207,89),(246,80),(271,93),(275,113),(310,110),(328,129),(310,145),(299,176),(274,182),(273,205),(246,210),(231,224),(254,254),(222,261),(198,238),(162,228),(140,211),(106,208),(97,188),(65,180),(57,158),(37,154)],
     [("Vigia",77,142),("Granito",143,127),("Glacial",216,112),("Lúmen",281,141),("Terral",119,184),("Faial",191,181),("Estreito",231,228)]),
    ("Merídia", 2, "#acd18c", (177, 371),
     [(253,276),(280,263),(310,273),(331,266),(354,282),(382,290),(407,319),(391,343),(406,368),(382,379),(371,407),(347,418),(343,449),(321,469),(313,498),(289,509),(277,480),(284,449),(270,429),(280,405),(265,380),(274,359),(253,336),(245,303)],
     [("Âmbar",277,300),("Alvor",343,299),("Várzea",294,357),("Doural",367,347),("Serra",297,410),("Safra",349,403),("Cabo Sul",306,465)]),
    ("Altávia", 5, "#79d0d0", (458, 49),
     [(429,111),(449,99),(470,99),(468,72),(493,64),(511,80),(520,110),(555,95),(577,106),(595,96),(629,102),(657,119),(651,145),(666,158),(645,189),(606,190),(588,209),(566,195),(541,203),(517,185),(498,194),(477,175),(438,171),(419,145)],
     [("Fjord",488,91),("Bruma",454,142),("Argos",513,153),("Hansa",565,123),("Prata",559,183),("Vidra",613,130),("Aurora",624,175)]),
    ("Sulara", 3, "#e4957b", (499, 477),
     [(441,260),(467,234),(509,230),(536,239),(569,223),(592,235),(627,231),(634,254),(669,270),(652,282),(632,289),(614,306),(631,329),(612,349),(599,372),(574,390),(567,418),(544,444),(521,447),(502,416),(508,391),(483,360),(488,337),(461,334),(437,312),(425,283)],
     [("Solara",463,274),("Orla",524,266),("Cobalto",588,258),("Duna",533,320),("Savana",586,323),("Ânfora",545,375),("Porto Sul",542,422)]),
    ("Levante", 7, "#b0adf5", (851, 58),
     [(681,120),(722,105),(750,110),(785,85),(815,105),(852,97),(873,81),(898,91),(934,81),(955,103),(989,98),(1026,111),(1045,128),(1013,141),(1003,164),(974,169),(953,190),(953,220),(932,230),(923,262),(887,263),(873,290),(842,278),(831,246),(795,250),(781,226),(741,218),(755,195),(723,180),(697,174),(668,156)],
     [("Cáspia",717,144),("Ferro",788,132),("Norvik",885,122),("Jade",974,132),("Terra Alta",800,212),("Safira",872,205),("Lótus",920,235)]),
    ("Pelágia", 2, "#72aafa", (978, 484),
     [(748,363),(774,342),(805,345),(820,324),(849,330),(860,313),(883,326),(912,323),(934,344),(969,347),(991,364),(972,384),(956,389),(942,421),(955,457),(923,474),(891,464),(872,479),(850,468),(825,440),(797,443),(768,423),(779,405),(746,393)],
     [("Coral",777,373),("Nácar",828,356),("Tifão",885,348),("Maré",950,362),("Costa",814,420),("Índigo",875,401),("Austral",911,448)]),
]
ROUTES = [(3,15),(6,7),(8,21),(16,21),(18,22),(20,28),(23,28),(24,32),(32,35),(34,37),(11,35)]

def dot(point, normal):
    return point[0] * normal[0] + point[1] * normal[1]

def bisector(origin, target):
    normal = (target[0] - origin[0], target[1] - origin[1])
    return normal, (dot(target, target) - dot(origin, origin)) / 2

def clip(polygon, normal, limit):
    result = []
    for a, b in zip(polygon[-1:] + polygon[:-1], polygon):
        da, db = dot(a, normal) - limit, dot(b, normal) - limit
        if (da > 0) != (db > 0):
            factor = da / (da-db)
            result.append(tuple(x + (y-x)*factor for x, y in zip(a, b)))
        if db <= 0:
            result.append(b)
    return result

def main():
    board = {"size": [1080,540], "territories": [], "regions": [], "routes": ROUTES}
    for region, (name, bonus, color, mark, coast, sites) in enumerate(REGIONS):
        board["regions"].append(dict(name=name, bonus=bonus, color=color, mark=mark, coast=coast))
        for i, (label, x, y) in enumerate(sites):
            polygon = coast
            others = [(j, bisector((x,y),(a,b))) for j, (_,a,b) in enumerate(sites) if j != i]
            for _, (normal, limit) in others:
                polygon = clip(polygon, normal, limit)
            index = len(board["territories"])
            neighbors = []
            for j, (normal, limit) in others:
                on_line = sum(abs(dot(point, normal)-limit) < 0.001 for point in polygon)
                if on_line >= 2:
                    neighbors.append(region*7+j)
            neighbors.extend(b if a == index else a for a,b in ROUTES if index in (a,b))
            board["territories"].append(dict(id=index, name=label, region=region, center=[x,y],
                polygon=[[round(a,2),round(b,2)] for a,b in polygon], adjacent=sorted(neighbors)))
    out = Path(__file__).resolve().parents[1] / "board" / "atlas.json"
    out.write_text(json.dumps(board, ensure_ascii=False, indent=2) + "\n")

if __name__ == "__main__":
    main()
