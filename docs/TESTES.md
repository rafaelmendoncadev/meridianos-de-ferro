# Relatório de testes

**Ambiente** — Godot 4.5.1, Linux Mint 22.3 x86_64, renderizador Compatibility, Mesa Intel Iris Xe. Os testes usaram diretórios de dados temporários.

| Suíte | Cobertura |
| --- | --- |
| Motor | Identificadores, 42 polígonos, adjacências simétricas, conectividade e rotas marítimas |
| Motor | Distribuição dispersa e regional de três a seis participantes, cálculo de reforços e bônus |
| Motor | Ordenação dos dados, defesa em empates, probabilidades, limites, exércitos mínimos e ações ilegais |
| Motor | Conquista, ocupação, remanejamento, eliminação, rodadas e alternância de jogadores |
| Motor | Combinações de cartas, curingas, progressão de reforços e reciclagem do baralho |
| Motor | Missões de região, domínio, guarnição, eliminação, regra alternativa e vitória automática |
| Motor | Substituição de salvamentos, retomada durante ocupação e estados dos dois geradores |
| Motor | Partidas completas entre IAs de níveis fácil, normal e difícil, com objetivos e conquista mundial |
| Interface | Menu individual, quantidade de adversários de IA, zoom e cliques nos polígonos |
| Interface | Fortificação, combate automático, ocupação, remanejamento, compra, troca de cartas e passagem pela IA |
| Interface | Salvamento manual, retomada individual inclusive durante ocupações e preservação de campanhas antigas no histórico |

Na execução registrada, a suíte do motor passou **33.957 verificações** com **12 campanhas completas** e **16.247 decisões de IA**. As configurações testadas incluíram mesas com três, quatro, cinco e seis facções. A suíte gráfica passou **60 verificações**, acionando os controles da partida em uma janela real.

## Reproduzir

Execute na raiz do projeto. Use um executável Godot 4.5.1 com o nome `godot` ou substitua pelo caminho disponível.

```bash
godot --headless --path . --editor --import --quit
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . --script res://tests/rules_test.gd
XDG_DATA_HOME="$(mktemp -d)" godot --path . --script res://tests/interface_test.gd
```

O teste gráfico pode registrar capturas em um diretório já existente indicado pela variável `MERIDIANOS_CAPTURAS`.

## Distribuição

A exportação Linux x86_64 foi aberta com os recursos incorporados. O instalador e o executável passaram a verificação SHA-256 do pacote. Em um perfil isolado, foram verificadas instalação, criação dos atalhos, execução do binário instalado e desinstalação com preservação de um arquivo de partida. No perfil real do Linux Mint, o ícone e os dois atalhos foram instalados e a janela do jogo abriu pelo atalho da área de trabalho.
