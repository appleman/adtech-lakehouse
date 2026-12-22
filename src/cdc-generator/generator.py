#!/usr/bin/env python3
"""AdTech CDC generator. Default: seed. --batch: incremental inserts + updates."""
import argparse, os, random
from datetime import datetime, timedelta, timezone
import psycopg2
from psycopg2.extras import execute_values

DEVICES = ["ctv", "mobile", "desktop", "tablet"]
COUNTRIES = ["US", "IN", "UK", "DE", "BR", "JP"]
OBJECTIVES = ["awareness", "traffic", "conversion"]
ADVERTISERS = ["Acme", "Globex", "Initech", "Umbrella", "Hooli", "Stark", "Wayne", "Wonka"]
UAS = ["Mozilla/5.0", "Roku/DVP", "AppleTV/tvOS", "Android/14", "Googlebot/2.1", "bingbot/2.0"]

def conn():
    return psycopg2.connect(host=os.getenv("PGHOST", "postgres"), dbname=os.getenv("PGDATABASE", "adtech"),
                            user=os.getenv("PGUSER", "adtech"), password=os.environ["PGPASSWORD"])

def gen_impressions(cur, n, campaign_ids, start, end):
    rows = []
    span = int((end - start).total_seconds())
    for _ in range(n):
        ua = random.choice(UAS)
        rows.append((random.choice(campaign_ids), start + timedelta(seconds=random.randint(0, span)),
                     random.choice(DEVICES), random.choice(COUNTRIES), ua,
                     "bot" in ua.lower(), random.randint(1000, 20000)))
    execute_values(cur, "INSERT INTO impressions (campaign_id, ts, device, country, user_agent, is_bot, cost_micros) VALUES %s RETURNING impression_id, ts", rows)
    return cur.fetchall()

def gen_clicks(cur, imps, rate):
    rows = [(i, t + timedelta(seconds=random.randint(1, 30))) for i, t in imps if random.random() < rate]
    if not rows: return []
    execute_values(cur, "INSERT INTO clicks (impression_id, ts) VALUES %s RETURNING click_id, ts", rows)
    return cur.fetchall()

def gen_conversions(cur, clicks, rate):
    rows = [(c, t + timedelta(minutes=random.randint(1, 120)), random.randint(5_000_000, 80_000_000))
            for c, t in clicks if random.random() < rate]
    if rows:
        execute_values(cur, "INSERT INTO conversions (click_id, ts, revenue_micros) VALUES %s", rows)
    return len(rows)

def seed(cur):
    cur.execute("SELECT count(*) FROM campaigns")
    if cur.fetchone()[0] > 0:
        print("already seeded; use --batch"); return
    camps = [(f"{random.choice(['Summer','Winter','Spring','Holiday','Launch','Brand'])} {i:02d}",
              random.choice(ADVERTISERS), random.choice(OBJECTIVES), random.randint(10, 500) * 1_000_000_000)
             for i in range(1, 51)]
    execute_values(cur, "INSERT INTO campaigns (name, advertiser, objective, budget_micros) VALUES %s RETURNING campaign_id", camps)
    ids = [r[0] for r in cur.fetchall()]
    now = datetime.now(timezone.utc)
    imps = gen_impressions(cur, 10000, ids, now - timedelta(days=7), now)
    clicks = gen_clicks(cur, imps, 0.08)
    n = gen_conversions(cur, clicks, 0.125)
    print(f"seeded 50 campaigns, 10000 impressions, {len(clicks)} clicks, {n} conversions")

def batch(cur, n):
    cur.execute("SELECT campaign_id FROM campaigns"); ids = [r[0] for r in cur.fetchall()]
    now = datetime.now(timezone.utc)
    imps = gen_impressions(cur, n, ids, now - timedelta(minutes=10), now)
    clicks = gen_clicks(cur, imps, 0.08)
    conv = gen_conversions(cur, clicks, 0.125)
    cur.execute("""UPDATE campaigns SET status = CASE WHEN status='active' THEN 'paused' ELSE 'active' END, updated_at = now()
                   WHERE campaign_id IN (SELECT campaign_id FROM campaigns ORDER BY random() LIMIT 3)""")
    print(f"batch: +{n} impressions, +{len(clicks)} clicks, +{conv} conversions, 3 campaign updates")

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--batch", action="store_true")
    ap.add_argument("--size", type=int, default=500)
    a = ap.parse_args()
    random.seed()
    c = conn()
    with c, c.cursor() as cur:
        batch(cur, a.size) if a.batch else seed(cur)
