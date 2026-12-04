# API belge sayfası imajı. Derleme bağlamı deponun köküdür (kaynak listesi docs/api/'de):
#   docker build -f apps/api-docs/Dockerfile .
FROM node:22.22.1-alpine AS derle
WORKDIR /e/apps/api-docs
COPY apps/api-docs/package.json apps/api-docs/package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts --no-audit --no-fund --loglevel=error
COPY apps/api-docs/derle.mjs ./
COPY apps/api-docs/kaynak ./kaynak
COPY docs/api/services.json /e/docs/api/services.json
RUN node derle.mjs --cikti /dist

FROM nginxinc/nginx-unprivileged:1.29-alpine
LABEL org.opencontainers.image.source="https://github.com/skylab-kulubu/e-skylab" \
      org.opencontainers.image.description="SKY LAB API belge sayfası" \
      org.opencontainers.image.licenses="MIT"
COPY apps/api-docs/nginx/default.conf /etc/nginx/conf.d/default.conf
COPY apps/api-docs/nginx/guvenlik-basliklari.conf /etc/nginx/guvenlik-basliklari.conf
COPY --from=derle /dist /usr/share/nginx/html
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/ || exit 1
