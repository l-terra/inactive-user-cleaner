#!/bin/bash

# --- CONFIGURAÇÃO ---
DIAS_INATIVOS=90
DIRETORIO_HOMES="/home/users"
# Adicione aqui os usuários que NUNCA devem ter a pasta apagada
WHITELIST="root admin siga"
LOG_FILE="/var/log/limpeza_usuarios.log"

# Cores para o terminal
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() {
    echo -e "$(date '+%Y-%m-%d %H:%M:%S') $1" | tee -a "$LOG_FILE"
}

log "${GREEN}[START] Iniciando verificação de diretórios em $DIRETORIO_HOMES${NC}"

# Captura quem logou nos últimos X dias
LOGADOS_RECENTES=$(last --since "-${DIAS_INATIVOS} days" | awk '{print $1}' | sort -u)

for folder_path in "$DIRETORIO_HOMES"/*; do
    # Garante que é um diretório e que não está vazio
    [ -d "$folder_path" ] || continue
    
    usuario=$(basename "$folder_path")

    # 1. Validação de Whitelist
    if [[ " $WHITELIST " =~ " $usuario " ]]; then
        log "${YELLOW}[SKIP]${NC} Usuário '$usuario' protegido pela whitelist."
        continue
    fi

    # 2. Verificação de Inatividade por Arquivos
    # Procura se algum arquivo foi modificado/criado nos últimos X dias
    atividade=$(find "$folder_path" -maxdepth 2 -mtime -$DIAS_INATIVOS | head -n 1)

    if [ -n "$atividade" ]; then
        log "${GREEN}[KEEP]${NC} Usuário '$usuario' possui atividade recente em arquivos."
        continue
    fi

    # 3. Verificação de Reforço pelo comando 'last'
    # Se o nome (ou parte dele) estiver nos logados recentes, mantemos
    if echo "$LOGADOS_RECENTES" | grep -qw "$usuario"; then
        log "${GREEN}[KEEP]${NC} Usuário '$usuario' detectado no histórico de logins recentes."
        continue
    fi

    # 4. Ação de Remoção
    log "${RED}[DELETE]${NC} Usuário '$usuario' inativo há mais de $DIAS_INATIVOS dias. Removendo pasta local..."
    echo "Executando: rm -rf \"$folder_path\""
    #rm -rf "$folder_path"
    
    if [ $? -eq 0 ]; then
        log "${RED}[SUCCESS]${NC} Pasta de '$usuario' removida com sucesso."
    else
        log "${RED}[ERROR]${NC} Falha ao remover pasta de '$usuario'."
    fi
done

log "${GREEN}[END] Ciclo de limpeza finalizado.${NC}"