-- сортировка и ограничение: вывести 5 самых последних критических инцидентов (уровня fatal), требующих внимания операторов

SELECT
    l.id        AS log_id,
    l.timestamp,
    l.level,
    l.message,
    s.name      AS service_name,
    srv.hostname AS server_hostname
FROM logs l
    JOIN service_instances si ON si.id = l.instance_id
    JOIN services s          ON s.id  = si.service_id
    JOIN servers srv         ON srv.id = si.server_id
WHERE l.level = 'FATAL'
ORDER BY l.timestamp DESC
LIMIT 5;
