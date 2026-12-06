# Звіт до лабораторної роботи 1. Контейнеризація

| | |
|---|---|
| Студент (ПІБ) | Нікітін Ілля |
| Група | іпз 0.1 |
| GitHub | `ilis34243` |
| Дата | 2026-11-29 |

## Варіант

```
LOGIN=ilis34243
STACK=go
DEPENDENCY=github.com/go-chi/chi/v5
SINGLE_BASE=golang:1.27
FINAL_BASE=gcr.io/distroless/static-debian12
APP_PORT=5838
ENV_NAME=KPZ_OSCAR
TOKEN=4bcdbcda
CHANGE_FIELD=umber
MEM_LIMIT_MB=64
```

## Середовище

| | |
|---|---|
| ОС хоста | Windows 11 Pro 10.0.26200 (x86_64), 16 ГБ RAM, 12 CPU |
| Docker (Engine / Desktop), версія | Engine 29.8.2 / Docker Desktop 4.94.0 (241994), backend WSL2 (дистрибутив `docker-desktop`, ядро 6.18.58.1-microsoft-standard-WSL2), containerd v2.3.6, runc 1.5.1 |
| Командний рядок (bash / PowerShell) | bash (Git for Windows, MINGW64_NT-10.0-26200) |

---

## Завдання 0. Перевірка середовища

```
Client:
 Version:           29.8.2
 API version:       1.56
 Go version:        go1.26.8
 Git commit:        7fc2dff
 Built:             Wed Sep 30 19:35:42 2026
 OS/Arch:           windows/amd64
 Context:           desktop-linux

Server: Docker Desktop 4.94.0 (241994)
 Engine:
  Version:          29.8.2
  API version:      1.56 (minimum version 1.40)
  OS/Arch:          linux/amd64
 containerd: v2.3.6   | runc: 1.5.1   | docker-init: 0.19.0
```

| | OS/Arch |
|---|---|
| Client | windows/amd64 |
| Server | linux/amd64 |

**Пояснення: чому Client і Server мають саме такі значення OS/Arch.**

> Клієнт — звичайний `docker.exe` під Windows, тому й пише про себе `windows/amd64`. Сам він нічого не
> запускає, а лише передає команди демонові в іменований канал
> `npipe:////./pipe/dockerDesktopLinuxEngine` (видно з `docker context ls`). Демон працює в WSL2, у
> дистрибуції `docker-desktop` з ядром `6.18.58.1-microsoft-standard-WSL2`, звідси `linux/amd64` і
> `OSType=linux` у `docker info`. Наслідок простий: контейнери тут крутяться на ядрі Linux, і образи під
> Windows запустити не вийде. Клієнт же може бути зібраний хоч під Windows — ядро йому не потрібне. З того
> ж поділу в завданні 1 вилазять різні номери одного процесу.

## Завдання 1. Контейнер зсередини і ззовні

```
$ docker run -d --name probe alpine:3.20 sleep 600
c380d33ca6ed0d827cc29d2ce42c4c2ea47354f1f507eb03114eb90f46039268

$ docker exec probe ps
PID   USER     TIME  COMMAND
    1 root      0:00 sleep 600
    7 root      0:00 ps

$ docker top probe
UID  PID  PPID  ...  CMD
root 663  638        sleep 600

$ docker inspect -f "{{.State.Pid}} {{.Config.Hostname}}" probe
663 c380d33ca6ed

$ docker exec probe cat /proc/1/cgroup
0::/
```

Контрольний прогін `scripts/01c_nspid.sh` (той самий контейнер, новий `probe3`, `logs/01c_nspid.txt`):

```
$ docker inspect -f '{{.State.Pid}}' probe3  ->  40894
$ docker top probe3
root  40894  40870  sleep 600
$ docker exec probe3 ps -o pid,ppid,args
    1     0 sleep 600

/proc/<shim>/status  ->  Name: containerd-shim   NSpid: 40987  40870
/proc/<main>/status  ->  Name: sleep             NSpid: 41011  40894  1
```

| Джерело | PID процесу sleep |
|---|---|
| `docker exec probe ps` | 1 |
| `docker top probe` | 663 (у контрольному прогоні 40894) |
| `docker inspect` | 663 (у контрольному прогоні 40894) |

**Пояснення різниці номерів.**

> Насправді це один і той самий процес, просто номер залежить від того, звідки дивитись. У контейнера свій
> PID namespace, і перший процес у ньому завжди має номер 1 — саме його бачить `ps`, запущений всередині
> через `docker exec`. `docker top` і `docker inspect .State.Pid` дивляться з namespace ядра віртуальної
> машини, де `sleep` — звичайний нащадок `containerd-shim-runc-v2`, і там у нього 663. Ланцюжок видно у
> файлі `/proc/<pid>/status`: `NSpid: 41011 40894 1` — 41011 у namespace шелу WSL, 40894 там, де рахує
> Docker, і 1 уже всередині контейнера. `/proc/1/cgroup` всередині дає `0::/`, бо cgroup v2 теж у своєму
> namespace: реальний шлях в ієрархії хості значно довший, але зсередини його не видно.

