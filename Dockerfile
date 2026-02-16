FROM alpine:latest

# 1. Устанавливаем зависимости
RUN apk add --no-cache ca-certificates bash nginx curl

# 2. Скачиваем последний Xray
RUN mkdir -p /tmp/xray && \
    curl -L -H "Cache-Control: no-cache" -o /tmp/xray/xray.zip https://github.com/XTLS/Xray-core/releases/latest/download/Xray-linux-64.zip && \
    unzip /tmp/xray/xray.zip -d /tmp/xray && \
    install -m 755 /tmp/xray/xray /usr/local/bin/xray && \
    rm -rf /tmp/xray

# 3. Настройки Xray
ENV UUID=00000000-0000-0000-0000-000000000000
ENV VMESS_WSPATH=/vless

RUN mkdir -p /etc/xray
RUN echo -e "{\n\
    \"inbounds\": [{\n\
        \"port\": 10000,\n\
        \"listen\": \"127.0.0.1\",\n\
        \"protocol\": \"vless\",\n\
        \"settings\": {\n\
            \"clients\": [{\"id\": \"$UUID\"}],\n\
            \"decryption\": \"none\"\n\
        },\n\
        \"streamSettings\": {\n\
            \"network\": \"ws\",\n\
            \"wsSettings\": {\"path\": \"$VMESS_WSPATH\"}\n\
        }\n\
    }],\n\
    \"outbounds\": [{\"protocol\": \"freedom\"}]\n\
}" > /etc/xray/config.json

# 4. Настраиваем Nginx (исправленный путь к HTML для Alpine)
RUN mkdir -p /run/nginx
RUN echo -e "server {\n\
    listen 7860;\n\
    root /var/lib/nginx/html;\n\
    index index.html;\n\
    location / {\n\
        try_files \$uri \$uri/ =404;\n\
    }\n\
    location $VMESS_WSPATH {\n\
        if (\$http_upgrade != \"websocket\") { return 404; }\n\
        proxy_redirect off;\n\
        proxy_pass http://127.0.0.1:10000;\n\
        proxy_http_version 1.1;\n\
        proxy_set_header Upgrade \$http_upgrade;\n\
        proxy_set_header Connection \"upgrade\";\n\
        proxy_set_header Host \$host;\n\
    }\n\
}" > /etc/nginx/http.d/default.conf

# 5. Создаем заглушку в правильном месте
RUN mkdir -p /var/lib/nginx/html
RUN echo "<h1>System Online</h1><p>Service is running stable.</p>" > /var/lib/nginx/html/index.html

# 6. Скрипт запуска
RUN echo -e "#!/bin/bash\nnginx\nxray run -c /etc/xray/config.json" > /start.sh
RUN chmod +x /start.sh

EXPOSE 7860

CMD ["/start.sh"]