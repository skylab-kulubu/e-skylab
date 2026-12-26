# API belge sayfası imajı. Derleme bağlamı deponun köküdür (kaynak listesi docs/api/'de):
#   docker build -f apps/api-docs/Dockerfile .
FROM node:26.15.1-alpine3.25@sha256:5f34ae846dc28d3666d2929d94301a3cf79ca946c36f467525ee869dfb171e33 AS derle
WORKDIR /e/apps/api-docs
COPY apps/api-docs/package.json apps/api-docs/package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts --no-audit --no-fund --loglevel=error
COPY apps/api-docs/derle.mjs ./
COPY apps/api-docs/kaynak ./kaynak
COPY docs/api/services.json /e/docs/api/services.json
RUN node derle.mjs --cikti /dist

# Taban sürüm ve özetle sabit; yükseltmesi ayrı bir PR'dır. Taban imaj Alpine yamalarının gerisinde
# kalabildiği için paketler derlemede güncellenir, sonra yine root olmayan kullanıcıya (101) dönülür.
FROM nginxinc/nginx-unprivileged:1.31.7-alpine3.24@sha256:b5047b9b76845eac124358373c6852377c52e4b05834a47647e955dd91cb8f1e
LABEL org.opencontainers.image.source="https://github.com/skylab-kulubu/e-skylab" \
      org.opencontainers.image.description="SKY LAB API belge sayfası" \
      org.opencontainers.image.licenses="MIT"
USER root
RUN apk upgrade --no-cache
USER 101
COPY apps/api-docs/nginx/default.conf /etc/nginx/conf.d/default.conf
COPY apps/api-docs/nginx/guvenlik-basliklari.conf /etc/nginx/guvenlik-basliklari.conf
COPY --from=derle /dist /usr/share/nginx/html
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/ || exit 1
