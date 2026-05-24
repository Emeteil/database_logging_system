-- вывод всех пользовательских таблиц в схеме public
SELECT 
    table_name AS "Название таблицы", 
    table_type AS "Тип"
FROM information_schema.tables 
WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
ORDER BY table_name;

-- вывод всех индексов в схеме public
SELECT 
    tablename AS "Таблица", 
    indexname AS "Название индекса", 
    indexdef AS "Определение индекса"
FROM pg_indexes 
WHERE schemaname = 'public'
ORDER BY tablename, indexname;

-- вывод всех функций и хранимых процедур
SELECT 
    routine_name AS "Название функции", 
    routine_type AS "Тип объекта", 
    data_type AS "Тип возвращаемого значения"
FROM information_schema.routines
WHERE routine_schema = 'public'
ORDER BY routine_name;

-- вывод всех триггеров
SELECT 
    trigger_name AS "Название триггера", 
    event_manipulation AS "Событие (INSERT/UPDATE...)", 
    event_object_table AS "Таблица", 
    action_statement AS "Вызываемое действие",
    action_timing AS "Когда срабатывает (BEFORE/AFTER)"
FROM information_schema.triggers
WHERE trigger_schema = 'public'
ORDER BY event_object_table, trigger_name;

-- вывод созданных кастомных ролей (пользователей) СУБД
SELECT 
    rolname AS "Имя роли", 
    rolcanlogin AS "Может входить (Login)", 
    rolsuper AS "Суперпользователь"
FROM pg_roles 
WHERE rolname IN ('log_admin', 'log_writer', 'log_reader', 'postgres')
ORDER BY rolname;



-- добавляем пользователя-администратора (необходим для авто-назначения алертов)
INSERT INTO users (username, email, role) 
VALUES ('system_admin_ivan', 'ivan@logging.local', 'administrator')
ON CONFLICT (username) DO NOTHING;

-- запись обычного информационного лога (INFO) с метаданными (JSONB)
SELECT register_log(
    'payment-service', -- p_service_name
    'srv-pay-prod-01', -- p_hostname
    8081, -- p_port
    'INFO', -- p_level
    'Транзакция успешно обработана. Сумма: 1500 руб.', -- p_message
    '{"transaction_id": "tx_99218", "user_id": "452", "gateway": "yookassa"}'::jsonb -- p_metadata
) AS "ID созданного лога (INFO)";

-- запись ошибки (ERROR). Должен сработать триггер trigger_auto_alert и создать Алерт!
SELECT register_log(
    'auth-service', 
    'srv-auth-prod-02', 
    8082, 
    'ERROR', 
    'Не удалось подключиться к Redis. Таймаут операции.',
    '{"redis_host": "192.168.1.50", "attempt": "3"}'::jsonb
) AS "ID созданного лога (ERROR)";

-- запись критического сбоя (FATAL). Должен создаться критический Алерт высокой степени опасности!
SELECT register_log(
    'api-gateway', 
    'srv-gw-prod-01', 
    8080, 
    'FATAL', 
    'Out Of Memory: JVM завершила работу по превышению лимита RAM.',
    '{"max_heap_mb": "4096", "used_heap_mb": "4095"}'::jsonb
) AS "ID созданного лога (FATAL)";

-- вывод всех логов со связкой сервисов, серверов и портов
SELECT 
    l.id AS "ID лога",
    l.timestamp AS "Время",
    s.name AS "Сервис",
    srv.hostname AS "Хост",
    srv.environment AS "Окружение",
    si.port AS "Порт",
    l.level AS "Уровень",
    l.message AS "Сообщение"
FROM logs l
JOIN service_instances si ON l.instance_id = si.id
JOIN services s ON si.service_id = s.id
JOIN servers srv ON si.server_id = srv.id
ORDER BY l.timestamp DESC;



-- проверка работы триггера алертов (вывод созданных предупреждений и назначенных админов)
SELECT 
    a.id AS "ID Алерта",
    a.name AS "Инцидент",
    a.severity AS "Критичность",
    l.level AS "Уровень лога",
    l.message AS "Исходное сообщение сбоя",
    u.username AS "Назначен на администратора",
    a.created_at AS "Создан в"
FROM alerts a
JOIN logs l ON a.log_id = l.id
LEFT JOIN users u ON a.assigned_to = u.id
ORDER BY a.created_at DESC;

-- поиск логов по метаданным (вывод логов с тегом gateway = yookassa (из test.sql) или http_method = GET (из data.sql))
SELECT 
    l.id AS "ID лога",
    l.level AS "Уровень",
    l.message AS "Сообщение",
    lm.key AS "Тег",
    lm.value AS "Значение тега"
FROM logs l
JOIN log_metadata lm ON l.id = lm.log_id
WHERE (lm.key = 'gateway' AND lm.value = 'yookassa')
   OR (lm.key = 'http_method' AND lm.value = 'GET')
ORDER BY l.id;