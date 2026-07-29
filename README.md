# TgMq

Гемчик для реализации безумной идеи `SSH over Tg`.
Теперь ещё и `SSH over Max`.

> Для моего доклада "Бумные IT-идеи" https://github.com/kinnalru/rndsruby2026

## Описание

Для работы канала нужно иметь два бота, добавленных в одну группу.

Поддерживаются два транспорта:
- **telegram** — по умолчанию, через Telegram Bot API (`getUpdates`)
- **max** — через Max API (`updates`)

Выбор транспорта: `-t telegram` или `-t max`.

## Уровень 1: Чат (просто канал между двумя пользователями)

**Telegram**:

```bash
$ bundle exec bin/tgmq --it "TOKEN1" --ot "TOKEN2" -c "-123CHANNEL321"
```

```bash
$ bundle exec bin/tgmq --ot "TOKEN1" --it "TOKEN2" -c "-123CHANNEL321"
```

**Max** (токены наоборот, НЕ ТАК КАК в Telegram):

```bash
$ bundle exec bin/tgmq -t max --it "TOKEN1" --ot "TOKEN2" -c "12345"
```

```bash
$ bundle exec bin/tgmq -t max --it "TOKEN1" --ot "TOKEN2" -c "12345"
```


## Уровень 2: Передача файлов

**Telegram**:

```bash
$ sha256sum /tmp/test/ava2.jpg
59126d53d86012f06eb5d217d334e3003993a8652abfe73d2aa2479146637480  /tmp/test/ava2.jpg

$ time cat /tmp/test/ava2.jpg | bundle exec bin/tgmq -s --it "TOKEN1" --ot "TOKEN2" -c "-123CHANNEL321"
Quitting gracefully...

real    2m22,793s
user    0m1,682s
sys     0m0,126s
```

```bash
$ time bundle exec bin/tgmq -s --ot "TOKEN2" --it "TOKEN1" -c "-123CHANNEL321" | pv -ab > /tmp/test/received.jpg
Quitting gracefully...
66,5KiB ( 469  B/s)

real    2m24,958s
user    0m1,612s
sys     0m0,133s
```

**Max**:

```bash
$ time cat /tmp/test/ava2.jpg | bundle exec bin/tgmq -t max -s --it "TOKEN1" --ot "TOKEN2" -c "12345"
```

```bash
$ time bundle exec bin/tgmq -t max -s --it "TOKEN1" --ot "TOKEN2" -c "12345" | pv -ab > /tmp/test/received.jpg
```


## Уровень 3: SSH

**Telegram**:

Первый терминал:

```bash
$ bundle exec bin/tgmq -s --it "TOKEN1" --ot "TOKEN2" -c "-123CHANNEL321" -i 2222
```

SSH-клиент:

```bash
ssh root@localhost -p 2222
```

Второй терминал (токены наоборот) и SSH-сервер:

```bash
$ bundle exec bin/tgmq -s --ot "TOKEN2" --it "TOKEN1" -c "-123CHANNEL321" -o 22
```

**Max**:

```bash
$ bundle exec bin/tgmq -t max -s --it "TOKEN1" --ot "TOKEN2" -c "12345" -i 2222
```

```bash
$ bundle exec bin/tgmq -t max -s --it "TOKEN1" --ot "TOKEN2" -c "12345" -o 22
```