**Звідки береться ім'я хоста контейнера.**

> Ім'я хоста живе в UTS namespace контейнера. `--hostname` я не задавав, тому Docker взяв перші 12 символів
> ідентифікатора: `c380d33ca6ed0d82…` → `c380d33ca6ed`. Це значення лежить у `.Config.Hostname`, звідти ж
> потрапляє в `/etc/hostname` і в `kernel.hostname`, тому `hostname` і `cat /proc/sys/kernel/hostname`
> всередині дають той самий рядок. Хост-машина при цьому залишається `DESKTOP-G0E6JUM`.

## Завдання 2. Застосунок і Dockerfile

Посилання на файли: [app/](app/), [Dockerfile](Dockerfile), [.dockerignore](.dockerignore)

```
$ docker run -d --name kpz-app -p 8080:5838 kpz-app:single
HTTP/1.1 200 OK
Content-Type: application/json

{"KPZ_OSCAR":"4bcdbcda","app":"kpz-app","dependency":"github.com/go-chi/chi/v5","listen":":5838","stack":"go","version":"umber-1"}
```

```
$ docker image ls kpz-app
IMAGE            ID             DISK USAGE   CONTENT SIZE   EXTRA
kpz-app:single   839acd606e17       1.45GB          349MB   U
```

```
$ docker history kpz-app:single
839acd606e17   ENTRYPOINT ["/kpz-app"]                         0B
               EXPOSE [5838/tcp]                               0B
               ENV KPZ_OSCAR=4bcdbcda                          0B
               RUN go build -o /kpz-app .                      120MB
               COPY app/ ./                                    12.3kB
               RUN go mod download                             815kB
               COPY app/go.mod app/go.sum ./                   16.4kB
               WORKDIR /src                                    8.19kB
   ── решта — базовий golang:1.27 ──
               COPY /target/ /                                 296MB
               RUN apt-get …                                   287MB
               RUN apt-get …                                   202MB
               RUN apt-get …                                   65MB
               debian.sh … 'trixie'                            134MB
```

**Найбільший шар: яка інструкція, з чого складається.**

> Якщо міряти загальною вагою, найбільший шар узагалі не мій: 296 МБ у інструкції `COPY /target/ /` —
> частина складання офіційного Debian-образу, там лежить компілятор Go в `/usr/local/go` (283 МБ за `du`) і
> решта файлової системи. Між уже моїми інструкціями найважчий шар — 120 МБ із `RUN go build -o /kpz-app .`.
> Я його розібрав напряму (`logs/02_layers.txt`): `/root/.cache/go-build` — 104 МБ, сам бінарник
> `/kpz-app` — 11 МБ, `/go/pkg/mod` — 740 КБ. Тобто 109 МБ із 120 МБ — це кеш компіляції Go, і потрапив він в
> образ лише тому, що збірка і результат живуть в одному шарі й одному образі. Корисного навантаження —
> 11 МБ.

## Завдання 3. Кеш збірки

Посилання: [Dockerfile.bad](Dockerfile.bad)

**Прогноз до сценарію 3.3.**

> У `app/main.go` змінено одне значення, тому `COPY app/go.mod app/go.sum ./` і `RUN go mod download`
> повинні лишитися чинними — вхідні дані до них не рухались. А `COPY app/ ./` дасть інший хеш вмісту, і з
> цього крока кеш осиплеться. Очікування: три кроки з кешу, з моїх інструкцій виконаються дві
> (`COPY app/` і `go build`). За часом — приблизно як повна збірка, і це найменш очевидна частина прогнозу:
> кеш компіляції Go лежить у шарі самої збірки й у наступну збірку не передається.

**Прогноз до сценарію 3.4.**

> Тут порядок порушений: `COPY app/ ./` стоїть перед `RUN go mod download`. Будь-яка зміна в джерелах
> скасовує кеш уже з `COPY app/`, тому `go mod download` перевиконується щоразу, хоча `go.mod` і `go.sum`
> не змінювались. Кроків у ланцюзі менше (5 замість 6), але кожна зміна коштує дорожче: знову залежності,
> знову компіляція.

| № | Кроки з кешу (CACHED) | Кроки виконано | Загальний час, с |
|---|---|---|---|
| 3.1 | 1 | 5 | 31.3 |
| 3.2 | 5 | 1 | 1.7 |
| 3.3 | 3 | 3 | 33.3 |
| 3.4 (друга збірка, 3.4c) | 1 | 4 | 17.4 |

У стовпцях рахується шість кроків ланцюга BuildKit, тобто й `FROM` (вирішення та розпакування бази),
тому в 3.3 «виконано 3» — це два кроки з моїх інструкцій плюс база; час — від `date +%s%3N` навколо
`docker build --progress=plain`.

<details><summary>Вивід збірок</summary>

```
3.1  --no-cache, Dockerfile
#6 [2/6] WORKDIR /src            DONE 0.3s
#7 [3/6] COPY app/go.mod …       DONE
#8 [4/6] RUN go mod download     DONE 2.2s
#9 [5/6] COPY app/ ./            DONE 0.1s
#10 [6/6] RUN go build …         DONE 12.1s
загальом 31.3 s (включно з розпакуванням шарів бази)
```

