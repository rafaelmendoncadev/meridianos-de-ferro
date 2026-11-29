# Instalação no Linux

O jogo é distribuído para **Linux x86_64 (64 bits)**. A compilação usa Godot no modo Compatibility. É necessário um ambiente gráfico com OpenGL 3.3 ou OpenGL ES 3.0. A execução foi verificada no Linux Mint 22.3.

## Usar o instalador

A partir da pasta do projeto ou com o arquivo de distribuição aberto em um terminal:

```bash
chmod +x dist/Instalar-Meridianos-de-Ferro-linux-x86_64.run
./dist/Instalar-Meridianos-de-Ferro-linux-x86_64.run
```

Depois, abra **Meridianos de Ferro** pelo menu de aplicativos ou pelo atalho na área de trabalho. O executável, o ícone, o manual e as licenças ficam em `${XDG_DATA_HOME:-$HOME/.local/share}/meridianos-de-ferro`. A instalação ocorre no perfil que executou o arquivo.

Para usar diretamente o executável exportado:

```bash
./dist/meridianos-de-ferro.x86_64
```

Para desinstalar o jogo e preservar as partidas:

```bash
./dist/Instalar-Meridianos-de-Ferro-linux-x86_64.run --uninstall
```

## Gerar a distribuição

Instale o [editor Godot 4.5.1 e os modelos de exportação da mesma versão](https://godotengine.org/download/archive/4.5.1-stable/). No terminal, use o caminho para seu executável do Godot se o comando `godot` estiver em outro local.

```bash
mkdir -p dist
godot --headless --path . --editor --import --quit
godot --headless --path . --export-release "Linux x86_64" dist/meridianos-de-ferro.x86_64
./scripts/build-installer.sh
(cd dist && sha256sum -c SHA256SUMS)
```

O preset incorpora os dados do jogo ao executável. O instalador acompanha o ícone, o manual e os avisos de licença do Godot e das fontes.
