# Задание 1. Планирование

Ваша задача — реализовать шардирование, репликацию и кеширование. Чтобы это сделать, распланируйте изменения.

На основе этого шаблона вам нужно создать схему итогового решения. Рекомендуем работать над ней в несколько этапов. Вот первые три шага:

1. **Подготовьте первый вариант схемы.** Изобразите, как вы будете использовать шардирование в MongoDB, чтобы повысить производительность. Двух шардов будет достаточно.
2. **Составьте второй вариант схемы.** Изобразите, как будет реализована репликация MongoDB для повышения отказоустойчивости. Чтобы это сделать, скопируйте первый вариант схемы и доработайте его, чтобы для каждого шарда была настроена репликация. На этом этапе у каждого шарда должно быть по три реплики.
3. **И наконец, на третьем варианте схемы** изобразите вашу реализацию кеширования, чтобы повысить производительность ещё больше. Чтобы это сделать, скопируйте второй вариант схемы и добавьте инстанс Redis для кеширования запросов приложения к MongoDB.

Обратите внимание, что к концу проектной работы у вас всего получится пять схем, потому что в заданиях 5 и 6 тоже нужно будет поработать со схемой. Однако ревьюер будет проверять только итоговый вариант. На нём должны быть все изменения, которые вы внесёте в проект в процессе решения проектной работы целиком. Мы рекомендуем делать отдельные схемы для каждого этапа, чтобы было проще контролировать изменения.

### На что будет смотреть ревьюер:
* На схемах укажите инстанс приложения и все инстансы инфраструктурных сервисов, а также их типы (`pymongo-api`, `configSrv`, `redis`, `shard1-1`, `shard1-2` и т. п.). Имена сервисов можно взять из примеров, которые описаны в уроках.
* Выделите группы репликации.
* Отобразите стрелками сетевые взаимодействия между сервисами.

---

# Архитектурные схемы решения

Ниже представлены детальные схемы архитектуры на каждом из трёх этапов планирования, составленные с использованием диаграмм Mermaid.

## Этап 1. Шардирование MongoDB (Повышение производительности)