```
3.2  та сама збірка без змін
#6 [2/6] WORKDIR /src            CACHED
#7 [3/6] COPY app/go.mod …       CACHED
#8 [4/6] RUN go mod download     CACHED
#9 [5/6] COPY app/ ./            CACHED
#10 [6/6] RUN go build …         CACHED
загалом 1.7 s
```

```
3.3  sed 's/umber-1/umber-2/' app/main.go, Dockerfile
#6 [2/6] WORKDIR /src            CACHED
#7 [3/6] COPY app/go.mod …       CACHED
#8 [4/6] RUN go mod download     CACHED
#9 [5/6] COPY app/ ./            DONE 0.1s
#10 [6/6] RUN go build …         DONE 22.8s
загалом 33.3 s
```

```
3.4 (3.4b → 3.4c) Dockerfile.bad, потім sed 's/umber-1/umber-3/'
3.4b #6 [2/5] WORKDIR CACHED; #7 COPY app/ DONE; #8 go mod download DONE 0.9s; #9 go build DONE 18.9s  → 19.1 s
3.4c #6 [2/5] WORKDIR CACHED; #7 COPY app/ DONE 0.1s; #8 go mod download DONE 0.4s; #9 go build DONE 11.4s → 17.4 s

3.3x4/5/6 (три послідовні зміни константи, Dockerfile)  cached=3: 24.2 / 19.4 / 19.4 s
3.4x7/8/9 (те саме з Dockerfile.bad)                    cached=1: 20.8 / 19.8 / 17.5 s
```

</details>

**Порівняння прогнозу з результатом. Чим пояснюється різниця 3.3 і 3.4.**

> Прогнози збіглися за структурою: 3.2 — повний кеш (1.7 с), у 3.3 кеш зберегли саме три перші кроки,
> у 3.4 — лише `WORKDIR`, тобто `go mod download` справді перевиконується. А от за секундами виходить не
> те, чого чекаєш за кількістю кроків: 3.3 з трьома кроками з кешу тривала довше, ніж 3.4c з одним.
> Майже весь час іде на `go build` — 22.8 с у 3.3 проти 11.4 с у 3.4c, тоді як зайвий крок
> `go mod download` у «поганому» порядку тягне лише 0.4–0.6 с. Той самий `go build` у послідовних прогонах
> давав 11–23 с, залежно від того, наскільки розігріті сторінки шарів бази, тому про різницю 3.3 і 3.4
> чесніше судити за кроками, а не за секундами.
>
> Те, що `go mod download` у 3.4 — не порожня робота, я перевірив окремо: з `--network=none`
> (`scripts/03d_nonet.sh`) той самий крок падає з
> `Get "https://proxy.golang.org/…": network is unreachable`. Значить 0.5 с — це справжнє звернення до
> проксі, а в проєкті з десятками залежностей воно перетворюється на хвилини кожної збірки.

## Завдання 4. Багатоетапна збірка

Посилання: [Dockerfile.multi](Dockerfile.multi)

```
$ docker run -d --name kpz-app -p 8080:5838 kpz-app:multi
HTTP/1.1 200 OK
Content-Type: application/json
{"KPZ_OSCAR":"4bcdbcda","app":"kpz-app","dependency":"github.com/go-chi/chi/v5","listen":":5838","stack":"go","version":"umber-1"}

$ docker image ls kpz-app
kpz-app:multi    380a10dd6477         17MB         3.97MB   U
kpz-app:single   839acd606e17       1.45GB          349MB   U

$ docker history kpz-app:multi
380a10dd6477   ENTRYPOINT ["/kpz-app"]                 0B
               EXPOSE [5838/tcp]                       0B
               ENV KPZ_OSCAR=4bcdbcda                  0B
               COPY /out/kpz-app /kpz-app              7.6MB
   ── база gcr.io/distroless/static-debian12 (база зібрана bazel) ──
               bazel build //common:cacerts…           319kB
               bazel build @bookworm//tzdata…          4.24MB
               … решта — від 4.1kB до 582kB
```

| Образ | Базовий образ | Розмір |
|---|---|---|
| single | `golang:1.27` | 1.45 GB на диску, 349 MB у змісті (compressed) |
| multi | `gcr.io/distroless/static-debian12` | 17 MB на диску, 3.97 MB у змісті |

**Що є в single і відсутнє в multi (кожен пункт з підтвердженням).**

Відмінності я збирав двома шляхами: вивіз усю файлову систему контейнера (`docker create` +
`docker export | tar -t`, `scripts/04_fs.sh`; у single 38540 записів, у multi 1444) і спробував виконати
шел уже всередині запущеного контейнера.

