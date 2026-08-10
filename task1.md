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
