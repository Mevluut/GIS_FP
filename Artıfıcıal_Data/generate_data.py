import math
import random
import sys
from datetime import datetime, timedelta, timezone

random.seed(352)
TZ = timezone(timedelta(hours=3))
START, END = datetime(2026, 1, 5, tzinfo=TZ), datetime(2026, 6, 26, tzinfo=TZ)
OUT = sys.argv[1] if len(sys.argv) > 1 else "03_seed_data.sql"

ts = lambda d: d.strftime("'%Y-%m-%d %H:%M:%S+03'")
q = lambda s: "'" + s.replace("'", "''") + "'"
pt = lambda x, y: f"ST_SetSRID(ST_MakePoint({x:.5f},{y:.5f}),4326)"
env = lambda b: f"ST_MakeEnvelope({b[0]},{b[1]},{b[2]},{b[3]},4326)"
nul = lambda v: "NULL" if v is None else str(v)
dist_km = lambda a, b: math.hypot((a[0] - b[0]) * 86.8, (a[1] - b[1]) * 111.2)


def rand_time(a, b):
    return a + timedelta(seconds=random.uniform(0, (b - a).total_seconds()))


def rand_in(box, m=0.12):
    w, h = box[2] - box[0], box[3] - box[1]
    return (random.uniform(box[0] + m * w, box[2] - m * w), random.uniform(box[1] + m * h, box[3] - m * h))



STAFF = [("Murat Kaya", "commander"), ("Elif Yildiz", "analyst"), ("Burak Aydin", "analyst"),
         ("Selin Arslan", "analyst"), ("Emre Celik", "field_team"), ("Zeynep Koc", "field_team"),
         ("Ali Dogan", "field_team"), ("Hatice Polat", "field_team"), ("Kemal Ozturk", "auditor"),
         ("Derya Sahin", "auditor"), ("Can Erdem", "admin"), ("Gul Aksoy", "admin")]
role_ids = lambda r: [i + 1 for i, s in enumerate(STAFF) if s[1] == r]

ZONES = [  
    ("Launch Pad A", "launch_pad", (33.12, 38.620, 33.16, 38.650), ["noise", "dust", "soil", "noise"]),
    ("Static Test Area", "static_test", (33.17, 38.620, 33.20, 38.645), ["noise", "dust", "soil", "dust"]),
    ("Launch Pad B", "launch_pad", (33.21, 38.620, 33.25, 38.645), ["noise", "dust", "soil", "noise"]),
    ("Safety Corridor", "safety_corridor", (33.12, 38.660, 33.20, 38.680), ["noise", "dust", "soil", "water"]),
    ("Impact Area", "impact", (33.20, 38.660, 33.26, 38.700), ["noise", "dust", "soil", "soil"]),
    ("Wetland", "wetland", (33.12, 38.685, 33.17, 38.700), ["water", "water", "soil", "dust"]),
]
PARAM = {"noise": ("impulse_noise", "dB(A)"), "dust": ("PM10", "ug/m3"),
         "soil": ("soil_perchlorate", "ug/kg"), "water": ("water_perchlorate", "ug/L")}
THRESHOLD = {"impulse_noise": 100, "PM10": 50, "soil_perchlorate": 100, "water_perchlorate": 15}

SPECIES = {  
    "steppe": [("Great Bustard", "VU"), ("Steppe Eagle", "EN"), ("Saker Falcon", "EN"), ("Lesser Kestrel", "LC"),
               ("Pallid Harrier", "NT"), ("European Roller", "LC"), ("Red Fox", "LC")],
    "wetland": [("Dalmatian Pelican", "NT"), ("White-headed Duck", "EN"), ("Ferruginous Duck", "NT"),
                ("Greater Flamingo", "LC"), ("Common Crane", "LC")],
}

stations = []  
for zi, (_, _, box, sensors) in enumerate(ZONES, 1):
    for s in sensors:
        x, y = rand_in(box)
        stations.append((len(stations) + 1, zi, s, x, y))

plan = {"launch_pad": ("test_firing", 12), "static_test": ("static_engine_test", 8),
        "impact": ("debris_recovery", 8)}
dur_h = {"test_firing": (1, 3), "static_engine_test": (2, 5), "debris_recovery": (6, 9)}
activities = []  
for zi, (_, ztype, _, _) in enumerate(ZONES, 1):
    if ztype in plan:
        atype, n = plan[ztype]
        for _ in range(n):
            d = rand_time(START, END).replace(hour=random.randint(8, 15), minute=random.choice([0, 15, 30, 45]), second=0)
            activities.append((zi, atype, d, d + timedelta(hours=random.uniform(*dur_h[atype]))))