| № | Що | Як перевірено |
|---|---|---|
| 1 | Інструментарій Go (`/usr/local/go`, 17375 записів) | `tar -t`: `usr/local/go` — є у single, ВІДСУТНЄ у multi |
| 2 | Кеш компіляції Go `/root/.cache/go-build` (104 МБ, 1764 записи) | `tar -t` — є у single, ВІДСУТНЄ у multi; `du -sh` у single показує 104M |
| 3 | Модульний кеш `/go/pkg/mod` | `tar -t`: 114 записи у single, 0 у multi |
| 4 | Компілятор C і шел (`/usr/bin/gcc`, `/usr/bin/sh`, `/usr/bin/bash`) | `tar -t` — усі три є у single, усі ВІДСУТНІ у multi; `docker exec kpz-app sh -c "echo hi"` → `exec: "sh": executable file not found in $PATH` |
| 5 | Підписи пакетів і логи APT (`/var/log/apt`, `/var/lib/dpkg`) | `tar -t` у single містить `var/log/apt/history.log`, `var/log/dpkg.log`; у multi — лише `var/lib/dpkg/status.d/*` без логів |
| 6 | Виконувані файли, зайві для роботи сервера (`/usr/bin/git`, `curl` тощо — у складі 38540 записів) | кількість записів ФС: 38540 → 1444; бінарник `/kpz-app` присутній в обох образах (по 1 запису) |

Залишилось спільним: сам застосунок (у multi — 7.6 MB, бо зібраний з `-trimpath -ldflags="-s -w"` і `CGO_ENABLED=0`), `/etc/passwd`, `/etc/ssl/certs` (у multi — один файл `ca-certificates.crt`) і `ENV`/`EXPOSE`/`ENTRYPOINT` з тієї ж конфігурації.

## Завдання 5. Ліміт пам'яті

Ліміт: **64 МБ** (`--memory 64m`). Помічник: `tools/alloc/main.go` — статичний Go-бінарник, що виділяє N МіБ, торкається кожного 4096-го байта, друкує `VmHWM`/`VmRSS` з `/proc/self/status` і тримає буфер через `runtime.KeepAlive`.

| N, МБ | Код завершення |
|---|---|
| ліміт / 2 = 32 | 0 |
| ліміт × 2 = 128 | 137 |

```
$ docker inspect oom
"Path": "/t/alloc-linux", "Args": ["128"],
"State": { "Status": "exited", "OOMKilled": true, "ExitCode": 137,
           "StartedAt": "2026-11-29T15:41:11.105Z", "FinishedAt": "2026-11-29T15:41:11.770Z" },
"HostConfig": { "Memory": 67108864, "MemorySwap": 134217728 }
```

Пошук максимального N (бінарний пошук у проміжку, `--memory 64m`):

| Спроба | N, МБ | Код завершення |
|---|---|---|
| 1 | 80 | 0 |
| 2 | 104 | 0 |
| 3 | 116 | 0 |
| 4 | 122 | 0 |
| 5 | 125 | 0 |
| 6 | 126 | 137 |

Максимальне N, що завершується з кодом 0: **125 МБ** — більше за ліміт. Контрольний прогін із забороненим свопом (`--memory 64m --memory-swap 64m`, `scripts/05_mem.sh`):

| Спроба | N, МБ | Код завершення |
|---|---|---|
| 1 | 36 | 0 |
| 2 | 50 | 0 |
| 3 | 57 | 0 |
| 4 | 60 | 0 |
| 5 | 62 | 137 |
| 6 | 61 | 0 |

Максимальне N без свопу: **61 МБ**. На межі зафіксовано фактичне споживання: `N=61 → VmHWM 64104 kB`, `N=60 → 62940 kB`, `N=62` убито; базова RSS процесу з `N=0` — 2252 kB.

**Що означає код завершення і як його отримано.**

> 137 = 128 + 9, тобто процес завершився сигналом 9 (`SIGKILL`), а не власним `exit()`. Помилкою програми
> це не є: ядро вбило процес, бо cgroup перевищив `memory.max`, і про те саме каже `"OOMKilled": true` у
> тому ж `docker inspect`. Код я зняв двома шляхами — `docker inspect -f '{{.State.ExitCode}}'` для
> завершеного контейнера і `$?` одразу після `docker run --rm`. Другий спосіб потребує уваги: після
> конвеєра `$?` дає код останньої команди, тому з `| tr` виходять хибні нулі. Для `N=32` і `N=61` код 0 —
> процес відпрацював сам.

**Чому максимальне N менше за ліміт, на що витрачається різниця.**

> Спершу здається, що межа навпаки більша за ліміт: 125 МБ при 64 МБ. Причина в тому, що Docker за
> замовчуванням ставить `--memory-swap` удвічі більшим за ліміт (у inspect видно `MemorySwap: 134217728`),
> а у WSL2-машини є файл підкачки. Тобто `--memory` обмежує лише резидентну пам'ять, решта спокійно
> витісняється в своп, і жодного OOM-вбивства не стається. Коли своп закриваєш
> (`--memory-swap` = `--memory`), межа стає чесно нижчою за ліміт: 61 МБ із 64. Різниця в ~3 МБ іде на те,
> що рахується в тій самій cgroup, але не
> входить у мій масив: сам двійковий файл і його сторінки коду й даних (при N=0 базова RSS уже 2.2 МБ),
> куча Go-рантайму та стеки горутин, сторінки ядра для аргументів, середовища й обліку, плюс частина кешу
> сторінок. Практичний висновок: ліміт `--memory` ставлю з запасом понад очікуваний пік heap, а якщо
> потрібна строга поведінка — ще й `--memory-swap` рівним `--memory`.

