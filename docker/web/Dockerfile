FROM php:8.3.37-apache-trixie
RUN apt-get update && apt-get install -y --no-install-recommends libpq-dev && rm -rf /var/lib/apt/lists/*
RUN docker-php-ext-install pdo_pgsql
RUN cp /usr/local/etc/php/php.ini-production /usr/local/etc/php/php.ini
RUN echo "date.timezone = Europe/Madrid" > /usr/local/etc/php/conf.d/zona-horaria.ini
COPY docker/web/logitrack.conf /etc/apache2/sites-available/logitrack.conf
RUN a2dissite 000-default
RUN a2ensite logitrack
COPY web/ /var/www/logitrack/
