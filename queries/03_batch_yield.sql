SELECT 
    batch_id,
    machine_id,
    COUNT(*) AS readings,
    AVG(temperature) AS avg_temp,
    SUM(good_parts)::FLOAT / SUM(total_parts) AS quality_rate
FROM sensor_data
GROUP BY batch_id, machine_id
HAVING COUNT(*) > 50
ORDER BY quality_rate ASC
LIMIT 15;