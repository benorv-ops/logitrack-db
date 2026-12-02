FROM postgres:17.12-trixie
RUN localedef -i es_ES -c -f UTF-8 -A /usr/share/locale/locale.alias es_ES.UTF-8
ENV LANG=es_ES.utf8
COPY sql/ /logitrack/sql/
COPY docker/db/initdb/*.sql /logitrack/docker/
COPY --chmod=755 docker/db/initdb/arranque.sh /docker-entrypoint-initdb.d/arranque.sh