* Файл диаграммы: [task1_sharding.drawio](file:///c:/Users/kosty/Desktop/yandex%20courses/4/architecture-black_friday/task1_sharding.drawio)

На этом этапе мы разделяем данные на два шарда для распределения нагрузки на чтение и запись.
Компоненты:
* **pymongo-api** — инстанс нашего приложения.
* **mongos** — маршрутизатор запросов (Query Router), через который приложение общается с кластером.
* **configSrv** — сервер конфигурации (хранит метаданные о расположении данных на шардах).
* **shard1-1** — первый шард (инстанс базы данных).
* **shard2-1** — второй шард (инстанс базы данных).

```mermaid
graph TD
    subgraph "Application Layer (Уровень приложения)"
        api["pymongo-api"]
    end

    subgraph "Routing Layer (Маршрутизация)"
        mongos["mongos (Query Router)"]
    end

    subgraph "Config cluster (Конфигурация)"
        config["configSrv"]
    end

    subgraph "Shard 1 (Шард 1)"
        s1["shard1-1"]
    end

    subgraph "Shard 2 (Шард 2)"
        s2["shard2-1"]
    end

    api -->|Сетевые запросы / API| mongos
    mongos -->|Чтение метаданных| config
    mongos -->|Запись / чтение данных| s1
    mongos -->|Запись / чтение данных| s2

    style api fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    style mongos fill:#fff9c4,stroke:#fbc02d,stroke-width:2px
    style config fill:#f1f8e9,stroke:#7cb342,stroke-width:2px
    style s1 fill:#ffe0b2,stroke:#f57c00,stroke-width:2px
    style s2 fill:#ffe0b2,stroke:#f57c00,stroke-width:2px
```

---

## Этап 2. Шардирование + Репликация MongoDB (Повышение отказоустойчивости)

* Файл диаграммы: [task1_replication.drawio](file:///c:/Users/kosty/Desktop/yandex%20courses/4/architecture-black_friday/task1_replication.drawio)

Чтобы защитить систему от сбоев, для каждого шарда и для сервера конфигурации настраивается репликация (Replica Set). В каждой группе репликации используется по 3 инстанса (1 Primary для записи и 2 Secondary для отказоустойчивости и чтения).

Компоненты:
* **configSrv1, configSrv2, configSrv3** — репликасет серверов конфигурации (`configRS`).
* **shard1-1, shard1-2, shard1-3** — репликасет первого шарда (`shard1RS`).
* **shard2-1, shard2-2, shard2-3** — репликасет второго шарда (`shard2RS`).

```mermaid
graph TD
    subgraph "Application Layer"
        api["pymongo-api"]
    end

    subgraph "Routing Layer"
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

    api -->|Запросы| mongos
    mongos -.->|Поиск метаданных| cfg1
    mongos -->|Запись / Чтение| s1_1
    mongos -->|Запись / Чтение| s2_1

    style api fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    style mongos fill:#fff9c4,stroke:#fbc02d,stroke-width:2px
    style cfg1 fill:#f1f8e9,stroke:#7cb342,stroke-width:2px
    style s1_1 fill:#ffe0b2,stroke:#f57c00,stroke-width:2px
    style s2_1 fill:#ffe0b2,stroke:#f57c00,stroke-width:2px
```

---

## Этап 3. Шардирование + Репликация + Кеширование (Итоговое планирование)

* Файл диаграммы: [task1_caching.drawio](file:///c:/Users/kosty/Desktop/yandex%20courses/4/architecture-black_friday/task1_caching.drawio)

Для снижения нагрузки на СУБД MongoDB и уменьшения задержки при частых запросах на чтение (например, списка товаров) добавляется кэширующий слой на базе **Redis**.

Схема работы:
1. Приложение `pymongo-api` проверяет наличие данных в `redis`.
2. Если данные есть (Cache Hit), они сразу возвращаются клиенту.
3. Если данных нет (Cache Miss), приложение делает запрос через `mongos` к кластеру MongoDB, сохраняет результат в `redis` с TTL и возвращает пользователю.

```mermaid
graph TD
    subgraph "Application Layer"
        api["pymongo-api"]
    end

    subgraph "Cache Layer (Кеширование)"
        redis["redis (Cache Store)"]
    end

    subgraph "Routing Layer"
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

    api -->|1. Проверка / Запись кэша| redis
    api -->|2. Запрос при промахе кэша (Cache Miss)| mongos
    mongos -.->|Поиск метаданных| cfg1
    mongos -->|Маршрутизация к Primary| s1_1
    mongos -->|Маршрутизация к Primary| s2_1

    style api fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    style redis fill:#ffebee,stroke:#c62828,stroke-width:2px
    style mongos fill:#fff9c4,stroke:#fbc02d,stroke-width:2px
    style cfg1 fill:#f1f8e9,stroke:#7cb342,stroke-width:2px
    style s1_1 fill:#ffe0b2,stroke:#f57c00,stroke-width:2px
    style s2_1 fill:#ffe0b2,stroke:#f57c00,stroke-width:2px
```

---

## Этап 4. Горизонтальное масштабирование, API Gateway и Service Discovery (Consul)

* Файл диаграммы: [task5_service_discovery.drawio](file:///c:/Users/kosty/Desktop/yandex%20courses/4/architecture-black_friday/task5_service_discovery.drawio)

На этом этапе мы добавляем горизонтальное масштабирование бэкенда (`pymongo-api`), балансировку трафика через API Gateway и динамическое обнаружение инстансов с помощью Consul.

Схема работы:
1. Запросы клиентов поступают на **API Gateway**.
2. **API Gateway** запрашивает у **Consul** адреса здоровых инстансов приложения (или его конфигурация динамически обновляется на основе данных из Consul).
3. Запросы балансируются по нескольким инстансам приложения (`pymongo-api-1`, `pymongo-api-2`, `pymongo-api-3`).
4. Инстансы приложения при запуске автоматически регистрируются в **Consul** и отправляют Heartbeat (проверки здоровья).
5. Инстансы работают с единым кэшем **Redis** и обращаются к MongoDB кластеру через маршрутизатор **mongos**.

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

---

## Этап 5. Использование CDN для доставки статического контента

* Файл диаграммы: [task6_cdn.drawio](file:///c:/Users/kosty/Desktop/yandex%20courses/4/architecture-black_friday/task6_cdn.drawio)

На этом этапе мы внедряем CDN (Content Delivery Network) для доставки статического контента пользователям из разных регионов с кэшированием на Edge-серверах и получением оригинального контента с Origin (API Gateway).

Схема работы:
1. Пользователи из разных регионов запрашивают статику через ближайшие узлы **CDN Edge Node**.
2. В случае промаха кэша (Cache Miss), CDN Edge Node запрашивает статику у **API Gateway (Origin Server)**.
3. Динамические API-запросы от клиентов идут напрямую к **API Gateway**, минуя CDN.

```mermaid
graph TD
    subgraph "Clients in Different Regions (Клиенты)"
        clientEU["Client (Europe)"]
        clientAS["Client (Asia)"]
        clientUS["Client (America)"]
    end

    subgraph "CDN Layer (Глобальная сеть доставки контента)"
        cdnEU["CDN Edge Node (Europe)"]
        cdnAS["CDN Edge Node (Asia)"]
        cdnUS["CDN Edge Node (America)"]
    end

    subgraph "Origin / Backend Infrastructure (Центральный дата-центр)"
        apigw["API Gateway (Origin Server)"]

        subgraph "Service Discovery"
            consul["Consul Cluster"]
        end

        subgraph "Application Cluster"
            api1["pymongo-api-1"]
            api2["pymongo-api-2"]
            api3["pymongo-api-3"]
        end

        subgraph "Caching"
            redis["redis (Cache Store)"]
        end

        subgraph "Database Layer (MongoDB Cluster)"
            mongos["mongos (Query Router)"]
            
            subgraph "Config Set (configRS)"
                cfg1["configSrv1 (Primary)"]
            end

            subgraph "Shard 1 (shard1RS)"
                s1_1["shard1-1 (Primary)"]
            end

            subgraph "Shard 2 (shard2RS)"
                s2_1["shard2-1 (Primary)"]
            end
        end
    end

    %% Взаимодействие клиентов со статикой
    clientEU -->|1. Запрос статики (Cache Hit/Miss)| cdnEU
    clientAS -->|1. Запрос статики (Cache Hit/Miss)| cdnAS
    clientUS -->|1. Запрос статики (Cache Hit/Miss)| cdnUS

    %% Динамические запросы напрямую к API Gateway
    clientEU -->|2. Динамические API запросы| apigw
    clientAS -->|2. Динамические API запросы| apigw
    clientUS -->|2. Динамические API запросы| apigw

    %% Загрузка статики при промахе кэша CDN
    cdnEU -.->|3. Запрос статики при Cache Miss| apigw
    cdnAS -.->|3. Запрос статики при Cache Miss| apigw
    cdnUS -.->|3. Запрос статики при Cache Miss| apigw

    %% Внутренние связи бэкенда
    apigw -.->|Lookup| consul
    apigw -->|Route| api1
    apigw -->|Route| api2
    apigw -->|Route| api3

    api1 -->|Reg & Health| consul
    api2 -->|Reg & Health| consul
    api3 -->|Reg & Health| consul

    api1 -->|Cache| redis
    api2 -->|Cache| redis
    api3 -->|Cache| redis

    api1 -->|Query| mongos
    api2 -->|Query| mongos
    api3 -->|Query| mongos

    mongos -.-> cfg1
    mongos --> s1_1
    mongos --> s2_1

    style clientEU fill:#eceff1,stroke:#607d8b,stroke-width:1px
    style clientAS fill:#eceff1,stroke:#607d8b,stroke-width:1px
    style clientUS fill:#eceff1,stroke:#607d8b,stroke-width:1px
    style cdnEU fill:#e0f7fa,stroke:#00acc1,stroke-width:2px
    style cdnAS fill:#e0f7fa,stroke:#00acc1,stroke-width:2px
    style cdnUS fill:#e0f7fa,stroke:#00acc1,stroke-width:2px
    style apigw fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
    style consul fill:#efebe9,stroke:#4e342e,stroke-width:2px
    style redis fill:#ffebee,stroke:#c62828,stroke-width:2px
    style mongos fill:#fff9c4,stroke:#fbc02d,stroke-width:2px
    style cfg1 fill:#f1f8e9,stroke:#7cb342,stroke-width:2px
    style s1_1 fill:#ffe0b2,stroke:#f57c00,stroke-width:2px
    style s2_1 fill:#ffe0b2,stroke:#f57c00,stroke-width:2px
```


