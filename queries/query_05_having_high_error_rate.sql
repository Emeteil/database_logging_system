-- группировка с условием having: получить список инстансов сервисов, у которых количество ошибок (уровней error и fatal) больше 5

SELECT
    si.id           AS instance_id,
    s.name          AS service_name,
    srv.hostname    AS server_hostname,
    si.port,
    COUNT(*)        AS error_count
FROM logs l
    JOIN service_instances si ON si.id = l.instance_id
    JOIN services s          ON s.id  = si.service_id
    JOIN servers srv         ON srv.id = si.server_id
WHERE l.level IN ('ERROR', 'FATAL')
GROUP BY si.id, s.name, srv.hostname, si.port
HAVING COUNT(*) > 5
ORDER BY error_count DESC;
