#!/usr/bin/env bash
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}   Система сбора логов - Автоматическая настройка   ${NC}"

check_dependency() {
    local cmd=$1
    local name=$2
    if command -v "$cmd" &> /dev/null; then
        echo -e "[  ${GREEN}OK${NC}  ] Найден: $name"
        return 0
    else
        echo -e "[ ${RED}FAIL${NC} ] Отсутствует: $name"
        return 1
    fi
}

install_docker() {
    echo -e "\n${YELLOW}Установка Docker и Docker Compose...${NC}"
    OS_TYPE="$(uname -s)"
    
    case "$OS_TYPE" in
        Linux*)
            echo -e "${YELLOW}Обнаружена ОС Linux. Используем официальный скрипт get.docker.com...${NC}"
            if command -v curl &> /dev/null; then
                curl -fsSL https://get.docker.com -o get-docker.sh
                echo -e "${YELLOW}Запуск скрипта установки (потребуется ввести пароль sudo)...${NC}"
                sudo sh get-docker.sh
                rm get-docker.sh
                
                if [ -n "$USER" ]; then
                    sudo usermod -aG docker "$USER"
                    echo -e "${GREEN}Пользователь $USER добавлен в группу docker. Пожалуйста, примените группу: newgrp docker${NC}"
                fi
                
                sudo systemctl enable docker
                sudo systemctl start docker
            else
                echo -e "${RED}Ошибка: утилита curl не найдена. Установите curl или Docker вручную.${NC}"
                exit 1
            fi
            ;;
            
        Darwin*)
            echo -e "${YELLOW}Обнаружена macOS. Проверяем Homebrew...${NC}"
            if command -v brew &> /dev/null; then
                echo -e "${YELLOW}Установка Docker Desktop через Homebrew...${NC}"
                brew install --cask docker
            else
                echo -e "${RED}Ошибка: Homebrew не найден. Установите Homebrew (https://brew.sh) или Docker Desktop вручную.${NC}"
                exit 1
            fi
            ;;
            
        CYGWIN*|MINGW*|MSYS*)
            echo -e "${RED}Обнаружена ОС Windows (Git Bash/MSYS).${NC}"
            echo -e "Автоматическая установка Docker не поддерживается в этой оболочке."
            echo -e "Пожалуйста, скачайте и установите Docker Desktop вручную:"
            echo -e "--> https://www.docker.com/products/docker-desktop/"
            exit 1
            ;;
            
        *)
            echo -e "${RED}Не удалось определить тип ОС: $OS_TYPE. Установите Docker вручную.${NC}"
            exit 1
            ;;
    esac
}

echo -e "\n${YELLOW}Шаг 1: Проверка зависимостей...${NC}"
HAS_DOCKER=0
check_dependency "docker" "Docker" || HAS_DOCKER=1
HAS_DOCKER_COMPOSE=0
if command -v "docker-compose" &> /dev/null; then
    echo -e "[  ${GREEN}OK${NC}  ] Найден: Docker Compose (legacy)"
elif docker compose version &> /dev/null; then
    echo -e "[  ${GREEN}OK${NC}  ] Найден: Docker Compose V2"
else
    echo -e "[ ${RED}FAIL${NC} ] Отсутствует: Docker Compose"
    HAS_DOCKER_COMPOSE=1
fi

check_dependency "git" "Git"
check_dependency "curl" "Curl"

if [ $HAS_DOCKER -ne 0 ] || [ $HAS_DOCKER_COMPOSE -ne 0 ]; then
    install_docker
    HAS_DOCKER=0
    check_dependency "docker" "Docker" || HAS_DOCKER=1
    HAS_DOCKER_COMPOSE=0
    if command -v "docker-compose" &> /dev/null; then
        echo -e "[  ${GREEN}OK${NC}  ] Найден: Docker Compose (legacy)"
    elif docker compose version &> /dev/null; then
        echo -e "[  ${GREEN}OK${NC}  ] Найден: Docker Compose V2"
    else
        echo -e "[ ${RED}FAIL${NC} ] Отсутствует: Docker Compose"
        HAS_DOCKER_COMPOSE=1
    fi
    if [ $HAS_DOCKER -ne 0 ] || [ $HAS_DOCKER_COMPOSE -ne 0 ]; then
        echo -e "\n${RED}Ошибка: Автоматическая установка завершена, но Docker по-прежнему недоступен.${NC}"
        echo -e "Пожалуйста, перезапустите терминал или установите Docker вручную."
        exit 1
    fi
fi

echo -e "\n${YELLOW}Шаг 2: Запуск базы данных через Docker Compose...${NC}"
docker compose up -d

echo -e "\n${YELLOW}Шаг 3: Ожидание полной готовности PostgreSQL...${NC}"
until docker exec logging_postgres_db pg_isready -U postgres -d logging_db &> /dev/null; do
    echo -n "."
    sleep 2
done
echo -e "\n[  ${GREEN}OK${NC}  ] СУБД PostgreSQL успешно запущена и инициализирована!"

echo -e "\n"
echo -e "${GREEN}      Параметры подключения к Базе Данных        ${NC}"
echo -e "Хост: ${YELLOW}localhost${NC} | Порт: ${YELLOW}5435${NC} | БД: ${YELLOW}logging_db${NC}"
echo -e "---------------------------------------------------"
echo -e "${GREEN}1. Администратор (Полный DDL и DML доступ):${NC}"
echo -e "   Логин:  ${YELLOW}log_admin${NC}"
echo -e "   Пароль: ${YELLOW}admin_password_123${NC}"
echo -e "---------------------------------------------------"
echo -e "${GREEN}2. Отправитель логов (Только запуск register_log):${NC}"
echo -e "   Логин:  ${YELLOW}log_writer${NC}"
echo -e "   Пароль: ${YELLOW}writer_password_123${NC}"
echo -e "   *Примечание: Прямой доступ к таблицам закрыт ради безопасности."
echo -e "---------------------------------------------------"
echo -e "${GREEN}3. Читатель логов / Аналитик (Только SELECT права):${NC}"
echo -e "   Логин:  ${YELLOW}log_reader${NC}"
echo -e "   Пароль: ${YELLOW}reader_password_123${NC}"
echo -e "---------------------------------------------------"
echo -e "${RED}4. Суперпользователь (Полный root доступ):${NC}"
echo -e "   Логин:  ${YELLOW}postgres${NC}"
echo -e "   Пароль: ${YELLOW}super_secure_admin_password_999${NC}"
echo -e "==================================================="
echo -e "${GREEN}Все файлы успешно настроены!${NC}"