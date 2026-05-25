-- агрегация: подсчитать общее количество лог-сообщений для каждого уровня важности (info, debug, error и др.)

SELECT
    level,
    COUNT(*) AS total_count
FROM logs
GROUP BY level
ORDER BY total_count DESC;
