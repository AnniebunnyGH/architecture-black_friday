# Шардирование, Репликация и Кеширование MongoDB

Данный проект демонстрирует реализацию шардирования, репликации и кеширования базы данных MongoDB с двумя шардами (каждый шард состоит из Replica Set на 3 ноды), сервером конфигурации (Replica Set на 3 ноды), маршрутизатором `mongos` и инстансом `redis` для кэширования.

## Архитектура
* **pymongo_api**: Приложение на FastAPI, взаимодействующее с кластером через `mongos` и кэширующее запросы в `redis`.
* **redis** (порт `6379`): База данных в оперативной памяти для кэширования запросов приложения.
* **mongos** (порт `27017`): Маршрутизатор запросов (Query Router).
* **Config Server Replica Set** (`configRS`, порты `27019`, `27029`, `27039`): Кластер серверов конфигурации из 3 нод (`configSrv1`, `configSrv2`, `configSrv3`).
* **Shard 1 Replica Set** (`shard1RS`, порты `27018`, `27028`, `27038`): Первый шард из 3 нод (`shard1-1`, `shard1-2`, `shard1-3`).
* **Shard 2 Replica Set** (`shard2RS`, порты `27048`, `27058`, `27068`): Второй шард из 3 нод (`shard2-1`, `shard2-2`, `shard2-3`).

---

## Быстрый запуск (Автоматическая инициализация)

1. Запустите инфраструктуру из директории `sharding-repl-cache`:
   ```bash
   docker compose up -d --build
   ```

2. Выполните скрипт инициализации шардирования, репликации и наполнения СУБД данными:
   ```bash
   sh init-sharding.sh
   ```
   *(Скрипт автоматически настроит Replica Set из 3 нод для конфигурационного сервера, а также по 3 ноды для каждого из шардов, подключит их к `mongos`, включит шардирование для базы `somedb` и коллекции `helloDoc`, после чего сгенерирует 1000 тестовых записей).*

---

## Пошаговая ручная инициализация

Если вы хотите выполнить все команды вручную, следуйте этой инструкции:

### 1. Запуск контейнеров
```bash
docker compose up -d --build
```

### 2. Инициализация Replica Set для Config Server
```bash
docker compose exec -T configSrv1 mongosh --port 27019 --quiet <<EOF
rs.initiate({
  _id: "configRS",
  configsvr: true,
  members: [
    { _id: 0, host: "configSrv1:27019" },
    { _id: 1, host: "configSrv2:27019" },
    { _id: 2, host: "configSrv3:27019" }
  ]
})
EOF
```

### 3. Инициализация Replica Set для первого шарда (shard1RS)
```bash
docker compose exec -T shard1-1 mongosh --port 27018 --quiet <<EOF
rs.initiate({
  _id: "shard1RS",
  members: [
    { _id: 0, host: "shard1-1:27018" },
    { _id: 1, host: "shard1-2:27018" },
    { _id: 2, host: "shard1-3:27018" }
  ]
})
EOF
```

### 4. Инициализация Replica Set для второго шарда (shard2RS)
```bash
docker compose exec -T shard2-1 mongosh --port 27018 --quiet <<EOF
rs.initiate({
  _id: "shard2RS",
  members: [
    { _id: 0, host: "shard2-1:27018" },
    { _id: 1, host: "shard2-2:27018" },
    { _id: 2, host: "shard2-3:27018" }
  ]
})
EOF
```

*(Подождите 15 секунд, пока репликасеты выберут Primary-ноды).*

### 5. Подключение шардов к mongos
```bash
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
sh.addShard("shard1RS/shard1-1:27018,shard1-2:27018,shard1-3:27018")
sh.addShard("shard2RS/shard2-1:27018,shard2-2:27018,shard2-3:27018")
EOF
```

### 6. Включение шардирования и настройка коллекции
Создаем хешированный индекс для равномерного распределения документов коллекции `helloDoc` по шардам:
```bash
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
sh.enableSharding("somedb")
sh.shardCollection("somedb.helloDoc", { name: "hashed" })
EOF
```

### 7. Заполнение базы данных тестовыми записями (1000 документов)
```bash
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
use somedb
var docs = [];
for(var i = 0; i < 1000; i++) {
  docs.push({ age: i, name: "ly" + i });
}
db.helloDoc.insertMany(docs);
EOF
```

---

## Верификация работы решения

### 1. Проверка через API-приложение
Откройте в браузере страницу [http://localhost:8080/](http://localhost:8080/). Вы должны увидеть JSON-ответ, в котором:
* `"mongo_topology_type"` равен `"Sharded"`.
* `"cache_enabled"` равен `true`.
* Внутри `"collections"` коллекция `"helloDoc"` показывает общее число документов равным `1000`.
* Внутри `"shards"` отображаются оба шарда (`shard1RS` и `shard2RS`), количество документов, которое распределилось на каждый из них (примерно по 500 на шард), а также количество реплик (равное `3`):
  ```json
  "shards": {
    "shard1RS": {
      "host": "shard1RS/shard1-1:27018,shard1-2:27018,shard1-3:27018",
      "count": 492,
      "replica_count": 3
    },
    "shard2RS": {
      "host": "shard2RS/shard2-1:27018,shard2-2:27018,shard2-3:27018",
      "count": 508,
      "replica_count": 3
    }
  }
  ```

### 2. Проверка работы кеширования
В приложении кеширование настроено для эндпоинта `/<collection_name>/users`. Первое обращение к этому эндпоинту обращается к MongoDB напрямую (в коде присутствует искусственная задержка `time.sleep(1)`). Повторные запросы обслуживаются из Redis.

Для проверки сделайте запросы к эндпоинту `http://localhost:8080/helloDoc/users`:
- **Первый запрос**: ~1039.13 мс (происходит обращение к БД)
- **Второй и последующие запросы**: ~5.57 мс (данные мгновенно считываются из кэша Redis, <100мс)

### 3. Прямая проверка количества документов в инстансах шардов
Запустите команды в терминале:

Для **shard1RS** (запрос к Primary):
```bash
docker compose exec -T shard1-1 mongosh --port 27018 --quiet <<EOF
use somedb
db.helloDoc.countDocuments()
EOF
```

Для **shard2RS** (запрос к Primary):
```bash
docker compose exec -T shard2-1 mongosh --port 27018 --quiet <<EOF
use somedb
db.helloDoc.countDocuments()
EOF
```

Сумма значений, возвращенных шардами, должна быть ровно `1000`.
