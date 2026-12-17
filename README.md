# Document XML Processor

Система обработки XML-документов: REST API, XSLT-преобразование в HTML, генерация PDF, хранение результатов и асинхронная обработка через RabbitMQ.

[GitHub Actions](https://github.com/vanitoo/docxml-processor/actions) · [Релизы](https://github.com/vanitoo/docxml-processor/releases) · [Развёртывание](Deploy/README.md) · [Безопасность](SECURITY.md)

## Как выпустить новую версию (основной способ)

Требуются Git, .NET 8 SDK и актуальная чистая ветка master. Сначала сохраните изменения кода отдельными коммитами и отправьте их в master.

Windows (PowerShell):

```powershell
git checkout master
git pull --ff-only origin master
.\release.ps1
```

Linux:

```bash
git checkout master
git pull --ff-only origin master
bash release.sh
```

Скрипт показывает текущий VERSION, предлагает следующий номер, запрашивает подтверждение, компилирует и запускает тестовые проекты. При успехе обновляет VERSION, создаёт коммит и тег v<версия>, атомарно отправляет их в GitHub. Локальная сборка Docker не выполняется.

GitHub Actions запускает сборку четырёх образов по тегу v*, публикует их в GHCR с тегами версии и latest, затем создаёт GitHub Release. Обычный push в master не публикует образы; PR собирается без публикации. Дождитесь успеха всех сборок в Actions. Если только создание Release упало с HTTP 500, используйте Re-run failed jobs, не создавая новый тег. Тестовый workflow на GitHub отдельный и не блокирует публикацию Docker.

## Как обновить рабочий сервер

```bash
cd /srv/xslt_processor_git
./update.sh
```

Скрипт скачивает образы latest, выполняет docker compose up -d и показывает поток логов. Ctrl+C прекращает просмотр логов, не останавливая контейнеры.

```bash
docker compose ps
bash version.sh
```

version.sh показывает фактические версии, состояние и Git-коммиты четырёх контейнеров, проверяет их совпадение. API доступен на порту 5000 (контейнерный порт 8080). Обновление сервера выполняется вручную.

## Два способа публикации

| | GitHub (основной) | Локальный (legacy) |
|---|---|---|
| Сборка | GitHub Actions | Jenkins или BuildAndPublish.cmd |
| Хранилище образов | ghcr.io/vanitoo/docxml-processor | 192.168.12.104:5050 |
| Папка на сервере | /srv/xslt_processor_git | /srv/xslt_processor_local |
| Запуск обновления | ./update.sh | ./update.sh |
| Jenkins и свой Registry | Не нужны | Нужны для Jenkins-схемы |

```text
GitHub: release.ps1 / release.sh → GitHub tag → Actions → GHCR → update.sh
Legacy: Git push → Jenkins job → локальный Registry → update.sh
Legacy вручную: BuildAndPublish.cmd → локальный Registry → update.sh
```

Jenkins получает исходники из GitHub, читает VERSION, собирает четыре Docker-образа и отправляет их в локальный Registry с тегами версии и latest. Автоматический запуск Jenkins после push зависит от настройки job/webhook/polling на самом Jenkins; Jenkinsfile не задаёт триггер. Registry не собирает код: он хранит образы, которые Jenkins публикует, а сервер скачивает. BuildAndPublish.cmd позволяет собрать и отправить образы без Jenkins.

Не запускайте обе схемы одновременно на одном Docker-хосте: совпадают имена контейнеров и внешний порт 5000. Legacy Compose использует внутренний порт API 80, а GitHub Compose — 8080; перед использованием legacy проверьте соответствие порта текущему образу.

## Компоненты

| Компонент | Назначение |
|---|---|
| DocumentXmlProcessorAPI | REST API, приём документов и хранение результатов |
| XsltProcessor | XML → HTML |
| PdfProcessor | HTML → PDF |
| OldFIleWatcher | Очистка устаревших документов через API |
| ProcessingCommon | Общие модели и RabbitMQ |
| DocumentXmlProcessorContext | EF Core и PostgreSQL |
| XsltTester | Утилита тестирования XSLT |

API принимает XML и отправляет задачу в RabbitMQ. XSLT-сервис преобразует документ в HTML и передаёт результат API и PDF-сервису. PDF-сервис возвращает PDF в API. Отдельный cleaner обслуживает каталог Data.

## Разработка и тесты

Все 13 проектов используют .NET 8. Стек: ASP.NET Core, EF Core, PostgreSQL, RabbitMQ, NLog, Docker, wkhtmltopdf.

```bash
dotnet build document-xml-processor.sln -c Release
dotnet test DocumentXmlProcessor.Tests.sln -c Release
```

Подключения к PostgreSQL и RabbitMQ задаются в appsettings.json. Не используйте production для тестов. Подробности установки и локальной инфраструктуры: [Deploy/README.md](Deploy/README.md). Дополнительные сведения о выпуске: [RELEASE.md](RELEASE.md).

Лицензия: [Apache 2.0](LICENSE).
