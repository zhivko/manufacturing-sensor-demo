-- Quality Alarms Query
-- Detects quality issues based on good parts count
-- Alarm condition: good_parts < 90
-- Database: manufacturing_db
-- Table: sensor_data

SELECT 
    timestamp,
    batch_id,
    machine_id,
    good_parts,
    total_parts
FROM manufacturing_db.sensor_data
WHERE good_parts < 90
ORDER BY timestamp;