-- поиск логов по метаданным: получить список лог-записей, у которых в тегах (log_metadata) указан http-статус 500

SELECT
    l.id        AS log_id,
    l.timestamp,
    l.level,
    l.message,
    lm.key      AS meta_key,
    lm.value    AS meta_value
FROM logs l
    JOIN log_metadata lm ON lm.log_id = l.id
WHERE lm.key = 'http_status'
  AND lm.value = '500'
ORDER BY l.timestamp DESC;
