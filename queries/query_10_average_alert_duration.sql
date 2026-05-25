-- аналитика: рассчитать среднее время нахождения алертов в активном состоянии с момента их создания для каждого назначенного оператора

SELECT
    u.username                                                      AS operator,
    COUNT(a.id)                                                     AS total_alerts,
    ROUND(AVG(EXTRACT(EPOCH FROM (NOW() - a.created_at)) / 3600)::NUMERIC, 2)  AS avg_active_hours,
    MIN(a.created_at)                                               AS oldest_alert,
    MAX(a.created_at)                                               AS newest_alert
FROM alerts a
    JOIN users u ON u.id = a.assigned_to
GROUP BY u.username
ORDER BY avg_active_hours DESC;