activities.sort(key=lambda a: a[2])

measurements = [] 


def add(st, act, t, value):
    p, u = PARAM[st[2]]
    measurements.append((st[0], act, t, p, round(max(value, 0), 1), u))

for ai, (zi, atype, a0, a1) in enumerate(activities, 1):
    src = (sum(ZONES[zi - 1][2][0::2]) / 2, sum(ZONES[zi - 1][2][1::2]) / 2)
    near = sorted(((dist_km(src, (s[3], s[4])), s) for s in stations), key=lambda t: t[0])
    if atype in ("test_firing", "static_engine_test"):
        level = 117 if atype == "test_firing" else 111
        air = [(d, s) for d, s in near if s[2] in ("noise", "dust") and d < 6][:7]
        for d, s in air:
            if s[2] == "noise":
                add(s, ai, rand_time(a0, a1), level - 20 * math.log10(max(d, 0.3) / 0.3) + random.gauss(0, 3))
            else:
                add(s, ai, rand_time(a0, a1), 22 + 45 / (1 + d) * random.uniform(0.3, 1.6))
        ground = [(d, s) for d, s in near if s[2] in ("soil", "water") and d < 8][:3]
    else:
        ground = [(d, s) for d, s in near if s[2] == "soil" and d < 8][:3]
    for d, s in ground:
        t = a1 + timedelta(hours=random.uniform(2, 30)) if atype != "debris_recovery" else rand_time(a0, a1)
        if s[2] == "soil":
            add(s, ai, t, 25 + 150 / (1 + d) * random.uniform(0.2, 1.5))
        else:
            add(s, ai, t, 2 + 45 / (1 + d) * random.uniform(0.2, 1.7))

BASE = {"noise": (38, 56), "dust": (8, 36), "soil": (4, 45), "water": (0.4, 6)}
for _ in range(120):
    s = random.choice(stations)
    add(s, None, rand_time(START, END), random.uniform(*BASE[s[2]]))
measurements.sort(key=lambda m: m[2])

incidents = [] 
candidates = [i for i, a in enumerate(activities, 1) if a[1] != "debris_recovery"]
for ai in random.sample(candidates, 24):
    zi, _, a0, a1 = activities[ai - 1]
    kind = "fire" if len(incidents) % 3 == 0 else "debris_fall"
    box = ZONES[4][2] if (kind == "debris_fall" and random.random() < 0.7) else \
        ZONES[3][2] if kind == "debris_fall" else ZONES[random.choice([0, 1, 2, 4])][2]
    x, y = rand_in(box)
    geom = env((round(x - 0.0015, 5), round(y - 0.001, 5), round(x + 0.0015, 5), round(y + 0.001, 5))) if kind == "fire" \
        else pt(x, y)
    incidents.append((ai, kind, rand_time(a0, a1), geom))
incidents.sort(key=lambda i: i[2])

PATHS = [(["open"], 14), (["open", "under_review"], 16), (["open", "under_review", "action_taken"], 16),
         (["open", "under_review", "action_taken", "closed"], 30), (["open", "under_review", "closed"], 14),
         (["open", "under_review", "action_taken", "under_review", "action_taken", "closed"], 10)]
VALID = {("open", "under_review"), ("under_review", "action_taken"), ("under_review", "closed"),
         ("action_taken", "closed"), ("action_taken", "under_review")}

alerts = [] 
analysts = role_ids("analyst")
sources = [("m", i, m[2] + timedelta(minutes=random.randint(2, 30))) for i, m in enumerate(measurements, 1)
           if m[4] > THRESHOLD[m[3]] and random.random() < 0.5]
sources += [("i", i, inc[2] + timedelta(minutes=random.randint(5, 60))) for i, inc in enumerate(incidents, 1)
            if inc[1] == "fire" or random.random() < 0.6]
for kind, sid, created in sorted(sources, key=lambda s: s[2]):
    path = random.choices([p for p, _ in PATHS], [w for _, w in PATHS])[0]
    times, t = [created], created
    for _ in path[1:]:
        t += timedelta(hours=random.uniform(1, 48))
        times.append(t)
    assert all(pair in VALID for pair in zip(path, path[1:]))
    alerts.append((sid if kind == "m" else None, sid if kind == "i" else None,
                   random.choice(analysts), created, path, times))

