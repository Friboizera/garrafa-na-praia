# GDD — Garrafa na Praia

## Visão

Jogo da velha casual para duas pessoas, ambientado numa praia tropical. Em vez de X e O, cada pessoa lança um tipo de garrafa. Estratégia escolhe a casa; sorte decide se a garrafa fica em pé.

## Pilares de experiência

- **Suspense curto:** a garrafa gira, quica e só então revela o resultado.
- **Leitura imediata:** garrafas em pé pontuam; garrafas caídas são falhas e deixam a casa disponível.
- **Clima tropical realista:** areia clara com microtextura e detalhes naturais, mar azul profundo com ondas que avançam e recuam na arrebentação, palmeiras com frondes animadas ao vento e iluminação quente equilibrada.

## Partida

- Antes da partida, Jogador 1 escolhe água sem gás ou com gás; Jogador 2 recebe o outro tipo. O botão de sorteio escolhe aleatoriamente quem começa.
- Tabuleiro de 3 × 3 casas.
- Dois jogadores locais alternam turnos: Água normal (laranja) e Água com gás (turquesa/rosa).
- No turno, o jogador escolhe uma casa livre e lança sua garrafa.
- O sorteio usa uma bolsa de 20 resultados embaralhados: 10 em pé e 10 caídas. A ordem é aleatória e cada bloco completo fica equilibrado em 50/50, evitando sequências muito enviesadas em amostras pequenas.
- Garrafa em pé ocupa a casa e vale para uma linha de três do mesmo jogador.
- Garrafa caída permanece na areia por 2 segundos, pisca durante 3 segundos e desaparece. Ela não ocupa a casa, que pode receber um novo lançamento no turno de qualquer jogador.
- Três garrafas em pé do mesmo jogador em linha vencem. Se nenhuma das oito linhas puder ser completada por qualquer jogador, a partida termina em empate antecipado, mesmo com casas livres.
- Ao vencer, uma faixa vermelha atravessa a linha de garrafas e aparece “Parabéns, Jogador [n]! [tipo de água] venceu a partida!”.

## Animação da jogada

Selecionar uma casa dispara um de quatro ritmos com cambalhotas num plano vertical: lançamento rápido, giro curto, giro acrobático ou giro longo. Cada ritmo pode terminar em pé ou caída; o resultado não depende da animação. A aterrissagem acrescenta partículas de areia, anel de impacto e leve balanço de câmera. Peças caídas piscam após 2 segundos e somem 3 segundos depois.

## Direção visual

- O horizonte do mar recebe nuvens em camadas com deslocamento lento. A vista da praia mostra dunas suaves e duas serras sobrepostas com tonalidade atmosférica.

A imagem `Beach_tic-tac-toe_game_environment_eebc3cba.jpg` é **referência de estilo**, não tela de fundo final: ela define areia quente, mar claro, vegetação tropical, luz de fim de tarde e garrafas plásticas coloridas. O jogo deve reconstruir o tabuleiro sem garrafas pré-renderizadas, para que as peças sejam objetos 3D controlados pelo jogo.

- Câmera posicionada na areia e voltada para o mar: o tabuleiro fica em primeiro plano e o oceano forma o fundo. O ângulo deve permitir ler e clicar nas nove casas; a altura e a inclinação final serão escolhidas pelas prévias de câmera.
- Botão de vista alterna suavemente entre o lado do mar e o lado da praia; arrastar com o botão direito permite orbitar livremente em 360°. Usar lente mais aberta e apontar além do tabuleiro para mantê-lo no primeiro plano e dar largura à paisagem escolhida. A praia continua para além da área de jogo e o oceano ocupa o horizonte, sem bordas próximas no enquadramento.
- Paleta: dourado areia, turquesa oceano, coral/rosa e laranja.
- Garrafas de silhueta igual e rótulos contrastantes, sem marcas reais.
- Água sem gás usa rótulo rosa e tampa turquesa. Água com gás usa rótulo turquesa e amarelo com tampa laranja.
- As peças de praia e as garrafas são modelos 3D independentes. O pacote em `assets/meshy/` contém referências e prompts para versões opcionais no Meshy.
- Areia com grão e microrelevo, faixa de areia úmida, conchas em forma de leque, espuma e coqueiros com folhas em camadas emolduram o tabuleiro; manter a área jogável limpa.
- Interface em cartões de areia clara, texto azul-petróleo e acentos turquesa, coral e amarelo-sol. Luz de dia quente com contraste confortável; evitar reflexos estourados em garrafas e água.
- **Abertura:** painel central de boas-vindas com título, instruções em três passos, escolha do tipo de água do Jogador 1, sorteio do primeiro jogador e botão para começar.
- **Partida:** HUD compacto no topo com turno e chance, legenda dos dois tipos de garrafa, controles de câmera e reinício sempre visíveis sem cobrir o tabuleiro.
- **Encerramento:** painel central de vitória ou empate com mensagem curta e botão de revanche; a linha vencedora vermelha permanece legível no cenário.

## Escopo do protótipo

Godot 4, jogo local para duas pessoas, cenário 3D feito no Blender, garrafas `.glb`, mouse, reinício de partida, quatro ritmos de giro, resultado 50/50, condição de vitória e empate.

## Plano de produção

1. Refinar a apresentação das fases inicial, intermediária e final com a paleta tropical e leitura clara.
2. Polir o lançamento: rotação, arco, quique, sombra, areia e som.
3. Refinar os modelos `.glb` e os materiais do cenário, incluindo textura de areia gerada e luz equilibrada.
4. Validar alinhamento de câmera, tabuleiro e controles no Godot em diferentes resoluções.
5. Adicionar opções de acessibilidade e áudio.

## Fora do primeiro protótipo

Multiplayer online, física totalmente simulada, campanha, loja e animação contínua detalhada do mar.
