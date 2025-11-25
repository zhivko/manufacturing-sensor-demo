-- Temperature Alarms Query
-- Detects temperature readings outside acceptable range
-- Alarm conditions: temperature > 100 or temperature < 50
-- Database: manufacturing_db
-- Table: sensor_data

SELECT 
    timestamp,
    batch_id,
    machine_id,
    temperature
FROM manufacturing_db.sensor_data
WHERE temperature > 100 OR temperature < 50
ORDER BY timestamp;