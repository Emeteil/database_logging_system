# Система сбора логов (Log Collection System)

Реляционная база данных для централизованного агрегирования и анализа системных логов от микросервисов.

---

## Быстрый запуск одной командой

Для автоматической проверки всех зависимостей, развертывания базы данных в Docker и вывода учетных данных пользователей, запустите следующую команду в вашем Bash-терминале:

```bash
curl -sSL https://raw.githubusercontent.com/Emeteil/database_logging_system/main/setup.sh | bash
```

*Если вы уже клонировали репозиторий локально, вы можете просто запустить скрипт из корня:*
```bash
chmod +x setup.sh && ./setup.sh
```

---

## Описание предметной области и структуры БД

Система сбора логов агрегирует записи от различных запущенных экземпляров программных сервисов. Она включает в себя **7 логически связанных таблиц**:

1. **`services`** - зарегистрированные программные компоненты (микросервисы).
2. **`servers`** - физические или виртуальные хосты, на которых размещаются приложения.
3. **`service_instances`** - запущенные на конкретных хостах и портах экземпляры сервисов (связующая таблица многие-ко-многим).
4. **`users`** - учетные записи операторов и администраторов системы сбора логов.
5. **`logs`** - основная высоконагруженная таблица с записями логов различных уровней (`INFO`, `WARN`, `ERROR`, `FATAL` и др.).
6. **`log_metadata`** - дополнительные теги к логам в формате ключ-значение (например, HTTP-статус, ID пользователя), разгружающие основную таблицу логов.
7. **`alerts`** - таблица активных инцидентов и предупреждений, связанных со сбойными логами. По мере решения алерты удаляются из таблицы.

### Инструменты визуализации схемы

Для визуализации схемы базы данных есть три отличных способа:

1. **GitHub / GitLab (Встроенный Mermaid)**:
   Вы уже видите интерактивную диаграмму ниже прямо в интерфейсе репозитория благодаря блокам `mermaid`.
2. **dbdiagram.io (Интерактивный веб-дизайн)**:
   В корне проекта создан файл [diagram.dbml](file:///c:/Users/Денис/Documents/Программирование/database_logging_system/diagram.dbml) на языке DBML. Скопируйте его содержимое и вставьте на сайт **[dbdiagram.io](https://dbdiagram.io)**, чтобы получить цветную ER-диаграмму высокой четкости с возможностью экспорта в PDF/PNG (отлично подойдет для отчета по заданию).
3. **Автогенерация в DBeaver / DataGrip**:
   После развертывания БД через `./setup.sh` подключитесь с помощью DBeaver. Откройте схему `public` и перейдите во вкладку **«ER-диаграмма»**. IDE автоматически построит идеальную схему на основе живых данных PostgreSQL.

### Графическая ER-диаграмма СУБД

![ER-диаграмма СУБД](assets/diagram.svg)

### ER-диаграмма связей и ограничений БД (Mermaid)

```mermaid
erDiagram
    services {
        int id PK "serial, primary key"
        varchar name UK "not null, unique"
        text description "nullable"
        varchar version "nullable"
        timestamp created_at "default now()"
    }

    servers {
        int id PK "serial, primary key"
        varchar hostname UK "not null, unique"
        varchar ip_address UK "not null, unique"
        varchar environment "not null, check (production, staging, development)"
        varchar status "not null, check (active, inactive, maintenance)"
        timestamp created_at "default now()"
    }

    service_instances {
        int id PK "serial, primary key"
        int service_id FK "not null, references services(id)"
        int server_id FK "not null, references servers(id)"
        int port "not null, check (0 < port < 65536)"
        varchar status "not null, check (running, stopped, degraded)"
        timestamp started_at "default now()"
    }

    users {
        int id PK "serial, primary key"
        varchar username UK "not null, unique"
        varchar email UK "not null, unique"
        varchar role "not null, check (administrator, developer, viewer)"
        timestamp created_at "default now()"
    }

    logs {
        bigint id PK "bigserial, primary key"
        int instance_id FK "not null, references service_instances(id)"
        timestamptz timestamp "not null, default now(), indexed"
        varchar level "not null, check (trace, debug, info, warn, error, fatal), indexed"
        text message "not null"
        uuid trace_id "nullable"
        uuid span_id "nullable"
    }

    log_metadata {
        bigint id PK "bigserial, primary key"
        bigint log_id FK "not null, references logs(id)"
        varchar key "not null, indexed (key, value)"
        text value "not null, indexed (key, value)"
    }

    alerts {
        int id PK "serial, primary key"
        varchar name "not null"
        bigint log_id FK "not null, references logs(id)"
        int assigned_to FK "nullable, references users(id)"
        varchar severity "not null, check (low, medium, high, critical)"
        timestamp created_at "default now()"
    }

    services ||--o{ service_instances : "runs on"
    servers ||--o{ service_instances : "hosts"
    service_instances ||--o{ logs : "generates"
    logs ||--o{ log_metadata : "attaches"
    logs ||--o{ alerts : "raises"
    users ||--o{ alerts : "handles"
```

### Безопасность и ролевая модель доступа

В базе данных реализовано строгое разграничение прав для трех типов пользователей:

1. **Администратор (`log_admin`)** - обладает полными правами (`ALL PRIVILEGES`) на просмотр, изменение структуры (DDL) и управление записями (DML).
2. **Читатель/Аналитик (`log_reader`)** - имеет право только на чтение (`SELECT`) данных из таблиц для формирования аналитики и разбора логов. Прямая запись или редактирование запрещены.
3. **Регистратор логов (`log_writer`)** - имеет право **исключительно на выполнение функции логирования** `register_log`. Прямой доступ к таблицам полностью закрыт. Функция выполняется с привилегиями создателя (`SECURITY DEFINER`), что позволяет безопасно писать логи, не компрометируя структуру БД.

### Индексы и оптимизация производительности

Для ускорения аналитических запросов на больших объемах данных созданы индексы:
- `idx_logs_timestamp` - по времени (ускоряет рендеринг логов за последние периоды).
- `idx_logs_level` - по уровню лога (моментальный поиск критических ошибок `ERROR` и `FATAL`).
- `idx_log_metadata_key_value` - по ключам и значениям метаданных (ускоряет фильтрацию по ID пользователя или HTTP-статусу).

### Автоматизация (PL/pgSQL и Триггеры)

- **Функция `register_log`**: принимает плоские данные и автоматически связывает хосты, инстансы и раскладывает переданный JSONB-объект метаданных по строкам в таблицу `log_metadata`.
- **Триггер `trigger_auto_alert`**: автоматически реагирует на запись логов уровня `ERROR` или `FATAL`, генерирует алерт в таблице `alerts` и автоматически назначает на него свободного системного администратора.

---

## Подключение к БД

После запуска контейнеров через `setup.sh` база данных доступна на хосте `localhost:5435` со следующими учетными записями:

| Роль | Логин | Пароль | Доступные действия |
| :--- | :--- | :--- | :--- |
| **Администратор** | `log_admin` | `admin_password_123` | DDL, DML, чтение, запись |
| **Регистратор** | `log_writer` | `writer_password_123` | Только вызов `SELECT register_log(...)` |
| **Читатель** | `log_reader` | `reader_password_123` | Только `SELECT` на таблицы логов |
| **Суперпользователь** | `postgres` | `super_secure_admin_password_999` | Полный доступ (root) |

---

## Полное удаление и очистка БД

Для полной остановки СУБД, удаления контейнеров и очистки всех сохраненных томов (volumes) с логами выполните команду:

```bash
docker compose down -v
```