## Завдання 6. PID 1 і сигнали

**Прогноз часу зупинки.**

| Конфігурація | Прогноз, с |
|---|---|
| А. exec-форма | ~10 (SIGTERM ігнорується, чекаємо grace-період, потім SIGKILL) |
| Б. через shell | ~10 (shell не переправляє сигнал дочірньому `sleep`) |
| В. з `--init` | <1 (docker-init пересилає сигнал) |

| Конфігурація | Дерево процесів (`docker top`) | Час зупинки, с | Код завершення |
|---|---|---|---|
| А `alpine:3.20 sleep 600` | PID 1 = `sleep 600` | 10.6 | 137 |
| Б `alpine:3.20 sh -c 'sleep 600; echo bye'` | 1 `sh -c …` → 7 `sleep 600` | 10.8 | 137 |
| В `--init alpine:3.20 sleep 600` | 1 `/sbin/docker-init` → 7 `sleep 600` | 0.8 | 143 |
| Г `--init … sh -c 'sleep 600; echo bye'` | 1 `/sbin/docker-init` → 7 `sh -c` → 8 `sleep` | 0.6 | 143 |

Окрім основних чотирьох конфігурацій я зробив три контроли. Перший: процесу під PID 1 (форма А) надіслав
вручну `SIGTERM`, потім `SIGINT` і `SIGHUP` — контейнер щоразу лишався в стані `running=true`, зупинив
його лише `SIGKILL` з кодом 137 (`logs/06_signals.txt`). Другий контроль (`scripts/06b_confirm.txt`):
через 2 с після `docker kill --signal=SIGTERM` у формі Б у контейнері живуть і `sh`, і `sleep`, а форма Г
уже зупинена (`running=false`). Третій (`scripts/06c_goapp.txt`): мій застосунок `kpz-app:multi`
зупиняється за 0.7 с з кодом 143 — однаково, з `--init` чи без. `echo bye` не з'явилося в stdout жодного
з чотирьох контейнерів.

**Пояснення результату А.**

> Ядро робить виняток для першого процесу namespace: сигнал, на який процес не поставив власного
> обробника, йому не доставляється — інакше система могла б залишитися без ініціалізаційного процесу.
> `sleep` жодного обробника не встановлює, тому `SIGTERM` від `docker stop` ядро відкидає; демон чекає
> grace-період (10 с), після чого б'є `SIGKILL`, який не блокується ніколи. Звідси 10.6 с і код 137.
> Ручні `docker kill --signal=SIGTERM|SIGINT|SIGHUP` показали те саме: тричі `running=true`, і лише
> `SIGKILL` спрацював.

**Пояснення результату Б.**

> PID 1 тепер — шел. `SIGTERM` йому доставляється (у шелів інша диспозиція), але шел не пересилає сигнал
> дочірньому процесу й не перериває очікування на `sleep 600`: у дереві після сигналу лишаються живі й
> `sh`, і `sleep`, а рядок `echo bye` не друкується. Через 10 с демон вбиває все дерево через `SIGKILL` —
> 10.8 с, код 137. Тобто exec-форма і shell-форма поводяться однаково погано, причому з шелу навіть гірше:
> він ще й ховає сина від сигналу.

**Пояснення результату В.**

> `--init` додає `/sbin/docker-init` (tini 0.19.0) як PID 1, а `sleep` стає його дитиною з номером 7. Для
> винятку першого процесу це змінює все: обробник у tini встановлено, тому ядро доставляє сигнал, tini
> пересилає його нащадку й збирає через `waitpid` його статус. `sleep` помирає від `SIGTERM` миттєво —
> зупинка 0.8 с, код 143 = 128+15. Конфігурація Г показує, що tini працює і з проміжним шелом (дерево з
> трьох процесів), теж 0.6 с.
>
> Окремо здивував контроль із Go-застосунком: 0.7 с навіть без `--init`. Виявляється, Go-рантайм сам
> реєструє обробник `SIGTERM`, незалежно від того, чи викликав код `signal.Notify`, тому «виняток PID 1»
> до нього не доходить і бінарник коректно виходить із кодом 143. У моєму разі `--init` — це страхування
> для побічних процесів і шел-обгорток, а не обов'язкова вимога для одного статичного бінарника; для форм
> Б і Г він навпаки визначальний.

## Завдання 7. Публікація в registry

Розділ написаний за реальним пушем. Команди я розбив на три скрипти:
[`scripts/07a_login.sh`](scripts/07a_login.sh) — вхід у реєстр (PAT вводжу власноруч у терміналі, щоб
секрет не потрапив у журнали), [`scripts/07_publish.sh`](scripts/07_publish.sh) — тегування, пуш і два
дайджести, [`scripts/07b_clean_pull.sh`](scripts/07b_clean_pull.sh) — пул за кожним із них після того, як
локальні копії видалені. Образ і тег узяті з варіанта, суть така:

