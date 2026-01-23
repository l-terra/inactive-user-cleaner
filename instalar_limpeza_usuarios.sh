#!/bin/bash

# --- CONFIGURAÇÃO DO INSTALADOR ---
# Edite aqui os usuários que NUNCA devem ser apagados
WHITELIST_CONF="cest root admin ubuntu suporte"

echo "--- Iniciando Instalação Completa do Script de Limpeza (V3) ---"

# 1. Criar o script de limpeza em /usr/local/bin (Com a lógica corrigida)
cat <<EOF > /usr/local/bin/limpa_usuarios.sh
#!/bin/bash

# --- CONFIGURAÇÕES ---
DIAS_INATIVOS=90
UID_MIN=1000
UID_MAX=60000
WHITELIST="$WHITELIST_CONF"

echo "Iniciando verificação de inatividade (Boot: \$(date))"

# Loop pelos usuários humanos
awk -F: -v min=\$UID_MIN -v max=\$UID_MAX '{if (\$3 >= min && \$3 <= max) print \$1 ":" \$6}' /etc/passwd | while IFS=":" read -r user home_dir; do
    
    # 1. Proteção de Whitelist
    if [[ " \$WHITELIST " =~ " \$user " ]]; then
        echo "[PROTEGIDO] Usuário '\$user' na whitelist."
        continue
    fi

    # 2. Verificação de Arquivos
    if [ -d "\$home_dir" ]; then
        # Busca arquivos modificados há MENOS de 90 dias (-90)
        atividade_recente=\$(find "\$home_dir" -type f -mtime -\$DIAS_INATIVOS -print -quit 2>/dev/null)
        
        if [ -n "\$atividade_recente" ]; then
            echo "[ATIVO] Mantendo '\$user'. Arquivo recente detectado."
            continue
        fi
    else
        echo "[AVISO] Usuário '\$user' sem home."
    fi

    # 3. Deleção
    echo "[ALERTA] DELETANDO USUÁRIO INATIVO: \$user"
    mkdir -p /var/backups/usuarios_deletados
    cd /var/backups/usuarios_deletados
    deluser --remove-home --backup "\$user"
done
EOF

# 2. Dar permissão de execução
chmod +x /usr/local/bin/limpa_usuarios.sh
echo "[OK] Script de limpeza criado em /usr/local/bin/limpa_usuarios.sh"

# 3. Criar o Serviço Systemd (O PASSO QUE FALTOU ANTES)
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

echo "[OK] Arquivo de Serviço Systemd recriado."

# 4. Ativar e Iniciar
systemctl daemon-reload
systemctl enable limpeza-usuarios.service
echo "[OK] Serviço ativado para o próximo boot."

echo "--- Instalação V3 Concluída! ---"
