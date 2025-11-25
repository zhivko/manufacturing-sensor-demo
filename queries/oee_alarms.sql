-- OEE Alarms Query
-- Detects Overall Equipment Effectiveness below acceptable threshold
-- Alarm condition: oee < 0.70
-- Database: manufacturing_db
-- Table: sensor_data

SELECT 
    timestamp,
    batch_id,
    machine_id,
    oee
FROM manufacturing_db.sensor_data
WHERE oee < 0.70
ORDER BY timestamp;