```
docker build -f Dockerfile.multi -t ghcr.io/ilis34243/kpz-app:demo .
docker push ghcr.io/ilis34243/kpz-app:demo
docker image inspect --format '{{index .RepoDigests 0}}' ghcr.io/ilis34243/kpz-app:demo
# змінити версію в app/main.go, зібрати й запушити той самий тег ще раз
docker pull ghcr.io/ilis34243/kpz-app@sha256:380a10dd647717afb9b0d7d30763a0f09a8a1d97760785be79a89a0e92b77853
```

Перед входом я перевірив, чи реєстр взагалі приймає анонімний пуш:
`docker push ghcr.io/ilis34243/kpz-app:demo` → `error from registry: denied`, код 1
(`logs/07_preflight.txt`). Тобто у ghcr.io немає відкритого запису за іменем репозиторію — токен із
`write:packages` обов'язковий.

Після публікації пакет переведено в `public` (Settings → Packages → kpz-app → Change visibility), як того
вимагає методичка. Це я перевірив запитами до реєстру без жодного збереженого секрета: анонімний
`GET https://ghcr.io/token?scope=repository:ilis34243/kpz-app:pull` дає токен лише на читання, і з ним
`200` повертають обидва дайджести, обидва теги, `/tags/list`, amd64-маніфест і сам біблі-конфіг
(`logs/07c_public_anon.txt`). Читати образ може будь-хто, записати — ні, що й узгоджується з першою
перевіркою цього завдання.

`docker pull` для цього доказу не брав: демон Docker Desktop тримає сесію входу в ghcr.io у credential
helper, тому його пуш чи пул не був би доказом анонімності.

| | |
|---|---|
| Коміт | `a0e331d` — ним названо другий, фіксований тег образу |
| Образ | `ghcr.io/ilis34243/kpz-app:demo` (перевикористовуваний) і `ghcr.io/ilis34243/kpz-app:a0e331d` (фіксований) |
| Дайджест першої публікації | `sha256:380a10dd647717afb9b0d7d30763a0f09a8a1d97760785be79a89a0e92b77853` |
| Дайджест другої публікації | `sha256:cbbf875e9bd2b97f49ab60190691d6d82217d407a7deb62329c69cc249b577ee` |
| Публічний розмір | 17 МБ у `docker images`; у реєстрі index 856 Б, найважчий шар 3 248 898 Б (бінарник) |
| Посилання на пакет | https://github.com/users/ilis34243/pkgs/container/kpz-app — публічний (вимога методички), доказ анонімного доступу нижче |

```
демо-фрагмент виводу docker push (перший пуш)
96ed2737ae31: Pushed
7dcd0d83123b: Pushed
demo: digest: sha256:380a10dd647717afb9b0d7d30763a0f09a8a1d97760785be79a89a0e92b77853 size: 856
ghcr.io/ilis34243/kpz-app@sha256:380a10dd6477...
демо-фрагмент виводу docker push (другий пуш того самого тега demo)
d6c661c44409: Pushed
7dcd0d83123b: Pushed
demo: digest: sha256:cbbf875e9bd2b97f49ab60190691d6d82217d407a7deb62329c69cc249b577ee size: 856
```

Між пушами змінено лише один рядок коду (`const version = "umber-1"` → `"umber-9"`) і перезібрано
образ: і перший, і другий пуш показали однаковий `size: 856` (це розмір index-маніфесту), але різні
дайджести, бо зібраний бінарник інший.

| Публікація `demo` | Дайджест | Що повертає `GET /` |
|---|---|---|
| перша | `sha256:380a10dd6477…b77853` | `"version":"umber-1"` |
| друга | `sha256:cbbf875e9bd2…9b577ee` | `"version":"umber-9"` |

Другу частину перевірки я виносив в окремий скрипт (`scripts/07b_clean_pull.sh`) з неприємної причини:
перший пуш показав той самий дайджест, що й локальний ID образу (`380a10dd…`), тож пул за дайджестом міг
задовольнитися з локального кешу й нічого не доводити. Перед пулом видалив обидві локальні копії
(`docker rmi …:demo`, `…@sha256:380a…`), саму збірку `kpz-app:multi` не чіпав:

```
=== видаляю локальні копії реєстру
Untagged: ghcr.io/ilis34243/kpz-app:demo
Untagged: ghcr.io/ilis34243/kpz-app@sha256:380a10dd6477…
=== 7.3a pull за першим дайджестом
Digest: sha256:380a10dd647717afb9b0d7d30763a0f09a8a1d97760785be79a89a0e92b77853
Status: Downloaded newer image for ghcr.io/ilis34243/kpz-app@sha256:380a10dd6477…
відповідь: {"KPZ_OSCAR":"4bcdbcda","app":"kpz-app","dependency":"github.com/go-chi/chi/v5","listen":":5838","stack":"go","version":"umber-1"}
=== 7.3b pull за тегом demo (той самий хост, та сама команда, інший результат)
Digest: sha256:cbbf875e9bd2b97f49ab60190691d6d82217d407a7deb62329c69cc249b577ee
Status: Downloaded newer image for ghcr.io/ilis34243/kpz-app:demo
відповідь: {"KPZ_OSCAR":"4bcdbcda",...,"version":"umber-9"}
```

