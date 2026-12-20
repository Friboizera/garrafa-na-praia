# Garrafa na Praia · imagens para Meshy

As imagens em `references/` são renderizações individuais de modelos 3D locais. São referências simplificadas para a direção visual da arte de praia. O arquivo `references/contact_sheet.png` serve apenas para consultar a coleção. Envie cada PNG individualmente em **Image to 3D**.

## Configuração sugerida

1. Abra Image to 3D no [Meshy](https://www.meshy.ai/).
2. Envie uma imagem e gere a geometria. Use qualidade padrão na primeira tentativa.
3. Revise a silhueta em todos os lados. A transparência de PET e água pode precisar de ajuste no Blender ou no Godot.
4. Gere a textura com PBR, se disponível. Use o texto correspondente abaixo no campo de textura, quando a interface oferecer esse campo.
5. Exporte em GLB. Salve o arquivo com o nome indicado em `assets/meshy/generated/`. Execute `python tools/meshy_generate.py install NOME` para instalá-lo no jogo.

## Imagens e prompts de textura

### bottle_still.png · água sem gás

Clear PET still water bottle, subtle pale blue water, glossy turquoise cap, coral pink wrap label with a simple cream droplet icon, realistic molded plastic ridges, no text.

### bottle_sparkling.png · água com gás

Clear PET sparkling water bottle, tiny carbonation bubbles, glossy orange cap, turquoise and golden yellow wrap label with cream bubble icons, realistic molded plastic ridges, no text.

### palm.png · coqueiro

Tropical coconut palm, curved fibrous brown ringed trunk, layered green pinnate fronds with individual leaflets, a few green coconuts, natural weathered bark.

### shell.png · concha

Natural peach and ivory scallop shell, fine radial ribs, subtle pearlescent ridges and weathered edges, realistic beach collectible.

### starfish.png · estrela-do-mar

Natural orange coral starfish, five tapered arms, fine raised granular surface and warm subtle variations, realistic marine texture.

### driftwood.png · madeira de praia

Sun bleached coastal driftwood branch, pale warm brown, rough fibrous wood grain, irregular weathered edges and small branches.

### sea_glass.png · vidro de mar

Small rounded translucent sea glass pebble, muted turquoise green, softly frosted worn edges, subtle glossy highlights.

## O que gerar primeiro

Comece pelas duas garrafas, que aparecem em todas as jogadas. Depois experimente o coqueiro e os detalhes da praia. A areia, o oceano e o tabuleiro já são construídos no cenário 3D do jogo, com animação de ondas no Godot. A imagem geral da praia continua sendo a referência de composição.

## Créditos e execução por API

O script `tools/meshy_generate.py` usa a API v2 do Meshy. A API exige um plano com acesso à API. Confira os [preços atuais](https://docs.meshy.ai/en/api/pricing) antes de gerar. O plano padrão do script usa Meshy 7.5, textura PBR 2K e GLB. A estimativa consultada foi de 30 créditos por modelo, 210 pelos sete e 420 para duas tentativas de cada. Tentativas adicionais e outras configurações podem mudar o custo.

O uso pelo site depende do plano e dos limites de download e licença. Confira a [página de planos](https://docs.meshy.ai/en/webapp/pricing).

```powershell
python tools/meshy_generate.py plan
# Defina MESHY_API_KEY apenas no seu terminal, sem compartilhar a chave.
python tools/meshy_generate.py submit bottle_still --confirm-cost
python tools/meshy_generate.py resume bottle_still
python tools/meshy_generate.py install bottle_still
```

`submit` envia a imagem ao Meshy e consome créditos. `resume` consulta a tarefa existente sem criar outra. Use `install` depois de conferir o GLB. O comando `install` também aceita um GLB salvo manualmente em `generated/NOME.glb`. Para substituir uma instalação, acrescente `--replace`.

O Godot ajusta a escala e centraliza modelos instalados. Confira a orientação vertical das garrafas e a base dos objetos no editor. Os coqueiros gerados pelo Meshy podem precisar de folhas separadas no Blender para receber a animação de vento por fronde.
