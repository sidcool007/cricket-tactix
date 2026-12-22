#!/usr/bin/env python3
"""Generate FICTIONAL sample squads for ten major cricket nations.

Country names are used as plain labels; every player, rating and name here is
invented. No logos, kits or governing-body marks. Output is deterministic.
Usage: python3 tools/gen_sample_data.py > data/teams/nations_v2.json
"""
import json
import random
import sys

NATIONS = {
    "IND": ("India", ["Aarav", "Vihaan", "Kabir", "Rohan", "Ishaan", "Dev", "Nikhil", "Tanmay", "Arnav", "Yash"],
            ["Verma", "Bhandari", "Kothari", "Rastogi", "Nambiar", "Sarkar", "Talwar", "Joshipura", "Menon", "Chauhan"]),
    "AUS": ("Australia", ["Jack", "Lachlan", "Mitch", "Hayden", "Cooper", "Riley", "Callum", "Brodie", "Flynn", "Declan"],
            ["Harlow", "Pemberton", "Gallagher", "Whitlock", "Treadwell", "Mackie", "Fairbairn", "Corbett", "Dunmore", "Ashby"]),
    "ENG": ("England", ["Oliver", "Harry", "Callan", "Jacob", "Freddie", "Toby", "Rory", "Elliot", "Sam", "Josh"],
            ["Thornbury", "Aldridge", "Prewett", "Hallam", "Westcott", "Marlowe", "Ingram", "Fenwick", "Garside", "Lockyer"]),
    "PAK": ("Pakistan", ["Hamza", "Zaid", "Faisal", "Imran", "Adnan", "Rayyan", "Saad", "Taimur", "Bilal", "Danish"],
            ["Qureshi", "Baloch", "Lashari", "Mirani", "Tareen", "Gondal", "Khakwani", "Chishti", "Warraich", "Sethi"]),
    "RSA": ("South Africa", ["Pieter", "Jaco", "Kagiso", "Ruan", "Thabo", "Dewald", "Siya", "Wian", "Lungi", "Reeza"],
            ["Van Rooyen", "Mokoena", "Steenkamp", "Ndlovu", "Du Preez", "Hattingh", "Zulu", "Kriel", "Marais", "Sithole"]),
    "NZL": ("New Zealand", ["Finn", "Tane", "Hemi", "Blair", "Kieran", "Ross", "Wiremu", "Cam", "Ethan", "Nikau"],
            ["Tuhiwai", "Kendrick", "Rutene", "Ormond", "Pritchard", "Whaanga", "Linwood", "Haddon", "McAra", "Boyce"]),
    "WIN": ("West Indies", ["Kemar", "Jahmal", "Shamar", "Delroy", "Rovman", "Tevin", "Akeem", "Nkrumah", "Dwight", "Jerome"],
            ["Basdeo", "Cornwall", "Greaves", "Pinnock", "Lashley", "Redwood", "Marshalle", "Beckles", "Haynesworth", "Alleyne"]),
    "SRI": ("Sri Lanka", ["Kasun", "Nuwan", "Dilan", "Chamod", "Lahiru", "Sachith", "Pavan", "Ravindu", "Thisara", "Ashen"],
            ["Wijekoon", "Ranatunga", "Gunasekara", "Pathirana", "Jayalath", "Kodikara", "Samarakoon", "Dissanake", "Hettiarachi", "Weerasingh"]),
    "BAN": ("Bangladesh", ["Tanvir", "Rafiq", "Shakil", "Mehedi", "Nayeem", "Sabbir", "Anisul", "Farhan", "Jubayer", "Rakib"],
            ["Chowdhuri", "Sarwar", "Mollah", "Talukdar", "Bhuiyan", "Sikder", "Majumdar", "Hossenin", "Biswasi", "Kabiri"]),
    "AFG": ("Afghanistan", ["Rahmat", "Najib", "Samiullah", "Farid", "Karim", "Waheed", "Naveed", "Qais", "Hashmat", "Zahir"],
            ["Stanikzai", "Noorzai", "Safiullah", "Ahmadyar", "Barakzi", "Mangal", "Kharoti", "Wardak", "Popalzai", "Sahak"]),
}

# XI = first 11 in batting order, then bench.
ROLES = ["bat", "bat", "bat", "bat", "keeper", "allrounder", "allrounder",
         "pace", "pace", "pace", "spin",
         "bat", "allrounder", "pace", "spin", "pace"]


