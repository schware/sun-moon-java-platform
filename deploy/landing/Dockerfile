# POS · KDS · DID 화면을 nginx image 하나로. build context 는 sun-moon-terminals 저장소입니다.
#
#   docker build -f deploy/landing/Dockerfile -t sun-moon-landing:<tag> <sun-moon-terminals 경로>
#
# 주소(단말 서버, 영수증 QR)는 소스의 기본값을 씁니다. 바꾸려면 --build-arg 로.
FROM node:20-alpine AS build
ARG VITE_DEVICE_SERVER
ARG VITE_CLAIM_BASE
WORKDIR /src
COPY . .
RUN npm ci \
 && npm run build -w pos \
 && npm run build -w kds \
 && npm run build -w did

FROM nginx:1.30-alpine
COPY --from=build /src/pos/dist /usr/share/nginx/html/pos
COPY --from=build /src/kds/dist /usr/share/nginx/html/kds
COPY --from=build /src/did/dist /usr/share/nginx/html/did
