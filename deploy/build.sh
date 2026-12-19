#!/bin/sh
# dell 에서 sun-moon image 를 모두(또는 고른 것만) 만들고, tag 를 images.env 에 적습니다.
#
#   deploy/build.sh                 # 전부
#   deploy/build.sh bo landing      # 고른 것만 (나머지 tag 는 images.env 의 것 그대로)
#
# - 소스는 SUNMOON_SRC(기본 /srv/projects/sunmoon) 아래 각 저장소의 지금 상태로 만듭니다.
# - tag 는 commit 앞 7자리. commit 하지 않은 변경이 있으면 뒤에 -dirty 를 붙입니다.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
src=${SUNMOON_SRC:-/srv/projects/sunmoon}
env="$here/images.env"
all="order app-server channel-order bo device kds delivery landing"
targets=${*:-$all}

repo_of() {
  case "$1" in
    order)         echo sun-moon-java-platform-order ;;
    app-server)    echo sun-moon-java-platform-app-server ;;
    channel-order) echo sun-moon-java-platform-channel-order ;;
    bo)            echo sun-moon-java-platform-bo ;;
    device)        echo sun-moon-device-server ;;
    kds)           echo sun-moon-java-platform-kds ;;
    delivery)      echo sun-moon-java-platform-delivery ;;
    landing)       echo sun-moon-terminals ;;
    *) echo "모르는 이름: $1 (가능: $all)" >&2; exit 2 ;;
  esac
}

touch "$env"
for svc in $targets; do
  dir="$src/$(repo_of "$svc")"
  git -C "$dir" submodule update --init -q
  tag=$(git -C "$dir" rev-parse --short=7 HEAD)
  [ -z "$(git -C "$dir" status --porcelain)" ] || tag="$tag-dirty"
  echo "== $svc ($tag)"
  if [ "$svc" = landing ]; then
    docker build --network host -f "$here/landing/Dockerfile" -t "sun-moon-landing:$tag" "$dir"
  else
    docker build --network host -t "sun-moon-$svc:$tag" "$dir"
  fi
  key=$(echo "$svc" | tr 'a-z-' 'A-Z_')_TAG
  grep -v "^$key=" "$env" > "$env.tmp" || true
  echo "$key=$tag" >> "$env.tmp"
  mv "$env.tmp" "$env"
done
echo "images.env:"; cat "$env"