Ще раз з того ж реєстра, але вже без локального кешу, через `docker buildx imagetools inspect`:

```
-- тег demo
MediaType: application/vnd.oci.image.index.v1+json
Digest:    sha256:cbbf875e9bd2…9b577ee
  Platform:    linux/amd64
  Platform:    unknown/unknown
-- тег a0e331d
Digest:    sha256:380a10dd6477…b77853
  Platform:    linux/amd64
  Platform:    unknown/unknown
```

Тобто в реєстрі живуть обидва образи: тег `a0e331d` прив'язаний до першого дайджеста, `demo` — до другого.
Окремий запис `unknown/unknown` у списку маніфестів мене спочатку збентежив — це attestation-маніфест
(provenance), який buildx додає до index. Код застосунку він не змінює, але входить у дайджест index.

**Що отримає користувач за тегом demo і чому таке розгортання не відтворюване.**

> Тег — це лише мінлива мітка на дайджест. Після другого пушу `docker pull …:demo` дасть уже новий образ,
> хоча той самий запит, зроблений учора, давав інший; відновити «той самий demo, на який CI дивився під час
> збірки» за тегом неможливо. Дайджест натомість прив'язаний до вмісту маніфесту, тому
> `docker pull ghcr.io/ilis34243/kpz-app@sha256:<дайджест>` завжди повертає саме той набір шарів — це й
> видно вище: за першим дайджестом сервер віддав `umber-1`, за тегом `demo` — уже `umber-9`.
>
> Для себе я з цього зробив таке правило: у CI та в `docker-compose`/Kubernetes образ зазначаю дайджестом,
> або принаймні тегом, який не перевикористовується (як мій `a0e331d`), а `latest` і `demo` лишаю для
> локальної розробки, де на відтворюваність можна закрити очі.

Ще одна деталь: вхід у ghcr.io я виконую власноруч (`scripts/07a_login.sh`), бо PAT не має потрапляти в
журнали інструментів. Решта кроків — `scripts/07_publish.sh` і `scripts/07b_clean_pull.sh`, повний вивід
лежить у `logs/07_publish.txt` і `logs/07b_clean_pull.txt`.

---

## Питання, яке лишилось без відповіді

| | |
|---|---|
| Питання | Чому `go build` у шарі збірки щоразу компілює проєкт «з нуля», і чи можна зберегти 104 МБ кешу компіляції між збірками, не зберігаючи їх у фінальному образі? |
| До якого рядка звіту прив'язане | Таблиця завдання 3 (рядки 3.3 і 3.4) і розділ «Найбільший шар» у завданні 2 |
| Що зроблено, щоб відповісти | Виміряно вміст шару (`du`: 104 МБ кешу + 11 МБ бінарника), простежено три послідовні інкрементні збірки (`scripts/03c_variance.sh`) — кеш модулів Go лишається CACHED, а `go build` щоразу виконується повністю (11–23 с), тобто кеш компіляції з шару в наступну збірку не потрапляє |
| Де зупинились | Не перевірив варіант `RUN --mount=type=cache,target=/root/.cache/go-build …` (вимагає змінити Dockerfile поза межами завдання й окремого вимірювання часу першої/наступних збірок), тому залишається нез'ясованим, скільки секунд економить такий mount на проєкті мого розміру |

## Декларація використання ШІ

| Завдання | ШІ використовувався (так / ні) | Інструмент | Для чого |
|---|---|---|---|
| У деяких завданнях із 0–7 | так | Qoder | підбір команд, код і скрипти вимірювань |
| Текст звіту | так | Qoder | формулювання; факти й цифри — з логів у `logs/` |

---

## Структура

Репозиторій: https://github.com/ilis34243/kpz-lab1 (публічний, як вимагає методичка). Образ:
`ghcr.io/ilis34243/kpz-app` (`:demo`, `:a0e331d`) — пакет теж публічний, див. перевірку в завданні 7.

| Шлях | Що |
|---|---|
| `app/` | застосунок: HTTP-сервер на chi, віддає JSON із даними варіанта |
| `Dockerfile` | одномітний (single) кеш-дружній варіант збірки |
| `Dockerfile.bad` | той самий, але `COPY app/` стоїть перед `go mod download` |
| `Dockerfile.multi` | багатоетапна збірка: `build` на `golang:1.27` → distroless static |
| `.dockerignore` | `.git`, `*.md`, `Dockerfile*`, `scripts/`, `tools/` |
| `tools/alloc/` | допоміжний статичний бінарник для завдання 5 (виділяє N МіБ і друкує RSS) |
| `scripts/` | по одному скрипту на завдання, усі пишуть сири логи в `logs/` |
| `logs/` | сирий вивід команд — первинне джерело для всіх таблиць у звіті |

## Відтворення

Потрібні Docker Desktop (Linux-контейнери) і Git Bash. Перед `docker run -v` у Git Bash виставте
`export MSYS_NO_PATHCONV=1`, інакше шлях `/t/alloc-linux` перетворюється на `C:/Program Files/Git/...`.

