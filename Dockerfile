FROM php:8.4-apache
ENV PORT=8080
RUN docker-php-ext-install pdo_mysql \
    && php -r 'exit(extension_loaded("mbstring") ? 0 : 1);' \
    && cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
    && echo 'Listen 0.0.0.0:${PORT}' > /etc/apache2/ports.conf
COPY docker/site.conf /etc/apache2/sites-available/000-default.conf
WORKDIR /var/www
COPY src/ src/
COPY database/ database/
COPY public/ public/
CMD ["apache2-foreground"]
