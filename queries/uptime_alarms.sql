-- Uptime Ratio Alarms Query
-- Detects uptime ratio below acceptable threshold
-- Alarm condition: uptime_ratio < 0.80
-- Database: manufacturing_db
-- Table: sensor_data

SELECT 
    timestamp,
    batch_id,
    machine_id,
    uptime_ratio
FROM manufacturing_db.sensor_data
WHERE uptime_ratio < 0.80
ORDER BY timestamp;