CREATE SCHEMA IF NOT EXISTS iceberg.sample_test;
CREATE TABLE IF NOT EXISTS iceberg.sample_test.campaigns (campaign_id integer, name varchar, advertiser varchar, budget_usd decimal(12,2), start_date date) WITH (format='PARQUET');
CREATE TABLE IF NOT EXISTS iceberg.sample_test.impressions (impression_id bigint, campaign_id integer, ts timestamp(6), device varchar, country varchar, cost_usd decimal(10,6)) WITH (format='PARQUET', partitioning=ARRAY['day(ts)']);
CREATE TABLE IF NOT EXISTS iceberg.sample_test.clicks (click_id bigint, impression_id bigint, ts timestamp(6)) WITH (format='PARQUET');
INSERT INTO iceberg.sample_test.campaigns VALUES (1,'Summer Sale','Acme',50000.00,DATE '2026-06-01'),(2,'Back to School','Globex',30000.00,DATE '2026-08-01'),(3,'Holiday Push','Initech',80000.00,DATE '2026-11-15');
INSERT INTO iceberg.sample_test.impressions VALUES (101,1,TIMESTAMP '2026-11-20 10:00:00','ctv','US',0.012),(102,1,TIMESTAMP '2026-11-20 10:05:00','mobile','IN',0.004),(103,2,TIMESTAMP '2026-11-20 11:00:00','desktop','US',0.008),(104,3,TIMESTAMP '2026-11-21 09:30:00','ctv','UK',0.015),(105,3,TIMESTAMP '2026-11-21 09:45:00','mobile','US',0.006),(106,2,TIMESTAMP '2026-11-21 12:00:00','ctv','IN',0.010);
INSERT INTO iceberg.sample_test.clicks VALUES (9001,101,TIMESTAMP '2026-11-20 10:00:07'),(9002,104,TIMESTAMP '2026-11-21 09:30:12'),(9003,106,TIMESTAMP '2026-11-21 12:00:03');
