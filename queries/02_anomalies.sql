SELECT timestamp, machine_id, batch_id, temperature
FROM sensor_data
WHERE temperature > 100 OR temperature < 60
ORDER BY timestamp DESC;