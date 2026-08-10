#!/bin/bash

echo "=== Инициализация Replica Set для Config Server ==="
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

echo "=== Инициализация Replica Set для Shard 1 ==="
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

echo "=== Инициализация Replica Set для Shard 2 ==="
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

echo "=== Ожидание инициализации репликасетов (15 секунд) ==="
sleep 15

echo "=== Подключение шардов к mongos ==="
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
sh.addShard("shard1RS/shard1-1:27018,shard1-2:27018,shard1-3:27018")
sh.addShard("shard2RS/shard2-1:27018,shard2-2:27018,shard2-3:27018")
EOF

echo "=== Включение шардирования для БД somedb и коллекции helloDoc ==="
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
sh.enableSharding("somedb")
sh.shardCollection("somedb.helloDoc", { name: "hashed" })
EOF

echo "=== Наполнение коллекции helloDoc тестовыми данными (1000 документов) ==="
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
use somedb
var docs = [];
for(var i = 0; i < 1000; i++) {
  docs.push({ age: i, name: "ly" + i });
}
db.helloDoc.insertMany(docs);
EOF

echo "=== Готово! Инициализация репликации и шардирования завершена успешно ==="
