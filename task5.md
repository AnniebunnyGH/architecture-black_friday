# Задание 5. Service Discovery и балансировка с API Gateway

Сейчас у онлайн-магазина «Мобильный мир» развёрнут только один инстанс приложения. Это может вызвать простои в случае перезапуска сайта. Например, при обновлении. К тому же один инстанс может просто не справиться с нагрузкой. Чтобы решить эту проблему, нужно реализовать горизонтальное масштабирование сайта.

Если запустить несколько инстансов, то непонятно, на какой из них подавать трафик. Для распределения трафика используйте API Gateway.

Ещё нужно как-то сообщать API Gateway об изменении количества инстансов. Например, что нужно добавить новые инстансы в балансировку или убрать оттуда удалённые. Чтобы решить эту проблему, используйте Hashicorp Consul для Service Discovery.

Составьте четвёртый вариант схемы, на котором вы покажете реализацию горизонтального масштабирования сайта. Для этого скопируйте третий вариант, добавив на схему API Gateway для балансировки и Consul для Service Discovery.

---

# Архитектурная схема решения: Этап 4. Горизонтальное масштабирование, API Gateway и Service Discovery (Consul)

* Файл диаграммы: [task5_service_discovery.drawio](file:///c:/Users/kosty/Desktop/yandex%20courses/4/architecture-black_friday/task5_service_discovery.drawio)

На этом этапе мы реализуем горизонтальное масштабирование приложения `pymongo-api`, балансировку входящих запросов с помощью API Gateway и динамическое обнаружение сервисов (Service Discovery) на базе Hashicorp Consul.

### Описание компонентов схемы:
1. **API Gateway (Балансировщик нагрузки)**:
   * Принимает все внешние входящие запросы от клиентов.
   * Опрашивает Consul для получения адресов здоровых (healthy) инстансов приложения или динамически обновляет конфигурацию на основе данных из Consul (например, с использованием `consul-template`).
   * Распределяет запросы между доступными инстансами приложения.
2. **Consul (Service Discovery)**:
   * Хранит актуальный реестр всех запущенных инстансов `pymongo-api`.
   * Выполняет периодические проверки работоспособности (Health Checks) каждого инстанса.
3. **Несколько инстансов pymongo-api (pymongo-api-1, pymongo-api-2, pymongo-api-3)**:
   * При запуске регистрируются в Consul.
   * Обрабатывают запросы, пришедшие от API Gateway.
   * Используют Redis для кэширования и mongos в качестве точки входа в шардированный кластер MongoDB.

### Mermaid-диаграмма:

```mermaid
graph TD
    subgraph "External Clients (Клиенты)"
        client1["Client 1"]
        client2["Client 2"]
    end

    subgraph "Routing & Load Balancing (Балансировка)"
        apigw["API Gateway (e.g., Nginx / Traefik)"]
    end

    subgraph "Service Discovery (Обнаружение сервисов)"
        consul1["Consul Server 1 (Leader)"]
        consul2["Consul Server 2 (Follower)"]
        consul3["Consul Server 3 (Follower)"]
        consul1 <--> consul2
        consul2 <--> consul3
        consul3 <--> consul1
    end

    subgraph "Application Layer (Горизонтальное масштабирование)"
        api1["pymongo-api-1"]
        api2["pymongo-api-2"]
        api3["pymongo-api-3"]
    end

    subgraph "Cache Layer (Кеширование)"
        redis["redis (Cache Store)"]
    end

    subgraph "Database Routing Layer"
        mongos["mongos (Query Router)"]
    end

    subgraph "Config Server Replica Set (configRS)"
        cfg1["configSrv1 (Primary)"]
        cfg2["configSrv2 (Secondary)"]
        cfg3["configSrv3 (Secondary)"]
        cfg1 <--> cfg2
        cfg2 <--> cfg3
        cfg3 <--> cfg1
    end

    subgraph "Shard 1 Replica Set (shard1RS)"
        s1_1["shard1-1 (Primary)"]
        s1_2["shard1-2 (Secondary)"]
        s1_3["shard1-3 (Secondary)"]
        s1_1 <--> s1_2
        s1_2 <--> s1_3
        s1_3 <--> s1_1
    end

    subgraph "Shard 2 Replica Set (shard2RS)"
        s2_1["shard2-1 (Primary)"]
        s2_2["shard2-2 (Secondary)"]
        s2_3["shard2-3 (Secondary)"]
        s2_1 <--> s2_2
        s2_2 <--> s2_3
        s2_3 <--> s2_1
    end

    %% Взаимодействие
    client1 -->|HTTP запросы| apigw
    client2 -->|HTTP запросы| apigw

    apigw -.->|1. Динамическое получение адресов инстансов| consul1
    apigw -->|2. Балансировка трафика| api1
    apigw -->|2. Балансировка трафика| api2
    apigw -->|2. Балансировка трафика| api3

    api1 -->|Регистрация и Health Check| consul1
    api2 -->|Регистрация и Health Check| consul2
    api3 -->|Регистрация и Health Check| consul3

    api1 -->|Проверка / Запись кэша| redis
    api2 -->|Проверка / Запись кэша| redis
    api3 -->|Проверка / Запись кэша| redis

    api1 -->|Запросы к MongoDB| mongos
    api2 -->|Запросы к MongoDB| mongos
    api3 -->|Запросы к MongoDB| mongos

    mongos -.->|Поиск метаданных| cfg1
    mongos -->|Маршрутизация| s1_1
    mongos -->|Маршрутизация| s2_1

    style client1 fill:#eceff1,stroke:#607d8b,stroke-width:1px
    style client2 fill:#eceff1,stroke:#607d8b,stroke-width:1px
    style apigw fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
    style consul1 fill:#efebe9,stroke:#4e342e,stroke-width:2px
    style consul2 fill:#efebe9,stroke:#4e342e,stroke-width:2px
    style consul3 fill:#efebe9,stroke:#4e342e,stroke-width:2px
    style api1 fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    style api2 fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    style api3 fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    style redis fill:#ffebee,stroke:#c62828,stroke-width:2px
    style mongos fill:#fff9c4,stroke:#fbc02d,stroke-width:2px
    style cfg1 fill:#f1f8e9,stroke:#7cb342,stroke-width:2px
    style s1_1 fill:#ffe0b2,stroke:#f57c00,stroke-width:2px
    style s2_1 fill:#ffe0b2,stroke:#f57c00,stroke-width:2px
```

### На что будет смотреть ревьюер:
* На схеме нужно отобразить несколько инстансов приложения, инстансы Consul и API Gateway, а также сетевое взаимодействие между ними с помощью стрелок.
