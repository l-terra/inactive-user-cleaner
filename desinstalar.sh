#!/bin/bash

# Cores
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

clear
echo -e "${RED}==========================================================${NC}"
echo -e "${RED}      REMOVENDO SISTEMA DE LIMPEZA DE USUÁRIOS            ${NC}"
echo -e "${RED}==========================================================${NC}"
echo -e "Iniciando desinstalação..."

# 1. Para e desabilita o serviço systemd
echo -e "Parando serviço..."
systemctl stop limpeza-usuarios.service 2>/dev/null
systemctl disable limpeza-usuarios.service 2>/dev/null

# 2. Remove o arquivo de serviço
if [ -f /etc/systemd/system/limpeza-usuarios.service ]; then
    rm /etc/systemd/system/limpeza-usuarios.service
    echo -e "[ ${GREEN}OK${NC} ] Arquivo de serviço Systemd removido."
else
    echo -e "[ ${YELLOW}INFO${NC} ] Arquivo de serviço não encontrado (já removido?)"
fi

# Recarrega o daemon para o sistema esquecer o serviço
systemctl daemon-reload
systemctl reset-failed

# 3. Remove o Script Principal
if [ -f /usr/local/bin/limpa_usuarios.sh ]; then
    rm /usr/local/bin/limpa_usuarios.sh
    echo -e "[ ${GREEN}OK${NC} ] Script principal removido (/usr/local/bin/limpa_usuarios.sh)."
else
    echo -e "[ ${YELLOW}INFO${NC} ] Script principal não encontrado."
fi

# 4. Remove os Logs gerados
if [ -f /var/log/limpeza_usuarios.log ]; then
    rm /var/log/limpeza_usuarios.log
    echo -e "[ ${GREEN}OK${NC} ] Arquivo de Log removido."
else
    echo -e "[ ${YELLOW}INFO${NC} ] Nenhum log encontrado para remover."
fi

echo -e "${BLUE}==========================================================${NC}"
echo -e "${GREEN}DESINSTALAÇÃO CONCLUÍDA!${NC}"
echo -e "O sistema de limpeza automática foi totalmente desativado."
echo -e ""
echo -e "${YELLOW}NOTA IMPORTANTE:${NC}"
echo -e "Se algum usuário foi deletado anteriormente, o backup dele"
echo -e "AINDA ESTÁ SALVO em: ${BLUE}/var/backups/usuarios_deletados${NC}"
echo -e "Se quiser apagar esses backups, rode manualmente:"
echo -e "sudo rm -rf /var/backups/usuarios_deletados"
