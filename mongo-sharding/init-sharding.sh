#!/bin/bash

echo "=== Инициализация Replica Set для Config Server ==="
docker compose exec -T configSrv mongosh --port 27019 --quiet <<EOF
rs.initiate({
  _id: "configRS",
  configsvr: true,
  members: [{ _id: 0, host: "configSrv:27019" }]
})
EOF

echo "=== Инициализация Replica Set для Shard 1 ==="
docker compose exec -T shard1 mongosh --port 27018 --quiet <<EOF
rs.initiate({
  _id: "shard1RS",
  members: [{ _id: 0, host: "shard1:27018" }]
})
EOF

echo "=== Инициализация Replica Set для Shard 2 ==="
docker compose exec -T shard2 mongosh --port 27018 --quiet <<EOF
rs.initiate({
  _id: "shard2RS",
  members: [{ _id: 0, host: "shard2:27018" }]
})
EOF

echo "=== Ожидание инициализации репликасетов (10 секунд) ==="
sleep 10

echo "=== Подключение шардов к mongos ==="
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
sh.addShard("shard1RS/shard1:27018")
sh.addShard("shard2RS/shard2:27018")
EOF

echo "=== Включение шардирования для БД somedb и коллекции helloDoc ==="
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
sh.enableSharding("somedb")
sh.shardCollection("somedb.helloDoc", { name: "hashed" })
EOF

echo "=== Наполнение коллекции helloDoc тестовыми данными (1000 документов) ==="
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
use somedb
for(var i = 0; i < 1000; i++) {
  db.helloDoc.insertOne({ age: i, name: "ly" + i })
}
EOF

echo "=== Готово! Инициализация шардирования завершена успешно ==="
