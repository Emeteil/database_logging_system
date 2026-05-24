-- скрипт инициализации бд для системы сбора логов

-- таблица зарегистрированных сервисов
CREATE TABLE services (
    id SERIAL PRIMARY KEY, -- идентификатор сервиса
    name VARCHAR(255) UNIQUE NOT NULL, -- уникальное имя сервиса
    description TEXT, -- краткое описание сервиса
    version VARCHAR(50), -- текущая версия сервиса
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP -- дата добавления сервиса в систему
);

-- таблица серверов и хостов
CREATE TABLE servers (
    id SERIAL PRIMARY KEY, -- идентификатор сервера
    hostname VARCHAR(255) UNIQUE NOT NULL, -- уникальное сетевое имя хоста
    ip_address VARCHAR(45) UNIQUE NOT NULL, -- уникальный ip-адрес сервера
    environment VARCHAR(50) NOT NULL CHECK (environment IN ('production', 'staging', 'development')), -- тип окружения хоста
    status VARCHAR(50) NOT NULL CHECK (status IN ('active', 'inactive', 'maintenance')), -- статус доступности сервера
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP -- дата добавления сервера
);

-- таблица запущенных инстансов сервисов
CREATE TABLE service_instances (
    id SERIAL PRIMARY KEY, -- идентификатор запущенного инстанса
    service_id INT NOT NULL REFERENCES services(id) ON DELETE CASCADE, -- ссылка на родительский сервис
    server_id INT NOT NULL REFERENCES servers(id) ON DELETE CASCADE, -- ссылка на хост размещения
    port INT NOT NULL CHECK (port > 0 AND port < 65536), -- рабочий сетевой порт
    status VARCHAR(50) NOT NULL CHECK (status IN ('running', 'stopped', 'degraded')), -- статус работоспособности инстанса
    started_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, -- дата запуска инстанса
    CONSTRAINT uq_service_server_port UNIQUE (service_id, server_id, port) -- ограничение уникальности на связку сервис-хост-порт
);

-- таблица системных пользователей и операторов
CREATE TABLE users (
    id SERIAL PRIMARY KEY, -- идентификатор пользователя
    username VARCHAR(100) UNIQUE NOT NULL, -- уникальное имя пользователя
    email VARCHAR(255) UNIQUE NOT NULL, -- уникальная электронная почта
    role VARCHAR(50) NOT NULL CHECK (role IN ('administrator', 'developer', 'viewer')), -- роль в системе сбора логов
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP -- дата добавления пользователя
);

-- основная таблица записей логов
CREATE TABLE logs (
    id BIGSERIAL PRIMARY KEY, -- уникальный номер записи лога
    instance_id INT NOT NULL REFERENCES service_instances(id) ON DELETE CASCADE, -- ссылка на конкретный инстанс
    timestamp TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- точная дата и время записи лога
    level VARCHAR(10) NOT NULL CHECK (level IN ('TRACE', 'DEBUG', 'INFO', 'WARN', 'ERROR', 'FATAL')), -- уровень серьезности
    message TEXT NOT NULL, -- текстовое сообщение лога
    trace_id UUID, -- уникальный идентификатор сквозной транзакции
    span_id UUID -- идентификатор конкретной подзадачи
);

-- таблица метаданных и тегов к логам
CREATE TABLE log_metadata (
    id BIGSERIAL PRIMARY KEY, -- идентификатор метаданных
    log_id BIGINT NOT NULL REFERENCES logs(id) ON DELETE CASCADE, -- ссылка на лог-запись
    key VARCHAR(255) NOT NULL, -- ключ тега
    value TEXT NOT NULL -- значение тега
);

-- таблица активных предупреждений
CREATE TABLE alerts (
    id SERIAL PRIMARY KEY, -- идентификатор предупреждения
    name VARCHAR(255) NOT NULL, -- описание произошедшего инцидента
    log_id BIGINT NOT NULL REFERENCES logs(id) ON DELETE CASCADE, -- ссылка на сбойный лог
    assigned_to INT REFERENCES users(id) ON DELETE SET NULL, -- назначенный на решение администратор
    severity VARCHAR(50) NOT NULL CHECK (severity IN ('low', 'medium', 'high', 'critical')), -- критичность предупреждения
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP -- дата создания предупреждения
);

-- создание индексов для оптимизации производительности
CREATE INDEX idx_logs_timestamp ON logs(timestamp DESC); -- индекс по времени для быстрого вывода логов
CREATE INDEX idx_logs_level ON logs(level); -- индекс по уровню для поиска ошибок и предупреждений
CREATE INDEX idx_log_metadata_key_value ON log_metadata(key, value); -- индекс для поиска логов по тегам

