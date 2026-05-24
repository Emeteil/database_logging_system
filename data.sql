-- скрипт наполнения бд тестовыми данными

-- добавление сервисов
INSERT INTO services (name, description, version) VALUES
('auth-service', 'сервис аутентификации пользователей', 'v1.2.0'),
('billing-api', 'сервис проведения платежей', 'v2.0.1'),
('api-gateway', 'входной шлюз для клиентов', 'v1.0.0'),
('notifier', 'сервис рассылки уведомлений', 'v0.9.5');

-- добавление серверов
INSERT INTO servers (hostname, ip_address, environment, status) VALUES
('srv-prod-web-01', '192.168.1.10', 'production', 'active'),
('srv-prod-db-01', '192.168.1.11', 'production', 'active'),
('srv-stage-web-01', '192.168.2.10', 'staging', 'active');

-- добавление запущенных инстансов сервисов
INSERT INTO service_instances (service_id, server_id, port, status) VALUES
(1, 1, 8081, 'running'), -- auth-service на srv-prod-web-01
(2, 1, 8082, 'running'), -- billing-api на srv-prod-web-01
(3, 1, 8080, 'running'), -- api-gateway на srv-prod-web-01
(4, 2, 8083, 'running'), -- notifier на srv-prod-db-01
(1, 3, 8081, 'running'); -- auth-service на srv-stage-web-01

-- добавление пользователей/операторов
INSERT INTO users (username, email, role) VALUES
('alex_admin', 'alex@company.com', 'administrator'),
('denis_dev', 'denis@company.com', 'developer'),
('sergey_viewer', 'sergey@company.com', 'viewer');

-- добавление записей логов (триггер автоматически сгенерирует алерты на ERROR и FATAL)
INSERT INTO logs (instance_id, level, message, trace_id, span_id) VALUES
(3, 'INFO', 'получен запрос GET /api/v1/auth', 'a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', 'b0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11'),
(1, 'INFO', 'проверка сессии для пользователя 1024', 'a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', 'b0eebc99-9c0b-4ef8-bb6d-6bb9bd380a12'),
(1, 'DEBUG', 'кэш сессий успешно обновлен', NULL, NULL),
(2, 'INFO', 'попытка списания 500 рублей с баланса', 'c0eebc99-9c0b-4ef8-bb6d-6bb9bd380a13', 'd0eebc99-9c0b-4ef8-bb6d-6bb9bd380a13'),
(2, 'ERROR', 'ошибка подключения к внешнему платежному шлюзу', 'c0eebc99-9c0b-4ef8-bb6d-6bb9bd380a13', 'd0eebc99-9c0b-4ef8-bb6d-6bb9bd380a14'),
(4, 'INFO', 'отправлено почтовое уведомление на email client@mail.com', NULL, NULL),
(3, 'WARN', 'время ответа авторизации превысило лимит 500мс', 'e0eebc99-9c0b-4ef8-bb6d-6bb9bd380a15', 'f0eebc99-9c0b-4ef8-bb6d-6bb9bd380a15'),
(2, 'FATAL', 'не удалось подключиться к базе данных транзакций', NULL, NULL),
(1, 'INFO', 'пользователь denis_dev успешно авторизован в системе', '10eebc99-9c0b-4ef8-bb6d-6bb9bd380a16', '20eebc99-9c0b-4ef8-bb6d-6bb9bd380a16'),
(5, 'DEBUG', 'запуск тестового инстанса на стейджинг сервере', NULL, NULL);

-- добавление тегов/метаданных для логов
INSERT INTO log_metadata (log_id, key, value) VALUES
(1, 'http_method', 'GET'),
(1, 'http_status', '200'),
(2, 'user_id', '1024'),
(4, 'amount', '500.00'),
(5, 'error_code', 'GATEWAY_TIMEOUT'),
(5, 'retry_count', '3'),
(7, 'latency_ms', '521'),
(8, 'db_host', '192.168.1.11'),
(9, 'user_id', '42'),
(9, 'auth_type', 'jwt');