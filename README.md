# Garrafa na Praia

Protótipo 3D jogável de jogo da velha feito em Godot 4. A praia, o mar, o tabuleiro e as garrafas são assets 3D; a imagem de referência enviada fica guardada na raiz do projeto como `Beach_tic-tac-toe_game_environment_eebc3cba.jpg`.

## Abrir e jogar

1. Baixe a versão estável padrão do Godot 4 para Windows em [godotengine.org/download/windows](https://godotengine.org/download/windows/). Não precisa do Blender para abrir este protótipo.
2. Extraia o arquivo baixado e execute o Godot.
3. Na tela de projetos, escolha **Importar** e selecione este arquivo `project.godot`.
4. Abra o projeto e pressione **F5** ou o botão ▶ para jogar.

## Regras implementadas

- A tela inicial deixa escolher qual tipo de água fica com o Jogador 1; o Jogador 2 recebe o outro tipo. Um botão sorteia quem começa.
- O botão no canto superior alterna a câmera entre vistas panorâmicas do mar e da praia com um giro suave; lente ampla e enquadramento além do tabuleiro deixam a paisagem ocupar mais da tela. Segure o botão direito e arraste para orbitar livremente em 360°.
- Dois jogadores alternam entre Água sem gás (rótulo rosa e tampa turquesa) e Água com gás (rótulo turquesa e tampa laranja).
- Clique em uma das nove casas para lançar a garrafa.
- O sorteio embaralha dez sucessos e dez falhas por bloco de vinte lançamentos. Em pé ocupa a casa e conta para a linha; caída pisca após 2 segundos, desaparece após mais 3 e deixa a casa livre.
- Há quatro ritmos de animação: lançamento rápido, giro curto, giro acrobático e giro longo. O resultado é independente do ritmo.
- As garrafas usam PET tintado e menos especular para os rótulos e as silhuetas permanecerem legíveis sob a iluminação tropical.
- Três garrafas em pé do mesmo jogador em linha vencem. A partida termina em empate assim que todas as linhas possíveis estiverem bloqueadas para ambos, mesmo com casas livres.

## Apresentação da partida

- **Abertura:** painel tropical de boas-vindas com regras em três passos, seleção da água do Jogador 1, sorteio de quem começa e botão para iniciar.
- **Durante o jogo:** HUD compacto de turno e chance, legenda das garrafas e controles de câmera/reinício, mantendo o tabuleiro visível.
- **Resultado:** painel de vitória ou empate com mensagem e botão de revanche; a faixa vermelha marca a linha vencedora no cenário.
- A interface usa cartões em tom de areia, texto azul-petróleo e detalhes turquesa e amarelo, com contraste pensado para a luz de praia.

## Estrutura

- `project.godot`: configuração do projeto.
- `scenes/main.tscn`: cena inicial.
- `scripts/game.gd`: geração do cenário, interface, garrafas, animações e regras.
- `Beach_tic-tac-toe_game_environment_eebc3cba.jpg`: arte-base enviada como referência visual.
- `assets/models/coastal/`: sete modelos locais em GLB, incluindo garrafas, coqueiro e objetos de praia.
- `assets/blender/build_meshy_pack.py`: gera os modelos locais e seus PNGs de referência.
- `assets/blender/build_beach_scene.py`: gera a areia e a superfície do oceano em `assets/models/beach_environment.glb`. A espuma e os detalhes do tabuleiro são renderizados pelo jogo.
- `assets/meshy/PROMPTS.md`: instruções e prompts para gerar versões no Meshy. As imagens individuais ficam em `assets/meshy/references/`.
- `tools/meshy_generate.py`: integração opcional com a API do Meshy e instalação de GLBs revisados em `assets/models/meshy/`.
- A areia usa mapas PBR tileáveis de albedo e normal em 768 × 768, com ruído fractal em várias escalas para dar cor e microrelevo sem repetir um padrão de quadrados.
- O albedo `assets/textures/sand_tropical_albedo.png` foi gerado com o AI Texture Generator e entra de forma sutil na cor da areia, para não impor suas ondulações repetidas; o Blender mantém o grão e o mapa de normal procedural. A iluminação usa sol quente lateral e preenchimento ambiente contido.
- A paisagem usa oceano azul profundo com ondas animadas por shader e folhas das palmeiras que balançam suavemente. O tabuleiro fica em primeiro plano, com botão de vista e arrasto com o botão direito para alternar/orbitar; as prévias de altura e inclinação estão em `assets/blender/preview/`.
- O shader do oceano desloca as ondas em direção à praia e anima uma faixa de espuma na arrebentação; as copas usam frondes separadas para reagirem ao vento.
- `assets/blender/preview/bottles_preview.png`: render de conferência das garrafas.
- `assets/blender/preview/beach_scene_preview.png`: prévia de arte do cenário e das garrafas.

O Blender portátil está em `%LOCALAPPDATA%\Programs\BlenderPortable\blender-5.3.1-windows-x64\blender.exe`. Para regenerar os assets no PowerShell, abra um terminal na pasta do projeto e rode:

```powershell
$blender = "$env:LOCALAPPDATA\Programs\BlenderPortable\blender-5.3.1-windows-x64\blender.exe"
& $blender --background --python assets/blender/build_bottles.py
& $blender --background --python assets/blender/build_beach_scene.py
& $blender --background --python assets/blender/build_meshy_pack.py
```

Godot usa os `.glb`; os `.blend` editáveis ficam em `assets/blender/source/`, numa pasta marcada para não serem importados automaticamente.

As garrafas têm silhueta própria, tampa com ranhuras, líquido, rótulos distintos e bolhas para a água com gás. O cenário é gerado no Blender e carregado pelo Godot como GLB. O tabuleiro visual e as áreas clicáveis são alinhados pela câmera em perspectiva. Os fontes `.blend` podem ser abertos para edição e regenerados com os scripts em `assets/blender/`.
