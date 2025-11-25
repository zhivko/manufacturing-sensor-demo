SELECT 
    day, machine_id,
    AVG(oee) AS avg_oee,
    AVG(temperature) AS avg_temp,
    AVG(pressure) AS avg_pressure
FROM sensor_data
GROUP BY day, machine_id
ORDER BY day DESC, machine_id
LIMIT 20;