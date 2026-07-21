# virtualmin-nginx-ssl-toolkit

> **Status:** Active development — contributions welcome!

A practical collection of Bash scripts, Nginx configuration templates, and SSL/TLS automation utilities for **Virtualmin** server administration on **AlmaLinux**.

---

## Features

- Automated Let's Encrypt SSL renewal with pre/post hooks for Nginx
- Nginx virtual host config templates optimized for Virtualmin
- Backup automation scripts for Virtualmin domains (files + MySQL)
- Server health check and monitoring script
- Easy SSL expiry checker for all hosted domains

---

## Scripts Overview

### 1. `ssl-renew.sh` — Automated SSL Renewal
Renews Let's Encrypt certificates for all Virtualmin domains and reloads Nginx automatically.

```bash
#!/bin/bash
# ssl-renew.sh - Renew all Let's Encrypt certs and reload Nginx
virtualmin list-domains --name-only | while read domain; do
  virtualmin generate-letsencrypt-cert --domain "$domain" --renew
done
nginx -t && systemctl reload nginx
echo "SSL renewal complete: $(date)"
```

### 2. `backup-domains.sh` — Domain Backup Script
Backups all Virtualmin domains (files + MySQL databases) to a local or remote path.

```bash
#!/bin/bash
# backup-domains.sh - Backup all Virtualmin domains
BACKUP_DIR="/backup/virtualmin"
DATE=$(date +%Y-%m-%d)
virtualmin list-domains --name-only | while read domain; do
  virtualmin backup-domain --domain "$domain" \
    --dest "$BACKUP_DIR/$domain-$DATE.tar.gz" \
    --all-features
done
echo "Backup complete: $DATE"
```

### 3. `ssl-expiry-check.sh` — SSL Expiry Checker
Checks SSL expiry for all hosted domains and alerts if expiring within 14 days.

```bash
#!/bin/bash
# ssl-expiry-check.sh
WARN_DAYS=14
virtualmin list-domains --name-only | while read domain; do
  expiry=$(echo | openssl s_client -servername "$domain" -connect "$domain:443" 2>/dev/null \
    | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
  exp_epoch=$(date -d "$expiry" +%s)
  now_epoch=$(date +%s)
  days_left=$(( (exp_epoch - now_epoch) / 86400 ))
  if [ "$days_left" -lt "$WARN_DAYS" ]; then
    echo "WARNING: $domain expires in $days_left days ($expiry)"
  fi
done
```

### 4. Nginx Virtual Host Template
Optimized Nginx server block for Virtualmin-managed domains with SSL, HTTP/2, and security headers.

```nginx
server {
    listen 80;
    server_name example.com www.example.com;
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl http2;
    server_name example.com www.example.com;

    ssl_certificate /etc/letsencrypt/live/example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/example.com/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;

    add_header X-Frame-Options "SAMEORIGIN";
    add_header X-Content-Type-Options "nosniff";
    add_header Strict-Transport-Security "max-age=31536000" always;

    root /home/example.com/public_html;
    index index.php index.html;

    location / {
        try_files $uri $uri/ /index.php?$query_string;
    }

    location ~ \.php$ {
        include fastcgi_params;
        fastcgi_pass unix:/var/php-nginx/example.com.sock;
        fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
    }
}
```

---

## Requirements

- AlmaLinux 8/9
- Virtualmin (GPL or Pro)
- Nginx
- Certbot / Let's Encrypt
- Bash 4+

---

## Usage

```bash
git clone https://github.com/tareq-halaby/virtualmin-nginx-ssl-toolkit.git
cd virtualmin-nginx-ssl-toolkit
chmod +x *.sh
```

Run any script as root:

```bash
sudo ./ssl-renew.sh
sudo ./backup-domains.sh
sudo ./ssl-expiry-check.sh
```

---

## Contributing

Pull requests are welcome! Please open an issue first to discuss what you'd like to change.

---

## License

MIT License — feel free to use, modify, and distribute.
