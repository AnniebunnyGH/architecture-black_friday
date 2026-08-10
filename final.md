# Финальная архитектурная схема решения (Итог всех заданий)

Этот документ описывает итоговое архитектурное решение онлайн-магазина «Мобильный мир» после прохождения всех этапов масштабирования и оптимизации (задания 1-6).

* Файл диаграммы для Draw.io: [final.drawio](file:///c:/Users/kosty/Desktop/yandex%20courses/4/architecture-black_friday/final.drawio)

---

## Описание итоговой архитектуры

Итоговая система спроектирована с учетом высокой отказоустойчивости, низкой задержки и горизонтального масштабирования:

1. **CDN (Сеть доставки контента - Edge Nodes)**:
   * Кэширует статический контент на границе сети (ближе к пользователю).
   * При наличии контента в кэше (Cache Hit) мгновенно отдает его клиенту.
   * При промахе кэша (Cache Miss) обращается к источнику — API Gateway.
2. **API Gateway (Origin Server)**:
   * Точка входа для всех динамических API-запросов и запросов кэша от CDN.
   * Динамически опрашивает Consul для получения адресов здоровых инстансов приложения и балансирует входящую нагрузку между ними.
3. **Consul (Service Discovery)**:
   * Хранит реестр всех активных инстансов приложения `pymongo-api`.
   * Выполняет периодические проверки работоспособности (Health Checks).
4. **pymongo-api-1, 2, 3 (Кластер приложений)**:
   * Горизонтально масштабированные инстансы бэкенда, которые при старте регистрируются в Consul.
5. **Redis (Кэш)**:
   * Единый кэширующий слой для всех инстансов приложения, ускоряющий частые запросы (например, получение списков пользователей).
6. **MongoDB (Шардированный и реплицированный кластер)**:
   * **mongos** — маршрутизатор запросов.
   * **configRS** (3 ноды серверов конфигурации) — хранит метаданные кластера.
   * **shard1RS** (3 ноды, репликасет первого шарда) — хранит первую половину данных.
   * **shard2RS** (3 ноды, репликасет второго шарда) — хранит вторую половину данных.

---

## Финальная Mermaid-диаграмма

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
