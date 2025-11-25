-- Cycle Time Alarms Query
-- Detects actual cycle time outside acceptable range
-- Alarm conditions: actual_cycle_time_sec > 18 or actual_cycle_time_sec < 10
-- Database: manufacturing_db
-- Table: sensor_data

SELECT 
    timestamp,
    batch_id,
    machine_id,
    actual_cycle_time_sec
FROM manufacturing_db.sensor_data
WHERE actual_cycle_time_sec > 18 OR actual_cycle_time_sec < 10
ORDER BY timestamp;