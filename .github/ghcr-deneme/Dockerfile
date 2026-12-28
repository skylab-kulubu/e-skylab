# ghcr-yayin.yml'nin kendi denetimi (yayin-akislari.yml, deneme: true): her platform kendi
# koşucusunda, emülasyonsuz derlenir; hiçbir yere basılmaz. Son aşama önbelleksiz koşar (onbelleksiz_asama).
FROM alpine:3.22 AS mimari
RUN uname -m > /mimari

FROM alpine:3.22 AS son
RUN apk upgrade --no-cache
COPY --from=mimari /mimari /mimari
CMD ["cat", "/mimari"]