-- функция регистрации новой записи лога
CREATE OR REPLACE FUNCTION register_log(
    p_service_name VARCHAR,
    p_hostname VARCHAR,
    p_port INT,
    p_level VARCHAR,
    p_message TEXT,
    p_metadata JSONB DEFAULT NULL
) RETURNS BIGINT AS $$
DECLARE
    v_service_id INT;
    v_server_id INT;
    v_instance_id INT;
    v_log_id BIGINT;
    v_key TEXT;
    v_value TEXT;
BEGIN
    -- поиск или создание сервиса
    SELECT id INTO v_service_id FROM services WHERE name = p_service_name;
    IF NOT FOUND THEN
        INSERT INTO services (name) VALUES (p_service_name) RETURNING id INTO v_service_id;
    END IF;

    -- поиск или создание сервера
    SELECT id INTO v_server_id FROM servers WHERE hostname = p_hostname;
    IF NOT FOUND THEN
        INSERT INTO servers (hostname, ip_address, environment, status)
        VALUES (p_hostname, '192.168.1.' || (10 + (SELECT COUNT(*) FROM servers)), 'production', 'active')
        RETURNING id INTO v_server_id;
    END IF;

    -- поиск или создание инстанса
    SELECT id INTO v_instance_id FROM service_instances
    WHERE service_id = v_service_id AND server_id = v_server_id AND port = p_port;
    IF NOT FOUND THEN
        INSERT INTO service_instances (service_id, server_id, port, status)
        VALUES (v_service_id, v_server_id, p_port, 'running')
        RETURNING id INTO v_instance_id;
    END IF;

    -- вставка записи лога
    INSERT INTO logs (instance_id, level, message)
    VALUES (v_instance_id, p_level, p_message)
    RETURNING id INTO v_log_id;

    -- парсинг и вставка метаданных из jsonb
    IF p_metadata IS NOT NULL THEN
        FOR v_key, v_value IN SELECT * FROM jsonb_each_text(p_metadata) LOOP
            INSERT INTO log_metadata (log_id, key, value)
            VALUES (v_log_id, v_key, v_value);
        END LOOP;
    END IF;

    RETURN v_log_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- функция триггера автоматического создания предупреждений
CREATE OR REPLACE FUNCTION trigger_auto_alert_func()
RETURNS TRIGGER AS $$
DECLARE
    v_alert_name VARCHAR(255);
    v_severity VARCHAR(50);
    v_admin_id INT;
BEGIN
    -- реакция только на критические уровни лога
    IF NEW.level IN ('ERROR', 'FATAL') THEN
        IF NEW.level = 'FATAL' THEN
            v_severity := 'critical';
            v_alert_name := 'критическая ошибка системы';
        ELSE
            v_severity := 'high';
            v_alert_name := 'высокая частота сбоев';
        END IF;

        -- автоматическое назначение свободного администратора
        SELECT id INTO v_admin_id FROM users WHERE role = 'administrator' LIMIT 1;

        -- добавление алерта
        INSERT INTO alerts (name, log_id, assigned_to, severity)
        VALUES (v_alert_name, NEW.id, v_admin_id, v_severity);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- создание триггера на вставку лога
CREATE TRIGGER trigger_auto_alert
AFTER INSERT ON logs
FOR EACH ROW
EXECUTE FUNCTION trigger_auto_alert_func();

-- создание ролей доступа
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'log_admin') THEN
        CREATE ROLE log_admin WITH LOGIN PASSWORD 'admin_password_123';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'log_writer') THEN
        CREATE ROLE log_writer WITH LOGIN PASSWORD 'writer_password_123';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'log_reader') THEN
        CREATE ROLE log_reader WITH LOGIN PASSWORD 'reader_password_123';
    END IF;
END
$$;

-- ограничение публичного доступа по умолчанию
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM public;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM public;

-- назначение прав роли администратора
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO log_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO log_admin;
GRANT ALL PRIVILEGES ON ALL FUNCTIONS IN SCHEMA public TO log_admin;

-- назначение прав роли чтения
GRANT SELECT ON ALL TABLES IN SCHEMA public TO log_reader;

-- назначение прав роли записи только на вызов функции
GRANT EXECUTE ON FUNCTION register_log(VARCHAR, VARCHAR, INT, VARCHAR, TEXT, JSONB) TO log_writer;