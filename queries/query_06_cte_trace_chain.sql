-- использование обобщенных табличных выражений (cte): восстановить полную цепочку вызовов в рамках распределенного трейсинга по конкретному trace_id

WITH trace_chain AS (
    SELECT
        l.id        AS log_id,
        l.timestamp,
        l.level,
        l.message,
        l.span_id,
        s.name      AS service_name,
        srv.hostname AS server_hostname
    FROM logs l
        JOIN service_instances si ON si.id = l.instance_id
        JOIN services s          ON s.id  = si.service_id
        JOIN servers srv         ON srv.id = si.server_id
    WHERE l.trace_id = 'a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11'
)
SELECT
    log_id,
    timestamp,
    level,
    message,
    span_id,
    service_name,
    server_hostname
FROM trace_chain
ORDER BY timestamp ASC;
