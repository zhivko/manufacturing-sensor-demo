-- Pressure Alarms Query
-- Detects pressure readings outside acceptable range
-- Alarm conditions: pressure > 6.0 or pressure < 3.5
-- Database: manufacturing_db
-- Table: sensor_data

SELECT 
    timestamp,
    batch_id,
    machine_id,
    pressure
FROM manufacturing_db.sensor_data
WHERE pressure > 6.0 OR pressure < 3.5
ORDER BY timestamp;