# Stage 1: Build Frontend Assets
FROM mirror.gcr.io/library/node:20 AS builder

WORKDIR /app

# Copy everything
COPY . .

# Remove .npmrc to avoid registry issues
RUN rm -f .npmrc lib/ui-library/.npmrc

# Patch vite.config.js
COPY vite.config.js.patched vite.config.js

# Patch WorkflowPublicationBodyText.vue
COPY WorkflowPublicationBodyText.vue.patched lib/ui-library/src/pages/workflow/components/publication/WorkflowPublicationBodyText.vue

# Clean package.json
RUN node -e "const p = require('./package.json'); delete p.dependencies['@sciflow/editor-core']; delete p.dependencies['@sciflow/editor-start']; console.log(JSON.stringify(p, null, 2))" > package.json.new && mv package.json.new package.json

# Clean lib/ui-library/package.json if it exists
RUN if [ -f lib/ui-library/package.json ]; then \
    node -e "const p = require('./lib/ui-library/package.json'); delete p.dependencies['@sciflow/editor-core']; delete p.dependencies['@sciflow/editor-start']; console.log(JSON.stringify(p, null, 2))" > lib/ui-library/package.json.new && mv lib/ui-library/package.json.new lib/ui-library/package.json; \
    fi

# Remove lockfiles
RUN rm package-lock.json lib/ui-library/package-lock.json

# Install dependencies (ignoring lockfile)
RUN npm install

# Build frontend assets
RUN npm run build

# Stage 2: Setup PHP Application
FROM mirror.gcr.io/library/php:8.2-apache

# Install system dependencies
RUN apt-get update && apt-get install -y \
    libpng-dev \
    libjpeg-dev \
    libfreetype6-dev \
    libwebp-dev \
    libicu-dev \
    libzip-dev \
    libonig-dev \
    libxml2-dev \
    libcurl4-openssl-dev \
    git \
    unzip \
    && rm -rf /var/lib/apt/lists/*

# Install PHP extensions
# Removed core extensions: ctype, curl, dom, fileinfo, filter, pdo, session, simplexml, tokenizer, xml
RUN docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp \
    && docker-php-ext-install -j$(nproc) \
    bcmath \
    ftp \
    gd \
    intl \
    mbstring \
    opcache \
    pdo_mysql \
    xmlwriter \
    zip

# Enable Apache modules
RUN a2enmod rewrite

# Install Composer
COPY --from=mirror.gcr.io/library/composer:latest /usr/bin/composer /usr/bin/composer

WORKDIR /var/www/html

# Copy application code from builder stage
COPY --from=builder /app /var/www/html

# Remove node_modules
RUN rm -rf node_modules

# Install PHP dependencies
RUN cd lib/pkp && composer install --no-dev --optimize-autoloader

# Create directory for uploads (files) outside web root
RUN mkdir -p /var/www/files && chown -R www-data:www-data /var/www/files

# Set permissions
RUN chown -R www-data:www-data /var/www/html \
    && chmod -R 755 /var/www/html

# Configure PHP settings
RUN echo "upload_max_filesize = 100M" > /usr/local/etc/php/conf.d/uploads.ini \
    && echo "post_max_size = 100M" >> /usr/local/etc/php/conf.d/uploads.ini \
    && echo "memory_limit = 512M" >> /usr/local/etc/php/conf.d/uploads.ini \
    && echo "display_errors = Off" >> /usr/local/etc/php/conf.d/errors.ini

# Expose port
EXPOSE 80

# Start Apache
CMD ["apache2-foreground"]
