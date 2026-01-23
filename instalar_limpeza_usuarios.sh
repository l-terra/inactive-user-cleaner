#!/bin/bash

# --- CONFIGURAÇÃO GLOBAL ---
# Usuários que NUNCA devem ser apagados.
# Adicione ou remova usuários desta lista conforme a necessidade da máquina.
WHITELIST_CONF="cest root admin ubuntu suporte"

# Definição de Cores para o Instalador
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

clear
echo -e "${BLUE}==========================================================${NC}"
echo -e "${BLUE}   SISTEMA DE LIMPEZA AUTOMÁTICA DE USUÁRIOS INATIVOS     ${NC}"
echo -e "${BLUE}==========================================================${NC}"
echo -e "Preparando instalação..."

# 1. Criar o script de limpeza em /usr/local/bin
# Usamos 'cat' para escrever o arquivo script com as cores embutidas
cat <<EOF > /usr/local/bin/limpa_usuarios.sh
#!/bin/bash

# --- CONFIGURAÇÕES INTERNAS ---
DIAS_INATIVOS=90
UID_MIN=1000
UID_MAX=60000
WHITELIST="$WHITELIST_CONF"

# --- DEFINIÇÃO DE CORES E FORMATAÇÃO ---
C_RESET='\033[0m'
C_RED='\033[0;31m'
C_GREEN='\033[0;32m'
C_YELLOW='\033[1;33m'
C_CYAN='\033[0;36m'
C_BOLD='\033[1m'

# Função de Log padronizada com Data/Hora
log() {
    local level=\$1
    local msg=\$2
    local color=\$3
    echo -e "\$(date '+%Y-%m-%d %H:%M:%S') \${color}[\${level}]\${C_RESET} \${msg}"
}

echo "--------------------------------------------------------------------------------"
log "START" "Iniciando ciclo de verificação de inatividade..." "\$C_CYAN"

# Itera sobre usuários humanos (UID entre MIN e MAX)
awk -F: -v min=\$UID_MIN -v max=\$UID_MAX '{if (\$3 >= min && \$3 <= max) print \$1 ":" \$6}' /etc/passwd | while IFS=":" read -r user home_dir; do
    
    # --- PASSO 0: Proteção (Whitelist) ---
    if [[ " \$WHITELIST " =~ " \$user " ]]; then
        log "SKIP"  "Usuário '\$user' está na lista de proteção (Whitelist)." "\$C_YELLOW"
        continue
    fi

    # --- PASSO 1: Checagem de Login (Lastlog) ---
    # Verifica se houve login nos últimos X dias
    if lastlog -t \$DIAS_INATIVOS | grep -q "^\$user "; then
        log "OK"    "Mantendo '\$user'. Login detectado nos últimos \$DIAS_INATIVOS dias." "\$C_GREEN"
        continue
    fi

    # --- PASSO 2: Checagem de Arquivos (Plano B) ---
    # Se não logou, verifica se houve modificação de arquivos recentemente
    if [ -d "\$home_dir" ]; then
        atividade_recente=\$(find "\$home_dir" -type f -mtime -\$DIAS_INATIVOS -print -quit 2>/dev/null)
        if [ -n "\$atividade_recente" ]; then
            log "OK"    "Mantendo '\$user'. Atividade recente em arquivos detectada." "\$C_GREEN"
            continue
        fi
    else
        log "WARN"  "Usuário '\$user' não possui diretório home." "\$C_YELLOW"
    fi

    # --- PASSO 3: Ação de Deleção ---
    # Se chegou aqui: Não está na whitelist + Não logou + Não mexeu em arquivos
    log "DEL"   "USUÁRIO INATIVO DETECTADO: \$user. Iniciando remoção..." "\$C_RED"
    
    # Prepara diretório de backup organizado
    BACKUP_DIR="/var/backups/usuarios_deletados"
    mkdir -p \$BACKUP_DIR
    cd \$BACKUP_DIR || exit
    
    # Executa a remoção com backup
    deluser --remove-home --backup "\$user"
    
    if [ \$? -eq 0 ]; then
        log "SUCCESS" "Usuário '\$user' removido e backup salvo em \$BACKUP_DIR." "\$C_RED"
    else
        log "ERROR"   "Falha ao tentar remover o usuário '\$user'." "\$C_RED"
    fi
done

log "END" "Verificação concluída." "\$C_CYAN"
echo "--------------------------------------------------------------------------------"
EOF

# Permissão de execução
chmod +x /usr/local/bin/limpa_usuarios.sh
echo -e "[ ${GREEN}OK${NC} ] Script principal criado em /usr/local/bin/limpa_usuarios.sh"

# 2. Criar o Serviço Systemd (Com Delay de Segurança)
cat <<EOF > /etc/systemd/system/limpeza-usuarios.service
[Unit]
Description=Limpeza Automatica de Usuarios Inativos
# Garante que rede, disco e logs estejam totalmente carregados
After=network.target local-fs.target time-sync.target

[Service]
Type=oneshot
# Atraso de segurança de 30s para evitar conflito de boot
ExecStartPre=/bin/sleep 30
ExecStart=/usr/local/bin/limpa_usuarios.sh
# Redirecionamento de Logs
StandardOutput=append:/var/log/limpeza_usuarios.log
StandardError=append:/var/log/limpeza_usuarios.log

[Install]
WantedBy=multi-user.target
EOF

echo -e "[ ${GREEN}OK${NC} ] Arquivo de serviço Systemd configurado."

# 3. Recarregar e Ativar
systemctl daemon-reload
systemctl enable limpeza-usuarios.service > /dev/null 2>&1

echo -e "[ ${GREEN}OK${NC} ] Serviço ativado para iniciar no próximo boot."
echo -e "${BLUE}==========================================================${NC}"
echo -e "${GREEN}INSTALAÇÃO CONCLUÍDA COM SUCESSO!${NC}"
echo -e "O log detalhado poderá ser visto em: ${C_YELLOW}/var/log/limpeza_usuarios.log${NC}"
