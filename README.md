# АПЗ. Лабораторна робота 1. Контейнеризація

Варіант: `ilis34243` (стек Go, `golang:1.27` → `gcr.io/distroless/static-debian12`, порт 5838,
змінна `KPZ_OSCAR=4bcdbcda`, поле `umber`, ліміт пам'яті 64 МБ). Звіт: [Звіт.md](Звіт.md).

## Структура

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
| 7 | не виконано: пуш у зовнішній реєстр потребує явного підтвердження |

## Висновки

Контейнер — це не «віртуальна машина з образом», а звичайний процес Linux, обмежений namespace'ами
і cgroup: той самий процес має різні номери PID у залежності від того, з якого namespace дивитись,
його ім'я хоста — лише запис UTS-namespace, а `--memory` без `--memory-swap` обмежує резидентну пам'ять,
але не пам'ять загалом. Друга лінія результатів — про ціну образу і час збірки: порядок інструкцій у
Dockerfile визначає, чи перебудовується проєкт за 1.7 с, чи повністю, а багатоетапна збірка прибирає
з фінального образу 1.43 GB інструментарію, залишаючи 17 MB, разом із шелом, через який контейнер
стає непридатним для відладки, але й для більшості атак. Найменш очевидне: звичка запускати процес
як PID 1 коштує grace-періоду в 10 с і завершення з `SIGKILL`, тож `--init` (або власний обробник
сигналу) — це не «гарна практика», а єдиний спосіб отримати коректне завершення.
