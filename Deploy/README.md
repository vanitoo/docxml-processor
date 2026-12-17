# Развёртывание Document XML Processor

Основной вариант — GitHub Actions + GHCR. Локальный Jenkins + Registry сохранён как legacy. Инструкция выпуска версии: [README](../README.md).

## 1. GitHub (основной)

На сервере нужны Docker Engine, Compose v2, доступ к GHCR, PostgreSQL и RabbitMQ. Для приватных образов выполните docker login ghcr.io с токеном, имеющим право чтения пакетов. Не храните токен в репозитории.

При первой установке из локальной копии репозитория скопируйте Deploy/xslt_processor_git в /srv/xslt_processor_git. Проверьте конфигурацию подключений и создайте каталог Data с подходящими правами. При обновлении существующей установки не перезаписывайте Data или локальные настройки.

```bash
cd /srv/xslt_processor_git
chmod +x update.sh version.sh
./update.sh
# Ctrl+C завершает просмотр логов
./version.sh
docker compose ps
```

Четыре образа скачиваются из ghcr.io/vanitoo/docxml-processor с тегом latest. Cleaner собирается локально из Dockerfile.cleaner. API: порт 5000 хоста → 8080 контейнера. Data смонтирован в API и cleaner. Jenkins и локальный Registry не требуются.

Если version.sh отсутствует на ранее установленном сервере, скопируйте его из Deploy/xslt_processor_git актуального master. Скрипт не изменяет контейнеры.

## 2. Legacy: локальный Registry + Jenkins

### Registry

Deploy/registry/docker-compose.yml запускает registry:2 с HTTPS на порту 5050. Данные хранятся в /docker-data/registry, сертификаты в /docker-data/certs.

Скопируйте Deploy/registry в /srv/registry. Подготовьте TLS-сертификат с SAN для используемого имени/IP, файлы domain.crt и domain.key в /docker-data/certs. На всех Docker-хостах, которые обращаются к Registry, настройте доверие к CA (для самоподписанного сертификата — к самому сертификату), например через /etc/docker/certs.d/192.168.12.104:5050/ca.crt. Ограничьте доступ firewall: текущий Compose не задаёт аутентификацию.

```bash
sudo mkdir -p /docker-data/registry /docker-data/certs
cd /srv/registry
docker compose up -d
curl --cacert /docker-data/certs/domain.crt https://192.168.12.104:5050/v2/
```

Registry — хранилище слоёв и манифестов Docker, не сборочный сервер.

### Jenkins

Готовая конфигурация находится в Deploy/jenkins: Dockerfile, plugins.txt, docker-compose.yml и casc_configs/jenkins.yaml. Скопируйте папку в /srv/jenkins. Перед запуском замените встроенные пароли на безопасные значения, проверьте URL репозитория в JCasC (сейчас указан document-xml-processor.git вместо docxml-processor.git), задайте GH_USER и GH_PAT через окружение или защищённый локальный .env. Не коммитьте секреты.

```bash
cd /srv/jenkins
docker compose up -d --build
```

Jenkins UI доступен на порту 8090, агентский порт 50000. JCasC создаёт job build-and-push-net для master. Автоматический триггер push не задан: настройте webhook/polling либо запускайте job вручную. Вложенный checkout в Jenkinsfile также не задаёт ветку явно — проверьте её. Compose запускает Jenkins от root и монтирует Docker socket и /usr/bin/docker: это даёт практически полный доступ к хосту, поэтому используйте выделенный доверенный сервер и ограничьте сетевой доступ.

Jenkins читает VERSION, последовательно собирает четыре Dockerfile и отправляет образы в 192.168.12.104:5050 с тегами VERSION и latest. Jenkinsfile не запускает тесты и не развёртывает приложение. Альтернатива — BuildAndPublish.cmd из корня репозитория на Windows с Docker; он публикует в тот же Registry без Jenkins.

### Запуск legacy приложения

Скопируйте Deploy/xslt_processor_local в /srv/xslt_processor_local. Проверьте подключение к Registry, PostgreSQL и RabbitMQ, каталог Data и конфигурацию API. В legacy Compose задан порт 5000:80, в новом 5000:8080; проверьте фактический порт приложения перед запуском.

```bash
cd /srv/xslt_processor_local
chmod +x update.sh
./update.sh
```

Не запускайте local и git одновременно на одном хосте: совпадают имена контейнеров и порт 5000. Не удаляйте Data при смене способа публикации. Используйте резервную копию и согласованный перенос данных.

## 3. RabbitMQ и PostgreSQL

RabbitMQ Compose находится в Deploy/rabbit. PostgreSQL и RabbitMQ могут работать отдельно от приложения. Проверьте адреса и параметры в appsettings.json; используйте отдельные тестовые экземпляры при проверке релизов. Не публикуйте секреты.

## 4. Диагностика

```bash
docker compose ps
docker compose logs --tail=100
docker compose logs -f api_processor
```

update.sh в обеих схемах выполняет pull, up -d, logs -f, затем docker ps. Он не проверяет совпадение версий до запуска. В GitHub-варианте используйте version.sh после обновления. При ошибке сборки не обновляйте сервер до проверки всех четырёх образов.

Скрипты docker_compose_restart.sh и docker_compose_down.sh предназначены для перезапуска и остановки. Не используйте удаление volumes без резервной копии.
