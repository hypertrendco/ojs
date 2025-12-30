#!/bin/bash
if [ ! -f config.inc.php ]; then
    echo "Creating config.inc.php from template..."
    cp config.TEMPLATE.inc.php config.inc.php
    chmod 666 config.inc.php
fi

echo "Building and starting containers..."
docker compose up -d --build

echo "Waiting for database..."
sleep 10

echo "Deployment complete."
echo "Access the installer at http://localhost:8080"
