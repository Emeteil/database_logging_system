-- объединение таблиц: вывести список логов с именами соответствующих сервисов и хостнеймами серверов

SELECT
    l.id            AS log_id,
    l.timestamp,
    l.level,
    l.message,
    s.name          AS service_name,
    srv.hostname    AS server_hostname,
    srv.ip_address  AS server_ip,
    si.port         AS instance_port
FROM logs l
    JOIN service_instances si ON si.id = l.instance_id
    JOIN services s          ON s.id  = si.service_id
    JOIN servers srv         ON srv.id = si.server_id
ORDER BY l.timestamp DESC;
