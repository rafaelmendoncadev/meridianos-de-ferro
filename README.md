# Meridianos de Ferro

Jogo de estratégia territorial por turnos para Linux. Dispute rotas marítimas e fronteiras em um atlas original de 42 territórios. Comande sua facção contra dois a cinco adversários de IA em uma campanha individual.

![Tabuleiro de Meridianos de Ferro](docs/tabuleiro.webp)

## Jogar

O pacote de distribuição fica em `dist/Instalar-Meridianos-de-Ferro-linux-x86_64.run` quando é gerado a partir do projeto. Ele instala o jogo para o usuário atual e acrescenta atalhos ao menu de aplicativos e à área de trabalho. O executável independente também pode ser aberto diretamente.

- [Instalação, exportação e desinstalação](docs/INSTALACAO.md)
- [Manual do jogador](docs/MANUAL.md)
- [Arquitetura e documentação técnica](docs/TECNICO.md)
- [Validação e relatório dos testes](docs/TESTES.md)

## Abrir o projeto

Importe `project.godot` no Godot 4.5.1 e execute a cena principal. O jogo funciona inteiramente offline. O mapa vetorial e o áudio já estão incluídos no código-fonte. Python é usado somente para regenerar esses recursos, caso sejam modificados.

## Créditos

Atlas, interface, ícone e áudio originais de Meridianos de Ferro. [Godot Engine](https://godotengine.org/) e [fontes incluídas](assets/fonts/) têm os respectivos avisos de licença na distribuição.
