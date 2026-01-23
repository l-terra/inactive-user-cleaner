#!/bin/bash

# --- CONFIGURAÇÃO ---
# Usuários blindados (nunca serão apagados)
WHITELIST_CONF="cest root admin ubuntu suporte"

echo "--- Instalando (Lógica Híbrida: Login OU Arquivos) ---"

# 1. Criar o script de limpeza
cat <<EOF > /usr/local/bin/limpa_usuarios.sh
#!/bin/bash

# --- CONFIGURAÇÕES ---
DIAS_INATIVOS=90
UID_MIN=1000
UID_MAX=60000
WHITELIST="$WHITELIST_CONF"

echo "Iniciando verificação (Boot: \$(date))"

# Itera sobre usuários humanos
awk -F: -v min=\$UID_MIN -v max=\$UID_MAX '{if (\$3 >= min && \$3 <= max) print \$1 ":" \$6}' /etc/passwd | while IFS=":" read -r user home_dir; do
    
    # --- CHECAGEM 0: Whitelist ---
    if [[ " \$WHITELIST " =~ " \$user " ]]; then
        echo "[PROTEGIDO] Usuário '\$user' na whitelist."
        continue
    fi

    # --- CHECAGEM 1: Login (Lastlog) ---
    # O comando 'lastlog -t X' lista APENAS quem logou nos últimos X dias.
    # Se o usuário aparecer nessa lista, ele está salvo.
    if lastlog -t \$DIAS_INATIVOS | grep -q "^\$user "; then
        echo "[ATIVO] Mantendo '\$user'. Login detectado nos últimos \$DIAS_INATIVOS dias."
        continue
    fi

    # --- CHECAGEM 2: Arquivos (Plano B) ---
    # Se chegou aqui, o usuário NÃO logou recentemente. Vamos ver se ele tem arquivos novos.
    if [ -d "\$home_dir" ]; then
        # Busca arquivos modificados recentemente
        atividade_recente=\$(find "\$home_dir" -type f -mtime -\$DIAS_INATIVOS -print -quit 2>/dev/null)
        
        if [ -n "\$atividade_recente" ]; then
            echo "[ATIVO] Mantendo '\$user'. Sem login, mas arquivos recentes encontrados."
            continue
        fi
    else
        echo "[AVISO] Usuário '\$user' sem home."
    fi

    # --- AÇÃO: Deleção ---
    # Se chegou aqui: Não está na whitelist E Não logou E Não tem arquivos novos.
    echo "[ALERTA] DELETANDO USUÁRIO TOTALMENTE INATIVO: \$user"
    mkdir -p /var/backups/usuarios_deletados
    cd /var/backups/usuarios_deletados
    deluser --remove-home --backup "\$user"
done
EOF

chmod +x /usr/local/bin/limpa_usuarios.sh
echo "[OK] Script atualizado com lógica híbrida."

# 2. Garante que o serviço existe e está ativo
cat <<EOF > /etc/systemd/system/limpeza-usuarios.service
[Unit]
Description=Limpeza Automatica de Usuarios Inativos
After=network.target local-fs.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/limpa_usuarios.sh
StandardOutput=append:/var/log/limpeza_usuarios.log
StandardError=append:/var/log/limpeza_usuarios.log

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable limpeza-usuarios.service
echo "--- Instalação Concluída! ---"