observations = []
for _ in range(60):
    zi = random.choices(range(1, 7), [2, 2, 2, 3, 3, 6])[0]
    sp, cat = random.choice(SPECIES["wetland" if ZONES[zi - 1][1] == "wetland" else "steppe"])
    x, y = rand_in(ZONES[zi - 1][2])
    observations.append((zi, random.choice(role_ids("field_team")), sp, cat, rand_time(START, END).date(), pt(x, y)))
observations.sort(key=lambda o: o[4])

out = ["-- Synthetic seed data (generated by generate_data.py, seed 352). Run after 01 and 02.",
       "-- All data are artificial; thresholds are illustrative, not regulatory values.",
       "SET search_path TO kizilbayir, public;", "BEGIN;",
       "TRUNCATE alert_history, alert, incident, species_observation, measurement, station, activity, zone, staff"
       " RESTART IDENTITY CASCADE;",
       "ALTER TABLE alert DISABLE TRIGGER USER;  -- history rows are inserted explicitly below"]


def insert(table, cols, rows):
    out.append(f"INSERT INTO {table} ({cols}) VALUES\n" + ",\n".join("  (" + ", ".join(r) + ")" for r in rows) + ";")


insert("staff", "staff_id, full_name, role", [(str(i), q(n), q(r)) for i, (n, r) in enumerate(STAFF, 1)])
insert("zone", "zone_id, name, zone_type, geom", [(str(i), q(n), q(t), env(b)) for i, (n, t, b, _) in enumerate(ZONES, 1)])
insert("station", "station_id, zone_id, sensor_type, geom", [(str(i), str(z), q(s), pt(x, y)) for i, z, s, x, y in stations])
insert("activity", "activity_id, zone_id, activity_type, start_time, end_time",
       [(str(i), str(z), q(t), ts(a), ts(b)) for i, (z, t, a, b) in enumerate(activities, 1)])
insert("measurement", "measurement_id, station_id, activity_id, measured_at, parameter, value, unit",
       [(str(i), str(s), nul(a), ts(t), q(p), str(v), q(u)) for i, (s, a, t, p, v, u) in enumerate(measurements, 1)])
insert("species_observation", "obs_id, zone_id, staff_id, species, iucn_status, observed_on, geom",
       [(str(i), str(z), str(s), q(sp), q(c), f"'{d}'", g) for i, (z, s, sp, c, d, g) in enumerate(observations, 1)])
insert("incident", "incident_id, activity_id, incident_type, occurred_at, geom",
       [(str(i), str(a), q(k), ts(t), g) for i, (a, k, t, g) in enumerate(incidents, 1)])
insert("alert", "alert_id, measurement_id, incident_id, staff_id, status, created_at",
       [(str(i), nul(m), nul(inc), str(s), q(p[-1]), ts(c)) for i, (m, inc, s, c, p, _) in enumerate(alerts, 1)])
history = [(str(len(h) + 1), str(i), str(s), "NULL" if k == 0 else q(p[k - 1]), q(p[k]), ts(tm[k]))
           for h in [[]] for i, (_, _, s, _, p, tm) in enumerate(alerts, 1) for k in range(len(p))]
history = [(str(n), *r[1:]) for n, r in enumerate(history, 1)]
insert("alert_history", "history_id, alert_id, changed_by, old_status, new_status, changed_at", history)
out.append("ALTER TABLE alert ENABLE TRIGGER USER;")
for t, c in [("staff", "staff_id"), ("zone", "zone_id"), ("station", "station_id"), ("activity", "activity_id"),
             ("measurement", "measurement_id"), ("species_observation", "obs_id"), ("incident", "incident_id"),
             ("alert", "alert_id"), ("alert_history", "history_id")]:
    out.append(f"SELECT setval(pg_get_serial_sequence('{t}', '{c}'), (SELECT MAX({c}) FROM {t}));")
out.append("COMMIT;")

with open(OUT, "w", encoding="utf-8") as f:
    f.write("\n".join(out) + "\n")

counts = {"staff": len(STAFF), "zone": len(ZONES), "station": len(stations), "activity": len(activities),
          "measurement": len(measurements), "species_observation": len(observations), "incident": len(incidents),
          "alert": len(alerts), "alert_history": len(history)}
print(counts, "TOTAL", sum(counts.values()))
