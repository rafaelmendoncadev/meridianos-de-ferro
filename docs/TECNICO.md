# Documentação técnica

**Motor** — Godot 4.5.1, GDScript, renderização Compatibility e interface em português brasileiro. O jogo é autocontido e não usa rede em tempo de execução.

| Módulo | Responsabilidade |
| --- | --- |
| `core/` | Máquina de estados, reservas, turnos, transferência de propriedade, vitória e estatísticas |
| `board/` | Atlas vetorial original, polígonos, centros de marcadores, grafo de adjacências e rotas |
| `combat/` | Comparação de dados, baixas e probabilidade de conquista por programação dinâmica |
| `ai/` | Escolha de fortificação, ataques, ocupação e remanejamento pelos mesmos métodos do jogador |
| `cards/`, `missions/` | Baralho, trocas progressivas, missões e detecção de cumprimento |
| `saves/` | Salvamento com versão, verificação de tipo e recuperação do estado |
| `ui/`, `scenes/` | Menus, atlas, opções da partida, dados, janela de transferência e relatórios |
| `audio/`, `assets/` | Música e efeitos sintetizados, ícone, tipografia e controle de volume |
| `tools/` | Regeneração do atlas e áudio com Python 3 |
| `scripts/` | Empacotamento, instalador e desinstalador para Linux |
| `tests/` | Testes do motor e da interface |

A cena cria a interface e solicita ações a `core/match.gd`. Os métodos do motor validam fase, propriedade, adjacência, reservas e limites. Cada território mantém um exército de guarnição. Uma conquista registra o número mínimo no destino e bloqueia o avanço enquanto a quantidade final de ocupação estiver pendente. A IA lê sua própria missão, o mapa público e o próprio baralho. Ela usa um gerador independente do gerador de dados do motor.

O arquivo `atlas.json` é produzido por recorte vetorial de células sobre seis contornos originais desenhados manualmente. O carregador compartilha o mesmo grafo entre seleção, motor e IA. O relevo, o oceano e os dados são renderizados pela interface. Os dados projetam um cubo que gira em três eixos e mostram a face do resultado após a rolagem.

As partidas ficam em `user://partidas/`. No Linux, o padrão é `~/.local/share/godot/app_userdata/Meridianos de Ferro/partidas/`. O armazenamento grava um arquivo temporário e o renomeia sobre o salvamento anterior. A fase, as ocupações em aberto, os objetivos, as mãos, as estatísticas e os estados dos geradores são gravados. Preferências ficam em `user://configuracoes.cfg`.

As origens das fontes e do motor estão registradas nos respectivos arquivos em `assets/fonts/` e `docs/licencas/`. Para regenerar os polígonos ou o áudio, execute `python3 tools/generate_board.py` ou `python3 tools/generate_audio.py`. Para gerar o instalador, siga [Instalação](INSTALACAO.md).
