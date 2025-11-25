#!/usr/bin/env python3

"""
Manufacturing Sensor Data Generator + S3 Upload
Generates ~100k realistic rows and uploads partitioned to S3
Run: python data_generator.py
"""

import pandas as pd
import numpy as np
import boto3
from datetime import datetime, timedelta
import os
from pathlib import Path
from dotenv import load_dotenv

load_dotenv()

# ========================= CONFIG =========================
BUCKET_NAME = os.getenv("AWS_S3_BUCKET_NAME", "your-manufacturing-demo-bucket-2025")
LOCAL_DIR = Path("generated_data")
ROWS_PER_MACHINE = 50_000
MACHINES = ["M01", "M02", "M03", "M04"]
# =========================================================

np.random.seed(42)
s3 = boto3.client('s3')
LOCAL_DIR.mkdir(exist_ok=True)

data = []
start_time = datetime(2025, 10, 1, 0, 0, 0)

for machine in MACHINES:
    for i in range(ROWS_PER_MACHINE):
        ts = start_time + timedelta(minutes=i % (24*60)) + timedelta(days=i // (24*60))
        # Realistic base values + noise + occasional anomalies
        temp = np.clip(np.random.normal(78.0, 3.5) + np.sin(i/100)*5, 60, 120)   # °C
        pressure = np.random.normal(4.8, 0.4)                                   # bar
        uptime = np.random.uniform(0.85, 0.999)
        ideal_cycle_time = 12.0  # seconds
        actual_cycle_time = ideal_cycle_time / uptime * np.random.uniform(0.95, 1.15)
        
        # Inject some clear anomalies every ~5000 rows
        if i % 5000 < 5:
            temp = np.random.choice([130, 140, 35, 45])   # obvious outliers
        
        oee = uptime * np.random.uniform(0.92, 0.99) * np.random.uniform(0.90, 0.98)

        data.append({
            "timestamp": ts.strftime("%Y-%m-%d %H:%M:%S"),
            "year": ts.strftime("%Y"),
            "month": ts.strftime("%m"),
            "day": ts.strftime("%d"),
            "machine_id": machine,
            "batch_id": f"BATCH-{machine}-{ts.strftime('%Y%m%d')}-{i//1000:04d}",
            "temperature": round(temp, 2),
            "pressure": round(pressure, 3),
            "uptime_ratio": round(uptime, 4),
            "actual_cycle_time_sec": round(actual_cycle_time, 2),
            "good_parts": np.random.randint(95, 101),
            "total_parts": 100,
            "oee": round(oee, 4)
        })

df = pd.DataFrame(data)
print(f"Generated {len(df):,} rows")

# Save locally + upload partitioned
for (year, month, day, machine), group in df.groupby(['year', 'month', 'day', 'machine_id']):
    partition_path = f"sensor_data/year={year}/month={month}/day={day}/machine={machine}"
    local_file = LOCAL_DIR / f"{machine}_{year}{month}{day}.csv"

    group.drop(columns=['year', 'month', 'day', 'machine_id']).to_csv(local_file, index=False)
    
    s3_key = f"{partition_path}/data.csv"
    s3.upload_file(str(local_file), BUCKET_NAME, s3_key)
    print(f"Uploaded s3://{BUCKET_NAME}/{s3_key}")

print("\nAll data uploaded! Now go to AWS Glue → Crawlers → create crawler on s3://your-bucket/sensor_data/")
print("Then query in Athena – see queries/ folder")