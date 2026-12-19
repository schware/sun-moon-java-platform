# deploy — sun-moon 전체를 docker 로

sun-moon 을 lenovo-debian 에서 **docker compose 하나**로 켜는 설명서입니다.

| 파일 | 하는 일 | 어디서 |
|---|---|---|
| `compose.yaml` | 무엇을, 어떤 network·env 로 켜는가 | lenovo |
| `build.sh` | image 를 만들고 tag 를 `images.env` 에 적는다 | dell |
| `ship.sh` | image 와 `compose.yaml`·`images.env` 를 lenovo 로 보낸다 | dell |
| `landing/Dockerfile` | POS · KDS · DID 화면을 nginx image 로 | dell (build.sh 가 부름) |

## 모습

```
gate(edge-nginx) ──edge network──┬─ sun-moon-landing :80    (POS·KDS·DID 화면)
                                 ├─ sun-moon-bo :8080
                                 ├─ sun-moon-channel-order :8085
                                 └─ sun-moon-device :8087
                                          │
                       sunmoon network ───┴─ order · app-server · kds · delivery · postgres · redis
```

- 모든 container 가 docker network 안에 있습니다. 서로 **이름**으로 찾습니다(`order:8083`, `postgres:5432`).
- lenovo 에 직접 여는 port 가 없습니다. 바깥에서는 gate 로만 들어옵니다.
- 데이터는 그대로 `/srv/projects/sunmoon/data/{postgres,redis}` 에 있습니다.
- 비밀 값은 그대로 `/srv/projects/sunmoon/env/*.env` 에 있습니다. 주소만 `compose.yaml` 이 덮어씁니다.

## 처음 한 번 — 한 번에 교체

예전 방식(container 마다 `docker run`, `--network host`)에서 바꾸는 순서입니다.

**1. dell — image 만들고 보내기**
```bash
cd /srv/projects/sunmoon/sun-moon-java-platform
deploy/build.sh
deploy/ship.sh
```

**2. lenovo — delivery 의 env 만들기** (처음 한 번). 값은 `env/order.env` 의 `SPRING_DATASOURCE_PASSWORD` 와 같습니다.
```bash
cd /srv/projects/sunmoon/env
(umask 077; grep '^SPRING_DATASOURCE_PASSWORD=' order.env > delivery.env)
```

**3. lenovo — DB 백업**
```bash
(umask 077; docker exec sun-moon-postgres pg_dumpall -U postgres > /srv/projects/sunmoon/backup/before-compose.sql)
ls -lh /srv/projects/sunmoon/backup/before-compose.sql   # 0 이면 멈춥니다
```

**4. lenovo — 예전 container 멈추고 이름 바꾸기** (지우지 않습니다. 되돌릴 때 씁니다)
```bash
for c in bo channel-order device order app-server landing redis postgres; do
  docker stop sun-moon-$c && docker rename sun-moon-$c sun-moon-$c-old
done
```

**5. lenovo — 켜기**
```bash
cd /srv/projects/sunmoon/deploy
docker compose --env-file images.env up -d
docker compose --env-file images.env ps
```

**6. 확인**
```bash
docker compose --env-file images.env logs --tail 30 bo device order
# edge network 에서 gate 가 찾을 이름으로 닿는지 (landing 안의 wget 으로)
for u in sun-moon-bo:8080/bo/ sun-moon-channel-order:8085/channel-order/ sun-moon-device:8087/health; do
  docker exec sun-moon-landing wget -q -S -O /dev/null http://$u 2>&1 | head -1
done
```
바깥 접속은 gate 에 sun-moon 을 붙인 뒤에 확인합니다.

**7. 잘 되면 — 예전 container 지우기** (며칠 지켜본 뒤)
```bash
docker rm sun-moon-{bo,channel-order,device,order,app-server,landing,redis,postgres}-old
```

### 되돌리기
```bash
cd /srv/projects/sunmoon/deploy && docker compose --env-file images.env down
for c in postgres redis order app-server channel-order bo device landing; do
  docker rename sun-moon-$c-old sun-moon-$c && docker start sun-moon-$c
done
```
DB 데이터 폴더는 같은 것을 쓰므로 되돌려도 데이터는 그대로입니다.

## 그 뒤 — 하나만 다시 올릴 때

```bash
# dell
deploy/build.sh bo && deploy/ship.sh
# lenovo
cd /srv/projects/sunmoon/deploy && docker compose --env-file images.env up -d bo
```

## 알아 둘 것

- **매장 안에서 직접 접속하던 주소**(`192.168.0.69:8088` 등)는 교체 후 열리지 않습니다. gate 주소로 들어옵니다.
- **kds · delivery** 는 지금의 주문 흐름에는 없는 서비스입니다(umbrella README). 켜기만 하고 gate 에는 붙이지 않습니다.
- **QR 주소**는 gate 작업 뒤에 정리합니다. bo 의 `QR_TABLE_BASE_URL` 은 지금 `env/bo.env` 의 값 그대로입니다.
- **device 의 `API_AUTH=warn`**: 관리용 주소도 token 없이 통과됩니다. gate 에 붙일 때 `/device` 의 관리 주소를 막거나 `enforce` 로 바꿀지 정해야 합니다.
- `sun-moon-store-app`(매장 PC 프로그램)은 이 설명서에 없습니다.
