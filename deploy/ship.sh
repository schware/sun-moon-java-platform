#!/bin/sh
# dell 에서 만든 image 와 설명서를 lenovo 로 보냅니다. lenovo 에서 켜지는 않습니다.
#
#   deploy/ship.sh
#
# - 보내는 곳: ~/.ssh/config 의 lenovo-debian (RUN_HOST 로 바꿀 수 있음)
# - lenovo 의 /srv/projects/sunmoon/deploy 에 compose.yaml, images.env 를 둡니다.
# - 켜는 것은 lenovo 에서: cd /srv/projects/sunmoon/deploy && docker compose --env-file images.env up -d
set -eu

here=$(cd "$(dirname "$0")" && pwd)
run=${RUN_HOST:-lenovo-debian}
env="$here/images.env"
[ -f "$env" ] || { echo "images.env 가 없습니다. build.sh 먼저" >&2; exit 1; }

images=$(sed -n 's/^\([A-Z_]*\)_TAG=\(.*\)$/\1 \2/p' "$env" | while read -r k t; do
  echo "sun-moon-$(echo "$k" | tr 'A-Z_' 'a-z-'):$t"
done)
echo "보낼 image:"; echo "$images"

docker save $images | gzip -1 | ssh "$run" "gunzip | docker load"
ssh "$run" "mkdir -p /srv/projects/sunmoon/deploy"
scp -q "$here/compose.yaml" "$env" "$run:/srv/projects/sunmoon/deploy/"
echo "보냄. lenovo 에서: cd /srv/projects/sunmoon/deploy && docker compose --env-file images.env up -d"
