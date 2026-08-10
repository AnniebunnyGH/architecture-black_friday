# Шардирование MongoDB

Данный проект демонстрирует реализацию шардирования базы данных MongoDB с двумя шардами, сервером конфигурации и маршрутизатором `mongos`.

## Архитектура
* **pymongo_api**: Приложение на FastAPI, взаимодействующее с кластером через `mongos`.
* **mongos** (порт `27017`): Маршрутизатор запросов (Query Router).
* **configSrv** (порт `27019`): Сервер конфигурации (хранит метаданные кластера).
* **shard1** (порт `27018`): Первый шард.
* **shard2** (порт `27028` на хосте, `27018` внутри контейнера): Второй шард.

---

## Быстрый запуск (Автоматическая инициализация)

1. Запустите инфраструктуру из директории `mongo-sharding`:
   ```bash
   docker compose up -d
   ```

2. Выполните скрипт инициализации шардирования и наполнения СУБД данными:
   ```bash
   sh init-sharding.sh
   ```
   *(Скрипт автоматически настроит Replica Set для конфигурационного сервера и обоих шардов, подключит их к `mongos`, включит шардирование для базы `somedb` и коллекции `helloDoc`, после чего сгенерирует 1000 тестовых записей).*

---

## Пошаговая ручная инициализация

Если вы хотите выполнить все команды вручную, следуйте этой инструкции:

### 1. Запуск контейнеров
```bash
docker compose up -d
```

### 2. Инициализация Replica Set для Config Server
```bash
docker compose exec -T configSrv mongosh --port 27019 --quiet <<EOF
rs.initiate({
  _id: "configRS",
  configsvr: true,
  members: [{ _id: 0, host: "configSrv:27019" }]
})
EOF
```

### 3. Инициализация Replica Set для первого шарда (shard1)
```bash
docker compose exec -T shard1 mongosh --port 27018 --quiet <<EOF
rs.initiate({
  _id: "shard1RS",
  members: [{ _id: 0, host: "shard1:27018" }]
})
EOF
```

### 4. Инициализация Replica Set для второго шарда (shard2)
```bash
docker compose exec -T shard2 mongosh --port 27018 --quiet <<EOF
rs.initiate({
  _id: "shard2RS",
  members: [{ _id: 0, host: "shard2:27018" }]
})
EOF
```

*(Подождите 5-10 секунд, пока репликасеты выберут Primary-ноды).*

### 5. Подключение шардов к mongos
```bash
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
sh.addShard("shard1RS/shard1:27018")
sh.addShard("shard2RS/shard2:27018")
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
for(var i = 0; i < 1000; i++) {
  db.helloDoc.insertOne({ age: i, name: "ly" + i })
}
EOF
```

---

## Верификация работы решения

### 1. Проверка через API-приложение
Откройте в браузере страницу [http://localhost:8080/](http://localhost:8080/). Вы должны увидеть JSON-ответ, в котором:
* `"mongo_topology_type"` равен `"Sharded"`.
* Внутри `"collections"` коллекция `"helloDoc"` показывает общее число документов равным `1000`.
* Внутри `"shards"` отображаются оба шарда (`shard1RS` и `shard2RS`), а также количество документов, которое распределилось на каждый из них (примерно по 500 на шард):
  ```json
  "shards": {
    "shard1RS": {
      "host": "shard1RS/shard1:27018",
      "count": 498
    },
    "shard2RS": {
      "host": "shard2RS/shard2:27018",
      "count": 502
    }
  }
  ```

### 2. Прямая проверка количества документов в инстансах шардов
Запустите команды в терминале:

Для **shard1**:
```bash
docker compose exec -T shard1 mongosh --port 27018 --quiet <<EOF
use somedb
db.helloDoc.countDocuments()
EOF
```

Для **shard2**:
```bash
docker compose exec -T shard2 mongosh --port 27018 --quiet <<EOF
use somedb
db.helloDoc.countDocuments()
EOF
```

Сумма значений, возвращенных шардами, должна быть ровно `1000`.
