-- простая выборка: получить все записи логов, отсортированные по времени создания (сначала самые новые)

SELECT
    id,
    instance_id,
    timestamp,
    level,
    message,
    trace_id,
    span_id
FROM logs
ORDER BY timestamp DESC;
