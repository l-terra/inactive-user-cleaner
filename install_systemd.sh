#!/bin/bash

# --- CONFIGURAÇÃO GLOBAL ---
WHITELIST_CONF="root admin siga"
DIRETORIO_ALVO="/home/users"
DIAS=90

# Definição de Cores
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

clear
echo -e "${BLUE}==========================================================${NC}"
echo -e "${BLUE}              INSTALADOR: LIMPEZA USUÁRIOS                ${NC}"
echo -e "${BLUE}==========================================================${NC}"
echo -e "Configurando limpeza para rodar sempre que a máquina ligar..."

# 1. Criar o script principal em /usr/local/bin
cat <<EOF > /usr/local/bin/limpa_usuarios.sh
#!/bin/bash

# --- CONFIGURAÇÃO ---
DIAS_INATIVOS=$DIAS
DIRETORIO_HOMES="$DIRETORIO_ALVO"
WHITELIST="$WHITELIST_CONF"
LOG_FILE="/var/log/limpeza_usuarios.log"

# Cores para o terminal
C_GREEN='\033[0;32m'
C_RED='\033[0;31m'
C_YELLOW='\033[1;33m'
C_NC='\033[0m'

log() {
    echo -e "\$(date '+%Y-%m-%d %H:%M:%S') \$1" | tee -a "\$LOG_FILE"
}

log "\${C_GREEN}[START] Iniciando verificação de diretórios em \$DIRETORIO_HOMES\${C_NC}"

# Captura quem logou nos últimos X dias
LOGADOS_RECENTES=\$(last --since "-\${DIAS_INATIVOS} days" | awk '{print \$1}' | sort -u)

for folder_path in "\$DIRETORIO_HOMES"/*; do
    [ -d "\$folder_path" ] || continue
    
    usuario=\$(basename "\$folder_path")

    # 1. Validação de Whitelist
    if [[ " \$WHITELIST " =~ " \$usuario " ]]; then
        log "\${C_YELLOW}[SKIP]\${C_NC} Usuário '\$usuario' protegido pela whitelist."
        continue
    fi

    # 2. Verificação de Inatividade por Arquivos
    atividade=\$(find "\$folder_path" -maxdepth 2 -mtime -\$DIAS_INATIVOS | head -n 1)

    if [ -n "\$atividade" ]; then
        log "\${C_GREEN}[KEEP]\${C_NC} Usuário '\$usuario' possui atividade recente em arquivos."
        continue
    fi

    # 3. Verificação de Reforço pelo comando 'last'
    if echo "\$LOGADOS_RECENTES" | grep -qw "\$usuario"; then
        log "\${C_GREEN}[KEEP]\${C_NC} Usuário '\$usuario' detectado no histórico de logins recentes."
        continue
    fi

    # 4. Ação de Remoção
    log "\${C_RED}[DELETE]\${C_NC} Usuário '\$usuario' inativo. Removendo pasta local..."
    
    # Executa a remoção (Descomente a linha abaixo para ativar de verdade)
    # rm -rf "\$folder_path"
    
    if [ \$? -eq 0 ]; then
        log "\${C_GREEN}[SUCCESS]\${C_NC} Pasta de '\$usuario' removida com sucesso."
    else
        log "\${C_RED}[ERROR]\${C_NC} Falha ao remover pasta de '\$usuario'."
    fi
done

log "\${C_GREEN}[END] Ciclo de limpeza finalizado.\${C_NC}"
EOF

# Ajuste de permissões (Nome unificado)
chmod +x /usr/local/bin/limpa_usuarios.sh
echo -e "[ ${GREEN}OK${NC} ] Script criado em /usr/local/bin/limpa_usuarios.sh"

# 2. Criar o Serviço Systemd para rodar no boot
cat <<EOF > /etc/systemd/system/limpeza-usuarios.service
[Unit]
Description=Limpeza de Usuarios LDAP Inativos no Boot
After=local-fs.target network-online.target

[Service]
Type=oneshot
ExecStartPre=/bin/sleep 30
ExecStart=/usr/local/bin/limpa_usuarios.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

echo -e "[ ${GREEN}OK${NC} ] Arquivo de serviço Systemd configurado para o boot."

# 3. Recarregar e Ativar
systemctl daemon-reload
systemctl enable limpeza-usuarios.service

echo -e "${BLUE}==========================================================${NC}"
echo -e "${GREEN}INSTALAÇÃO CONCLUÍDA COM SUCESSO!${NC}"
echo -e "A limpeza será executada automaticamente em cada inicialização."
echo -e "Log: ${BLUE}tail -f /var/log/limpeza_usuarios.log${NC}"
echo -e "${BLUE}==========================================================${NC}"