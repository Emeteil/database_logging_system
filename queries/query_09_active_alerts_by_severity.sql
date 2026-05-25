-- сводный отчет по алертам: вывести список активных предупреждений (alerts) с именами операторов, назначенных на их разбор, и текстом критического лога

SELECT
    a.id            AS alert_id,
    a.name          AS alert_name,
    a.severity,
    a.created_at    AS alert_created_at,
    u.username      AS assigned_operator,
    l.level         AS log_level,
    l.message       AS log_message,
    s.name          AS service_name,
    srv.hostname    AS server_hostname
FROM alerts a
    JOIN logs l                ON l.id  = a.log_id
    JOIN service_instances si  ON si.id = l.instance_id
    JOIN services s            ON s.id  = si.service_id
    JOIN servers srv           ON srv.id = si.server_id
    LEFT JOIN users u          ON u.id  = a.assigned_to
ORDER BY
    CASE a.severity
        WHEN 'critical' THEN 1
        WHEN 'high'     THEN 2
        WHEN 'medium'   THEN 3
        WHEN 'low'      THEN 4
    END,
    a.created_at DESC;
