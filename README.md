

# TgMq

Гемчик для реализации безумной идеи `SSH over Tg`. 

## Описание

Для работы канала нужно иметь два бота, добавленных в одну группу. 


## Уровень 1: Чат (просто канал между двумя пользователями)

Первый терминал:

```bash
$ bundle exec bin/tgmq --it "TOKEN1"  --ot "TOKEN2" -c "-123CHANNEL321"
```


Второй терминал (токены наоборот):

```bash
$ bundle exec bin/tgmq --ot "TOKEN1"  --it "TOKEN2" -c "-123CHANNEL321"
```

## Уровень 2: Передача файлов

Первый терминал:

```bash
$ sha256sum /tmp/test/ava2.jpg
59126d53d86012f06eb5d217d334e3003993a8652abfe73d2aa2479146637480  /tmp/test/ava2.jpg

$ time cat /tmp/test/ava2.jpg | bundle exec bin/tgmq -s --it "TOKEN1"  --ot "TOKEN2" -c "-123CHANNEL321"
Quitting gracefully...

real    2m22,793s
user    0m1,682s
sys     0m0,126s
```


Второй терминал (токены наоборот):

```bash
$ time bundle exec bin/tgmq -s --ot "TOKEN2  --it "TOKEN1" -c "-123CHANNEL321" | pv -ab > /tmp/test/received.jpg
Quitting gracefully...
66,5KiB ( 469  B/s)

real    2m24,958s
user    0m1,612s
sys     0m0,133s
```

## Уровень 3: SSH

Первый терминал:

```bash

$ bundle exec bin/tgmq -s --it "TOKEN1"  --ot "TOKEN2" -c "-123CHANNEL321"
Quitting gracefully...

real    2m22,793s
user    0m1,682s
sys     0m0,126s
```


Второй терминал (токены наоборот):

```bash
$ time bundle exec bin/tgmq -s --ot "TOKEN2  --it "TOKEN1" -c "-123CHANNEL321" | pv -ab > /tmp/test/received.jpg
Quitting gracefully...
66,5KiB ( 469  B/s)

real    2m24,958s
user    0m1,612s
sys     0m0,133s
```