```bash
bash variant.sh ilis34243                      # варіант (генератор курсу)
docker build -f Dockerfile -t kpz-app:single . # завдання 2
docker run -d --name kpz-app -p 8080:5838 kpz-app:single
bash scripts/03_cache.sh && node scripts/03_table.mjs 3.1 3.2 3.3 3.4
bash scripts/03b_badsecond.sh                  # друга збірка з Dockerfile.bad
bash scripts/03c_variance.sh                   # стабільність часів
bash scripts/03d_nonet.sh                      # контроль: go mod download іде в мережу
bash scripts/04_fs.sh                          # завдання 4: порівняння файлових систем
bash scripts/05_mem.sh                         # завдання 5: ліміт 64 МБ, бінарний пошук N
bash scripts/06_signals.sh                     # завдання 6: А/Б/В/Г
bash scripts/06b_confirm.sh                    # контроль: дерево процесів після SIGTERM
bash scripts/06c_goapp.sh                      # контроль: Go-застосунок з --init і без
bash scripts/01c_nspid.sh                      # контроль: NSpid для того самого процесу
bash tools/alloc/build.sh                      # перестворити бінарник для завдання 5
bash scripts/07a_login.sh                      # вхід у ghcr.io (PAT з клавіатури)
bash scripts/07_publish.sh                     # завдання 7: пуш, дайджести, пул за дайджестом
bash scripts/07b_clean_pull.sh                  # завдання 7: пул з чистого кешу + маніфести з реєстру
```

Завдання 7 розбито на два кроки: `bash scripts/07a_login.sh` — вхід у `ghcr.io` (PAT із scope
`write:packages` вводиться з клавіатури, у журнали не потрапляє), після чого
`bash scripts/07_publish.sh` — тегування, пуш, дайджести та пул за дайджестом; вивід у
`logs/07_publish.txt`.

Прибрати за собою: `docker rm -f kpz-app probe probe3 sigA sigB sigC sigD oom half`.

## Що показують заміри

| Завдання | Ключовий результат |
|---|---|
| 0 | Client `windows/amd64`, Server `linux/amd64`: клієнт — нативний `.exe`, демон жив у WSL2-VM |
| 1 | один процес має три номери: `NSpid: 41011 40894 1` — шел WSL, namespace демона, namespace контейнера |
| 2 | найбільший шар моєї збірки — 120 МБ із `go build`, з них 104 МБ — кеш компіляції Go |
| 3 | другий прогін без змін — 1.7 с (5 кроків з кешу); зміна однієї константи — `go build` заново; у `Dockerfile.bad` щоразу перевиконується `go mod download`, і контроль з `--network=none` доводить, що це справжнє звернення до proxy.golang.org |
| 4 | 1.45 GB → 17 MB; у фінальному образі немає Go, компілятора, шелу й кешу — `docker exec … sh` падає з `executable file not found` |
| 5 | 137 = 128+9 і `OOMKilled=true`; з дефолтним `--memory-swap` межа вилізла за ліміт (125 МБ), із забороненим свопом — чесні 61 МБ із 64 |
| 6 | `sleep` під PID 1 ігнорує `SIGTERM`/`SIGINT`/`SIGHUP` (зупинка 10.6 с, 137), `--init` дає 0.6–0.8 с і 143; Go-рантайм сам реєструє обробник, тому його бінарник коректно зупиняється за 0.7 с навіть без `--init` |
| 7 | той самий тег `demo` двічі дав різні дайджести (`380a10dd…`, `cbbf875e…`), пул за дайджестом після видалення локальних копій повернув `umber-1`, а за тегом — уже `umber-9`; анонімний пуш відхилено (`denied`), анонімне читання після зміни видимості пакета — `200` на манифести, теги й біблі |

## Висновки

Контейнер — це не «віртуальна машина з образом», а звичайний процес Linux, обмежений namespace'ами і
cgroup. Той самий процес має різні номери PID, залежно від того, з якого namespace дивишся, його ім'я
хоста — лише запис UTS-namespace, а `--memory` без `--memory-swap` обмежує резидентну пам'ять, але не
пам'ять загалом. Друга лінія результатів — про ціну образу й час збірки: порядок інструкцій у Dockerfile
вирішує, перебудується проєкт за 1.7 с чи повністю, а багатоетапна збірка забирає з фінального образу
1.43 GB інструментарію й залишає 17 MB — разом із шелом, через який контейнер стає непридатний для
відладки, але й для більшості атак теж. Найменш очевидним для мене було завершення: звичка запускати
процес як PID 1 коштує grace-періоду в 10 с і вбивства через `SIGKILL`, тому `--init` (або власний
обробник сигналу) — це не «гарна практика», а єдиний спосіб отримати коректне завершення. І ще одне, вже
з реєстру: пуш того самого тега `demo` двічі дав різні дайджести (`380a10dd…` і `cbbf875e…`), і після
видалення локальних копій пул за першим дайджестом повернув стару відповідь `umber-1`, тоді як пул за
тегом — уже `umber-9`. Тобто детерміноване розгортання можливе лише за дайджестом, а не за міткою.
