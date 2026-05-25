-- фильтрация по условию: выбрать все записи логов уровня warn или error для выявления потенциальных сбоев

SELECT
    id,
    instance_id,
    timestamp,
    level,
    message
FROM logs
WHERE level IN ('WARN', 'ERROR')
ORDER BY timestamp DESC;