def clamp(v, lo=18, hi=95):
    return max(lo, min(hi, int(round(v))))


def make_player(rng, nation, idx, role, used):
    while True:
        first = rng.choice(NATIONS[nation][1])
        last = rng.choice(NATIONS[nation][2])
        if (first, last) not in used:
            used.add((first, last))
            break
    star = rng.random() < 0.2
    bump = 8 if star else 0
    bat_mean = {"bat": 68, "keeper": 62, "allrounder": 56, "pace": 28, "spin": 28}[role] + bump
    bowl_mean = {"bat": 0, "keeper": 0, "allrounder": 56, "pace": 66, "spin": 66}[role] + bump
    g = rng.gauss
    p = {
        "id": f"{nation.lower()}_{idx:02d}",
        "name": f"{first} {last}",
        "role": role,
        "keeper": role == "keeper",
        "form": 0,
        "fitness": clamp(g(90, 6), 60, 100),
        "batting": {
            "technique": clamp(g(bat_mean, 7)), "power": clamp(g(bat_mean, 9)),
            "timing": clamp(g(bat_mean, 7)), "placement": clamp(g(bat_mean, 8)),
            "running": clamp(g(58, 10)),
            "vs_pace": clamp(g(bat_mean, 8)), "vs_spin": clamp(g(bat_mean, 8)),
            "vs_short": clamp(g(bat_mean, 10)), "vs_yorker": clamp(g(bat_mean, 10)),
        },
        "mental": {
            "temperament": clamp(g(58 + bump / 2, 10)), "pressure_response": clamp(g(55 + bump / 2, 12)),
            "aggression": clamp(g(55 if role != "bat" else 60, 14)), "consistency": clamp(g(55 + bump / 2, 12)),
        },
        "fielding": {
            "catching": clamp(g(60, 10)), "throwing": clamp(g(58, 10)), "ground": clamp(g(58, 10)),
        },
    }
    if role == "keeper":
        p["fielding"]["catching"] = clamp(p["fielding"]["catching"] + 12)
    if role in ("pace", "spin", "allrounder"):
        style = "spin" if role == "spin" else "pace"
        if role == "allrounder":
            style = "spin" if rng.random() < 0.35 else "pace"
        main = clamp(g(bowl_mean, 7))
        variation = clamp(g(55, 12))
        acc = clamp(g(58, 9))
        if style == "pace":
            rep = ["good_length", "full"]
            if main > 50:
                rep.append("short")
            if variation > 48 and main > 55:
                rep.append("yorker")
            if main > 62:
                rep.append("bouncer")
            if variation > 42:
                rep.append("slower_ball")
            sub = rng.choice(["fast", "fast_medium", "medium"]) if role != "allrounder" else "medium"
            swing, seam = clamp(g(55, 14)), clamp(g(55, 14))
        else:
            sub = rng.choice(["off", "leg", "left_orthodox", "left_wrist"])
            rep = ["stock", "topspinner"]
            if sub in ("leg", "left_wrist"):
                rep.append("googly")
            if variation > 55:
                rep.append("flipper" if sub in ("leg", "left_wrist") else "arm_ball")
            if variation > 48:
                rep.append("slider")
            swing, seam = 0, 0
        p["bowling"] = {"style": style, "subtype": sub, "main": main, "swing": swing, "seam": seam,
                        "accuracy": acc, "control": clamp(g(58, 10)), "variation": variation,
                        "stamina": clamp(g(62, 12)), "repertoire": sorted(set(rep), key=rep.index)}
    else:
        p["bowling"] = {"style": "none", "repertoire": []}
    return p


def main():
    rng = random.Random(20261220)
    teams = []
    for code, (name, _, _) in NATIONS.items():
        used = set()
        players = [make_player(rng, code, i + 1, role, used) for i, role in enumerate(ROLES)]
        teams.append({"id": code.lower(), "name": name, "kind": "national",
                      "xi": [p["id"] for p in players[:11]], "players": players})
    out = {"schema_version": 2, "content_status": "FICTIONAL_PLAYERS_PLACEHOLDER", "teams": teams}
    json.dump(out, sys.stdout, indent=1)
    print()


if __name__ == "__main__":
    main()
