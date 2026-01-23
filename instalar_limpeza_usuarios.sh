#!/bin/bash

# --- CONFIGURAÇÃO ---
WHITELIST_CONF="cest root admin ubuntu suporte"

echo "--- Instalando ---"

# 1. Script de Limpeza
cat <<EOF > /usr/local/bin/limpa_usuarios.sh
#!/bin/bash
DIAS_INATIVOS=90
UID_MIN=1000
UID_MAX=60000
WHITELIST="$WHITELIST_CONF"

echo "Iniciando verificação (Boot: \$(date))"

# Itera sobre usuários humanos
awk -F: -v min=\$UID_MIN -v max=\$UID_MAX '{if (\$3 >= min && \$3 <= max) print \$1 ":" \$6}' /etc/passwd | while IFS=":" read -r user home_dir; do
    
    # 0. Whitelist
    if [[ " \$WHITELIST " =~ " \$user " ]]; then
        echo "[PROTEGIDO] Usuário '\$user' na whitelist."
        continue
    fi

    # 1. Checagem de Login (Lastlog)
    if lastlog -t \$DIAS_INATIVOS | grep -q "^\$user "; then
        echo "[ATIVO] Mantendo '\$user'. Login detectado."
        continue
    fi

    # 2. Checagem de Arquivos (Plano B)
    if [ -d "\$home_dir" ]; then
        atividade_recente=\$(find "\$home_dir" -type f -mtime -\$DIAS_INATIVOS -print -quit 2>/dev/null)
        if [ -n "\$atividade_recente" ]; then
            echo "[ATIVO] Mantendo '\$user'. Arquivos recentes encontrados."
            continue
        fi
    fi

    # 3. Ação: Deletar
    echo "[ALERTA] DELETANDO USUÁRIO INATIVO: \$user"
    mkdir -p /var/backups/usuarios_deletados
    cd /var/backups/usuarios_deletados
    deluser --remove-home --backup "\$user"
done
EOF
chmod +x /usr/local/bin/limpa_usuarios.sh

# 2. Serviço Systemd (AGORA COM DELAY DE 30s)
cat <<EOF > /etc/systemd/system/limpeza-usuarios.service
[Unit]
Description=Limpeza Automatica de Usuarios Inativos
# Garante que rede e disco estejam prontos
After=network.target local-fs.target

[Service]
Type=oneshot
# Espera 30 segundos antes de rodar o script
ExecStartPre=/bin/sleep 30
ExecStart=/usr/local/bin/limpa_usuarios.sh
StandardOutput=append:/var/log/limpeza_usuarios.log
StandardError=append:/var/log/limpeza_usuarios.log

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable limpeza-usuarios.service
echo "--- Instalação V5 Concluída! ---"