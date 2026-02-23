# pymongo-api с шардированием на MongoDB

## Как запустить

Запускаем сборку и запуск контейнеров приложения и кластера MongoDB

```shell
docker compose up -d
```

Запускаем скрипт инициализации.

Скрипт произведет первичную настройку кластера MongoDB и наполнение базы данных.

```shell
./init-cluster.sh
```

## Как проверить

1) При верной конфигурации скрипт выдаст количество данных на разных шардах
   ```plaintext
   Кластер инициализирован. Количество документов в helloDoc:
   2000
   Количество документов helloDoc на шарде shard1:
   1008
   Количество документов helloDoc на шарде shard2:
   992

   ```

2. Выполните вызов CURL запроса, должен быть успешный ответ
```
   curl -X GET http://localhost:8080/helloDoc/count
   {"status":"OK","mongo_db":"somedb","items_count":2000}

```

3. Проверить работоспособность релпикации ...

Найти primary реплику используя команду
```
docker exec shard1-a mongosh --port 27018 --eval "db.isMaster().ismaster"
...
docker exec shard1-b mongosh --port 27018 --eval "db.isMaster().ismaster"
...
docker exec shard1-c mongosh --port 27018 --eval "db.isMaster().ismaster"
```
Та реплика которая вернет TRUE, она является primary репликой в этом шарде.

Выключаем контейнер `docker stop shard1-a`

Проверяем что следующая реплика стала primary
```text
docker exec shard1-b mongosh --port 27018 --eval "db.isMaster().ismaster"
 true
```

Делаем CURL запрос и убеждаемся что данные на месте
```text
curl -X GET http://localhost:8080/helloDoc/count
{"status":"OK","mongo_db":"somedb","items_count":2000}
```

## Завершение
Останавливаем все контейнеры с их удалением и удалением зависимых сущностей (networks, disks)
```text
docker compose down -v
```