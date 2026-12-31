[English](../README.md) | [简体中文](README-zh.md) | [繁體中文](README-zh-Hant.md) | [Русский](README-ru.md)

# InferCrate

**Локальный LLM-сервер с открытым исходным кодом для самостоятельного размещения.**

[![Статус сборки](https://github.com/hwdsl2/infercrate/actions/workflows/main.yml/badge.svg)](https://github.com/hwdsl2/infercrate/actions/workflows/main.yml) &nbsp;[![Docker Pulls](https://raw.githubusercontent.com/hwdsl2/badges/main/img/docker-pulls-ollama-server.svg)](https://hub.docker.com/r/hwdsl2/ollama-server) &nbsp;[![Лицензия: MIT](images/license.svg)](https://opensource.org/licenses/MIT)

Запускайте локальные языковые модели на своём оборудовании с InferCrate. Сервер работает на базе [Ollama](https://github.com/ollama/ollama) и предоставляет нативный API Ollama и совместимое с OpenAI подмножество API `/v1`, с аутентификацией по API-ключу, управлением моделями и развёртыванием на CPU или GPU NVIDIA.

> Ранее проект назывался `docker-ollama`. Его поддерживает [hwdsl2](https://github.com/hwdsl2). Имя Docker-образа остаётся прежним: `hwdsl2/ollama-server`.

**Возможности:**

- **Совместимый с OpenAI API:** подмножество API `/v1` для совместимых OpenAI SDK и приложений, а также собственный API Ollama.
- **Безопасность по умолчанию:** Caddy обеспечивает аутентификацию Bearer Token для доступа к API; API-ключ автоматически генерируется при первом запуске и сохраняется в постоянном томе.
- **Предварительная загрузка моделей:** Предварительная загрузка моделей при первом запуске через переменную `OLLAMA_MODELS`
- **Управление моделями:** через вспомогательный скрипт (`ollama_manage`)
- **Поддержка CPU и GPU:** работа на CPU или ускорение на GPU NVIDIA с образом `:cuda`.
- **Лёгкий образ для CPU:** на базе Debian Trixie (slim); размер образа около 80 МБ.
- **Автоматическая сборка:** образы автоматически собираются и публикуются через [GitHub Actions](https://github.com/hwdsl2/infercrate/actions).

**Также доступно:** [GatewayCrate](https://github.com/hwdsl2/gatewaycrate/blob/main/docs/README-ru.md) для маршрутизации запросов к моделям, [EmbedCrate](https://github.com/hwdsl2/embedcrate/blob/main/docs/README-ru.md) для векторизации текста и [Self-Hosted AI Stack](https://github.com/hwdsl2/self-hosted-ai-stack/blob/main/docs/README-ru.md) для семантического поиска и ответов на вопросы.

> 📘 **The Self-Hosted AI Builder’s Guide** показывает, как настроить этот сервис и подключить его к другим инструментам ИИ в собственной инфраструктуре. **Электронная книга сейчас за $0.99** ([Kindle](https://books2read.com/aiguide?store=amazon) и [Google Play](https://books2read.com/aiguide?store=google)) · [Книга в мягкой обложке](https://books2read.com/aiguide?store=amazon-paperback&format=PAPERBACK)

## Быстрый старт

**Шаг 1.** Запустите InferCrate:

```bash
docker run \
    --name ollama \
    --restart=always \
    -v ollama-data:/var/lib/ollama \
    -p 11434:11434/tcp \
    -d hwdsl2/ollama-server
```

При первом запуске автоматически генерируется API-ключ, который отображается в логах контейнера. Все API-запросы требуют этот ключ.

> [!NOTE]
> Для развёртывания с доступом из интернета используйте [обратный прокси](#использование-обратного-прокси) для добавления HTTPS. Также замените `-p 11434:11434/tcp` на `-p 127.0.0.1:11434:11434/tcp` в команде `docker run` выше, чтобы предотвратить прямой доступ к незашифрованному порту.

**Шаг 2.** Получите API-ключ:

```bash
# Просмотр ключа в логах контейнера
docker logs ollama

# Или получение ключа для использования в скриптах
infer_api_key="$(docker exec ollama ollama_manage --getkey)"
```

API-ключ отображается в рамке с надписью **InferCrate API key**. Чтобы отобразить его снова в любое время:

```bash
docker exec ollama ollama_manage --showkey
```

**Шаг 3.** Загрузите модель:

```bash
docker exec ollama ollama_manage --pull llama3.2:3b
```

**Совет:** Чтобы автоматически загрузить одну или несколько моделей при первом запуске, задайте `OLLAMA_MODELS` перед запуском контейнера:

```bash
docker run \
    --name ollama \
    --restart=always \
    -v ollama-data:/var/lib/ollama \
    -p 11434:11434/tcp \
    -e OLLAMA_MODELS=llama3.2:3b \
    -d hwdsl2/ollama-server
```

Или добавьте `OLLAMA_MODELS=llama3.2:3b` в файл `ollama.env` (см. [Переменные окружения](#переменные-окружения)).

**Шаг 4.** Протестируйте API:

```bash
infer_api_key="$(docker exec ollama ollama_manage --getkey)"

# Список моделей
curl http://localhost:11434/api/tags \
  -H "Authorization: Bearer $infer_api_key"

# Чат (потоковый вывод)
curl http://localhost:11434/api/chat \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $infer_api_key" \
  -d '{"model": "llama3.2:3b", "messages": [{"role": "user", "content": "Привет!"}]}'
```

**Примечание:** Команды управления через `docker exec` (`ollama_manage`) не требуют API-ключа.

Чтобы узнать больше об использовании этого образа, читайте разделы ниже.

## Сообщество

- 📬 [Получайте новости проектов и бесплатные руководства по развёртыванию](https://selfhostedstack.beehiiv.com/subscribe?utm_campaign=ai-ru) (1–2 письма в месяц; руководства в формате PDF на английском языке)
- 💬 Присоединяйтесь к сообществу [r/selfhostedstack](https://www.reddit.com/r/selfhostedstack/) для обсуждений и демонстрации проектов
- ⭐ Поставьте звезду репозиторию, если он оказался вам полезен — это поможет другим пользователям его найти.

<details>
<summary>Самостоятельно размещаемые VPN и сетевые проекты</summary>

- [Setup IPsec VPN](https://github.com/hwdsl2/setup-ipsec-vpn/blob/master/README-ru.md)
- [IPsec VPN на Docker](https://github.com/hwdsl2/docker-ipsec-vpn-server/blob/master/README-ru.md)
- [WireGuard](https://github.com/hwdsl2/docker-wireguard/blob/main/docs/README-ru.md)
- [OpenVPN](https://github.com/hwdsl2/docker-openvpn/blob/main/docs/README-ru.md)
- [Headscale](https://github.com/hwdsl2/docker-headscale/blob/main/docs/README-ru.md)

</details>

## Требования

- Сервер Linux (локальный или облачный) с установленным Docker
- Достаточно места на диске для моделей (3B модели ≈ 2 ГБ, 7B модели ≈ 4–5 ГБ, 14B+ модели ≈ 8–10 ГБ+)
- Достаточно оперативной памяти для запуска моделей (3B модели ≈ 2–4 ГБ, 7B модели ≈ 6–8 ГБ, 14B+ модели ≈ 12–16 ГБ+)
- TCP-порт 11434 (или настроенный вами) должен быть доступен

**Для ускорения на GPU (образ `:cuda`):**

- NVIDIA GPU с поддержкой CUDA
- [Драйвер NVIDIA](https://www.nvidia.com/en-us/drivers/) 575.57.08+ (Linux) или 576.57+ (Windows) установлен на хосте
- Установленный [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/install-guide.html)
- Образ `:cuda` поддерживает только `linux/amd64`

## Загрузка

Получите доверенную сборку из [реестра Docker Hub](https://hub.docker.com/r/hwdsl2/ollama-server/):

```bash
docker pull hwdsl2/ollama-server
```

Версия с поддержкой GPU:

```bash
docker pull hwdsl2/ollama-server:cuda
```

Или загрузите с [Quay.io](https://quay.io/repository/hwdsl2/ollama-server):

```bash
docker pull quay.io/hwdsl2/ollama-server
docker image tag quay.io/hwdsl2/ollama-server hwdsl2/ollama-server
```

Поддерживаемые платформы: `linux/amd64` и `linux/arm64`. Тег `:cuda` поддерживает только `linux/amd64`.

## Переменные окружения

Все переменные являются необязательными. Если они не установлены, автоматически используются безопасные значения по умолчанию.

Этот Docker-образ использует следующие переменные, которые можно объявить в файле `env` (см. [пример](../ollama.env.example)):

| Переменная | Описание | По умолчанию |
|---|---|---|
| `OLLAMA_API_KEY` | API-ключ для аутентификации запросов (автогенерируется, если не задан) | Автогенерируется |
| `OLLAMA_PORT` | TCP-порт API (1–65535) | `11434` |
| `OLLAMA_HOST` | Имя хоста или IP, отображаемые в информации о запуске и выводе `--showkey` | Автоопределяется |
| `OLLAMA_DEBUG` | Установите `1` для включения подробного отладочного логирования | *(не задано)* |
| `OLLAMA_MODELS` | Модели для загрузки при первом запуске (через запятую), напр. `llama3.2:3b,qwen2.5:7b` | *(не задано)* |
| `OLLAMA_MAX_LOADED_MODELS` | Максимум моделей, одновременно загруженных в память | *(по умолчанию Ollama)* |
| `OLLAMA_NUM_PARALLEL` | Количество параллельных слотов запросов на модель | *(по умолчанию Ollama)* |
| `OLLAMA_CONTEXT_LENGTH` | Размер контекстного окна по умолчанию (в токенах) | *(по умолчанию Ollama)* |
| `OLLAMA_DISABLE_USAGE_COUNTS` | Установите `1`, чтобы отключить анонимные агрегированные счётчики использования. | *(не задано)* |

**Примечание:** В файле `env` значения можно заключать в одинарные кавычки, например `VAR='value'`. Не добавляйте пробелы вокруг `=`. Если вы изменили `OLLAMA_PORT`, обновите флаг `-p` в команде `docker run` соответственно.

Пример использования файла `env`:

```bash
cp ollama.env.example ollama.env
# Отредактируйте ollama.env и установите значения, затем:
docker run \
    --name ollama \
    --restart=always \
    -v ollama-data:/var/lib/ollama \
    -v ./ollama.env:/ollama.env:ro \
    -p 11434:11434/tcp \
    -d hwdsl2/ollama-server
```

<a id="secret-files"></a>

## Файлы секретов

Параметр `OLLAMA_API_KEY_FILE` позволяет читать ключ API из подключённых файлов. Если файловые параметры не заданы, существующая конфигурация работает как прежде.

Используйте совместимый образ и доступный для чтения непустой файл. Не задавайте соответствующие прямые переменные даже пустыми строками в настройках контейнера или подключённом env-файле. См. [пример Compose](examples/compose.secrets.yml); перед сменой источника учётных данных откройте инструкции ниже.

Сохранённые и общие копии учётных данных продолжают использоваться; ограничьте доступ и включите их в резервные копии.

<details>
<summary>Настройка, ротация и откат</summary>

**Настройка**

Приоритет подключённого env-файла сохраняется. Конфликт источников, пустой путь или неверный файл останавливают запуск до записи учётных данных и конфигурации.

**Примечание:** Если прямая переменная унаследована из `-e` или Compose `environment`, удалите это присваивание и пересоздайте контейнер. Другой вариант: удалите прямое присваивание из файла `ollama.env`, подключённого через bind mount, добавьте соответствующую команду `unset` (например, `unset OLLAMA_API_KEY`) перед присваиванием переменной с суффиксом `_FILE` и перезапустите контейнер, убедившись, что он видит обновлённый файл. Команды оболочки выполняются в этом подключённом файле; Docker `--env-file` и Compose `env_file` их не выполняют. Старые реквизиты остаются в конфигурации контейнера до его пересоздания.

Нужен доступный для чтения непустой обычный файл; допустимы символические ссылки и пробелы в пути. Удаляются только завершающие последовательности LF/CRLF. Внутренние переводы строк, одиночный CR, NUL и другие управляющие символы запрещены. Токены Bearer могут содержать ASCII-буквы, цифры и `-._~+/`, а в конце допускаются символы `=`. Права и владелец исходного файла не меняются.

В [необязательном Compose override](examples/compose.secrets.yml) укажите совместимый образ в `SECRET_FILE_IMAGE` и путь к секрету на хосте в `SECRET_FILE_PATH`. Удалите прямое присваивание ключа. Проверьте объединённую конфигурацию командой `config`, сохранив исходные Compose-файлы, имя проекта и тома. Пересоздавайте только затронутый сервис. [Необязательная локальная CPU-сборка](../README.md#secret-files) описана по-английски. Старые образы могут игнорировать новые параметры. Для CUDA используйте соответствующую CUDA-сборку и существующий CUDA Compose-файл.

**Хранение учётных данных**

Основной ключ по-прежнему сохраняется в существующих постоянных и общих файлах и создаваемой конфигурации. Ограничьте доступ и сохраняйте резервные копии. Файловый ввод не обеспечивает шифрование и не исключает секреты из окружения, аргументов процессов или состояния приложения.

Маркер `.api_key.file-source` не содержит секрета и заставляет команды управления в файловом режиме читать активный сохранённый ключ, даже если exec наследует старую переменную контейнера. При запуске маркер атомарно заменяется, а при отключении режима удаляется.

**Ротация и откат**

Ротация применяется при запуске. Убедитесь, что контейнер видит новое содержимое, перезапустите его и обновите реквизиты у клиентов. Изменения конфигурации окружения контейнера или подключений требуют пересоздания. При атомарной замене файла хоста bind mount может сохранить старый inode; тогда пересоздайте затронутый контейнер. Перед откатом настройте источник ключа, поддерживаемый старым образом, и проверьте защищённые запросы с верным, неверным и отсутствующим ключом. Сохраняйте тома и резервные копии.

**Совместимость**

В CI проверены сборки образов, аутентификация и монтирование секретов через standalone Docker Compose для протестированных вариантов. Podman, rootless (движок без прав root), Podman Compose, Swarm, Kubernetes и GPU-ускорение не проверялись.

</details>

## Управление моделями

Используйте `docker exec` для управления моделями с помощью вспомогательного скрипта `ollama_manage`. Модели хранятся в Docker-томе и сохраняются при перезапуске контейнера.

**Список загруженных моделей:**

```bash
docker exec ollama ollama_manage --listmodels
```

**Загрузка модели:**

```bash
# Небольшие, быстрые модели (рекомендуется для начала)
docker exec ollama ollama_manage --pull llama3.2:3b
docker exec ollama ollama_manage --pull qwen2.5:7b

# Крупные модели (требуют больше ОЗУ/VRAM)
docker exec ollama ollama_manage --pull mistral:7b
docker exec ollama ollama_manage --pull phi4:14b
docker exec ollama ollama_manage --pull gemma3:12b
```

**Удаление модели:**

```bash
docker exec ollama ollama_manage --remove llama3.2:3b
```

**Статус запущенных моделей и использование памяти:**

```bash
docker exec ollama ollama_manage --status
```

**Обновление всех моделей** (повторная загрузка последних версий):

```bash
docker exec ollama ollama_manage --update
```

**Показать API-ключ:**

```bash
docker exec ollama ollama_manage --showkey
```

**Получить API-ключ** (машиночитаемый формат, для скриптов):

```bash
infer_api_key="$(docker exec ollama ollama_manage --getkey)"
```

**Загрузка моделей при первом запуске** — используйте переменную `OLLAMA_MODELS` в файле `env`:

```
OLLAMA_MODELS=llama3.2:3b,qwen2.5:7b
```

## Использование API

Все API-запросы требуют Bearer Token. Сначала получите API-ключ:

```bash
infer_api_key="$(docker exec ollama ollama_manage --getkey)"
```

**API Ollama:**

```bash
# Список моделей
curl http://localhost:11434/api/tags \
  -H "Authorization: Bearer $infer_api_key"

# Генерация (потоковый вывод)
curl http://localhost:11434/api/generate \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $infer_api_key" \
  -d '{"model": "llama3.2:3b", "prompt": "Почему небо голубое?"}'

# Чат (потоковый вывод)
curl http://localhost:11434/api/chat \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $infer_api_key" \
  -d '{"model": "llama3.2:3b", "messages": [{"role": "user", "content": "Привет!"}]}'
```

**API, совместимый с OpenAI** (подмножество Ollama `/v1`; работает с совместимыми рабочими процессами OpenAI SDK и приложений):

```bash
curl http://localhost:11434/v1/chat/completions \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $infer_api_key" \
  -d '{"model": "llama3.2:3b", "messages": [{"role": "user", "content": "Привет!"}]}'
```

**Python (OpenAI SDK):**

```python
from openai import OpenAI

client = OpenAI(
    api_key="<ваш-api-ключ>",
    base_url="http://localhost:11434/v1",
)

response = client.chat.completions.create(
    model="llama3.2:3b",
    messages=[{"role": "user", "content": "Привет!"}],
)
print(response.choices[0].message.content)
```

## Постоянное хранение данных

Все данные сервера хранятся в Docker-томе (`/var/lib/ollama` внутри контейнера):

```
/var/lib/ollama/
├── models/           # Загруженные файлы моделей
├── .api_key          # API-ключ (автогенерируется или синхронизируется из OLLAMA_API_KEY)
├── .initialized      # Маркер первого запуска
├── .port             # Сохранённый порт (используется ollama_manage)
└── .Caddyfile        # Сгенерированная конфигурация Caddy (прокси аутентификации)
```

Создавайте резервные копии Docker-тома для сохранения моделей и API-ключа.

## Использование docker-compose

```bash
cp ollama.env.example ollama.env
# Отредактируйте ollama.env и установите значения, затем:
docker compose up -d
docker logs ollama
```

Пример `docker-compose.yml` (уже включён):

```yaml
services:
  ollama:
    image: hwdsl2/ollama-server
    container_name: ollama
    restart: always
    ports:
      - "11434:11434/tcp"  # For a host-based reverse proxy, change to "127.0.0.1:11434:11434/tcp"
    volumes:
      - ollama-data:/var/lib/ollama
      - ./ollama.env:/ollama.env:ro

volumes:
  ollama-data:
    name: ollama-data
```

> [!NOTE]
> Для развёртывания с доступом из интернета используйте [обратный прокси](#использование-обратного-прокси) для добавления HTTPS. Также замените `"11434:11434/tcp"` на `"127.0.0.1:11434:11434/tcp"` в файле `docker-compose.yml`, чтобы предотвратить прямой доступ к незашифрованному порту.

### GPU-ускорение (CUDA)

Используйте `docker-compose.cuda.yml` для запуска с поддержкой NVIDIA GPU:

```bash
docker compose -f docker-compose.cuda.yml up -d
```

**Требования:** NVIDIA GPU, [драйвер NVIDIA](https://www.nvidia.com/en-us/drivers/) 575.57.08+ (Linux) или 576.57+ (Windows), и установленный на хосте [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/install-guide.html). Образ `:cuda` поддерживает только `linux/amd64`.

## Использование обратного прокси

Для развёртывания с выходом в интернет разместите обратный прокси перед Ollama для обработки HTTPS-терминации. Сервер работает без HTTPS в локальной или доверенной сети, но HTTPS рекомендуется при открытом доступе к API-эндпоинту из интернета.

Используйте один из следующих адресов для доступа к контейнеру Ollama из обратного прокси:

- **`ollama:11434`** — если ваш обратный прокси работает как контейнер в **той же Docker-сети**, что и Ollama (например, определён в том же `docker-compose.yml`).
- **`127.0.0.1:11434`** — если ваш обратный прокси работает **на хосте** и порт `11434` опубликован (по умолчанию `docker-compose.yml` публикует его).

**Примечание:** Заголовок `Authorization: Bearer` автоматически передаётся через обратные прокси — специальная настройка не требуется.

**Пример с [Caddy](https://caddyserver.com/docs/) ([Docker-образ](https://hub.docker.com/_/caddy))** (автоматический TLS через Let's Encrypt, обратный прокси в той же Docker-сети):

`Caddyfile`:
```
ollama.example.com {
  reverse_proxy ollama:11434
}
```

**Пример с nginx** (обратный прокси на хосте):

```nginx
server {
    listen 443 ssl;
    server_name ollama.example.com;

    ssl_certificate     /path/to/cert.pem;
    ssl_certificate_key /path/to/key.pem;

    location / {
        proxy_pass         http://127.0.0.1:11434;
        proxy_set_header   Host $host;
        proxy_set_header   X-Real-IP $remote_addr;
        proxy_set_header   X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header   X-Forwarded-Proto $scheme;
        proxy_http_version 1.1;       # требуется для потоковых ответов
        proxy_read_timeout 300s;
        proxy_buffering    off;
    }
}
```

После настройки обратного прокси установите `OLLAMA_HOST=ollama.example.com` в файле `env`, чтобы в логах запуска и выводе `ollama_manage --showkey` отображался правильный URL эндпоинта.

## Обновление Docker-образа

Для обновления Docker-образа и контейнера:

```bash
docker pull hwdsl2/ollama-server
docker rm -f ollama
# Затем повторно выполните команду docker run из раздела «Быстрый старт» с тем же томом.
```

Загруженные модели сохраняются в томе `ollama-data`.

## Использование с другими AI-сервисами

Ollama можно использовать как локальную службу LLM в более широком self-hosted AI-стеке.

Готовые полные и облегчённые стеки Docker Compose, примеры ручного запуска через `docker run`, а также примеры голосовых, RAG- и MCP-конвейеров с SpeakCrate, EmbedCrate, GatewayCrate, InferCrate, ParseCrate и UplinkCrate см. в [Self-Hosted AI Stack](https://github.com/hwdsl2/self-hosted-ai-stack/blob/main/docs/README-ru.md).

**Связанные AI-сервисы:**

- **Речь:** [ScribeCrate](https://github.com/hwdsl2/scribecrate/blob/main/docs/README-ru.md), [SpeakCrate](https://github.com/hwdsl2/speakcrate/blob/main/docs/README-ru.md)
- **Документы и поиск:** [ParseCrate](https://github.com/hwdsl2/parsecrate/blob/main/docs/README-ru.md), [EmbedCrate](https://github.com/hwdsl2/embedcrate/blob/main/docs/README-ru.md)
- **Модели и шлюзы:** [GatewayCrate](https://github.com/hwdsl2/gatewaycrate/blob/main/docs/README-ru.md), [UplinkCrate](https://github.com/hwdsl2/uplinkcrate/blob/main/docs/README-ru.md)

**Подключите Ollama к LiteLLM:**

```bash
# В docker-litellm добавьте Ollama как провайдера моделей:
docker exec litellm litellm_manage \
  --addmodel ollama/llama3.2:3b \
  --base-url http://ollama:11434
```

## Счётчики использования

Этот образ использует публичные счётчики скачиваний GitHub Release assets для анонимной агрегированной статистики использования. Эти числа приблизительны и не являются количеством уникальных пользователей или активных установок. Образ не отправляет telemetry payload и не использует частный сборщик. Он выполняет только best-effort запрос после успешного запуска сервера с подключённым томом `/var/lib/ollama`, а также при первом запуске другой сборки образа для этой постоянной установки. Чтобы отключить это, задайте `OLLAMA_DISABLE_USAGE_COUNTS=1`.

## Технические подробности

- Базовый образ: `debian:trixie-slim` для `:latest`; `nvidia/cuda` для `:cuda`
- Размер образа: ~80 МБ (CPU) / ~1.8 ГБ (CUDA)
- Ollama: последняя версия, установлена как статический бинарный файл
- Прокси аутентификации: [Caddy](https://caddyserver.com) (всегда активен, обеспечивает аутентификацию Bearer Token)
- Каталог данных: `/var/lib/ollama` (Docker-том)
- Хранилище моделей: `/var/lib/ollama/models` внутри тома
- API Ollama: `http://localhost:11434` (или настроенный вами порт)
- OpenAI-совместимый API: `http://localhost:11434/v1`

## Лицензия

**Примечание:** Программные компоненты внутри готового образа (такие как Ollama, Caddy и их зависимости) распространяются под лицензиями, выбранными их авторами. При использовании готового образа ответственность за соответствие лицензиям всего содержащегося в нём программного обеспечения лежит на пользователе образа.

Copyright (C) 2026 Lin Song   
Настоящая работа распространяется под [лицензией MIT](https://opensource.org/licenses/MIT).

**Ollama** является собственностью (C) 2023 Ollama и распространяется под [лицензией MIT](https://github.com/ollama/ollama/blob/main/LICENSE).

**Caddy** является собственностью (C) 2015 Matthew Holt и авторов Caddy, и распространяется под [лицензией Apache 2.0](https://github.com/caddyserver/caddy/blob/master/LICENSE).

Этот проект представляет собой независимую Docker-конфигурацию для Ollama и не связан с Ollama, не одобрен и не спонсируется ею.
