#!/bin/bash

get_ip() {
    docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$1" | head -1
}

CONFIG_IP=$(get_ip configSrv)
SHARD1_IP=$(get_ip shard1-a)
SHARD2_IP=$(get_ip shard2-a)
MONGOS_IP=$(get_ip mongos_router)

echo "Инициализация config server (IP: $CONFIG_IP)..."
docker exec configSrv mongosh --port 27017 --eval "
rs.initiate({
  _id: 'config_server',
  configsvr: true,
  members: [{ _id: 0, host: 'configSrv:27017' }]
})
"

echo ""
echo "Инициализация shard1 replica set (3 узла) (IP: $SHARD1_IP)..."
docker exec shard1-a mongosh --port 27018 --eval "
rs.initiate({
  _id: 'shard1',
  members: [
      { _id: 0, host: 'shard1-a:27018' },
      { _id: 1, host: 'shard1-b:27018' },
      { _id: 2, host: 'shard1-c:27018' }
  ]
})
"

echo ""
echo "Инициализация shard2 replica set (3 узла) (IP: $SHARD2_IP)..."
docker exec shard2-a mongosh --port 27019 --eval "
rs.initiate({
  _id: 'shard2',
  members: [
      { _id: 0, host: 'shard2-a:27019' },
      { _id: 1, host: 'shard2-b:27019' },
      { _id: 2, host: 'shard2-c:27019' }
  ]
})
"

echo ""
echo "Добавление шардов в роутер..."
sleep 5  # даём репликам стать primary
docker exec mongos_router mongosh --port 27020 --eval "
sh.addShard('shard1/shard1-a:27018,shard1-b:27018,shard1-c:27018');
sh.addShard('shard2/shard2-a:27019,shard2-b:27019,shard2-c:27019');
sh.enableSharding('somedb');
sh.shardCollection('somedb.helloDoc', { 'name': 'hashed' } );
"

echo ""
echo "Наполнение базы..."
docker exec mongos_router mongosh --port 27020 --eval "
db = db.getSiblingDB('somedb');
for (var i = 0; i < 2000; i++) {
    db.helloDoc.insertOne({ age: i, name: 'ly' + i });
}
"

echo ""
echo "Кластер инициализирован. Количество документов в helloDoc:"
docker exec mongos_router mongosh --port 27020 --eval "
db = db.getSiblingDB('somedb');
db.helloDoc.countDocuments()
"

echo ""
echo "Количество документов helloDoc на шарде shard1:"
docker exec shard1-a mongosh --port 27018 --eval "
db = db.getSiblingDB('somedb');
db.helloDoc.countDocuments()
"

echo ""
echo "Количество документов helloDoc на шарде shard2:"
docker exec shard2-a mongosh --port 27019 --eval "
db = db.getSiblingDB('somedb');
db.helloDoc.countDocuments()
"

read -p "Инициализация завершена. Нажмите Enter для выхода..."