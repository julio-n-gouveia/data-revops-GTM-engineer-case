# Handoff Silver → Modelagem dimensional

Baseline: f060822fc72a6f8bfb0a2897eb9269bef2063152.
Gate: aprovado com restrições para modelagem, não publicação de KPIs finais.

| Tabela | Grão/chave | Linhas |
|---|---|---:|
| opportunity | opportunity_id | 160 |
| opportunity_detail | ID + categoria + integração; source_row | 253 |
| opportunity_category | ID + categoria | 246 |
| call_data | source_row; unique_id único apenas na população identificada | 867 |
| call_exceptions | source_row; subconjunto call_data | 368 |
| channel_activity | canal + trimestre | 35 |

- Dimensões candidatas: conta, canal, time, categoria, data, integração, responsáveis por função. Validar atributos e chaves antes de materializar; não iniciar SCD sem histórico.
- Fatos candidatos: oportunidade (valor anual DECIMAL por ID), chamada elegível (conta/data), atividade (canal/trimestre); detalhe e bridge preservam relações multivaloradas. Nunca juntar fatos diretamente e somar medidas.
- Cinco IDs Ambiguous: manter no total, excluir de Won/Lost classificados e do denominador de Win Rate classificado, mostrar cobertura e sensibilidade. O estado da linha de detalhe não substitui estado consolidado.
- Categoria: atribuição integral por ID, não aditiva. Chamadas por segmento: contas distintas; total geral direto da fonte. Time/canal únicos por ID, conta pode ter vários canais.
- Chamadas: 499 elegíveis, corte 30/11/2026, 242/499 em 6/12 meses, início exclusivo e fim inclusivo. 368 exceções preservadas, não extrapolar.
- Termos inválidos não imputados; duração bloqueada quando ordem inválida. Owner ausente permanece nulo; não inferir vigência.
- Moeda desconhecida, valor anual estimado não é receita realizada; Q4 pode ser parcial; janelas de aquisição não conciliáveis.
- 4 usos bloqueados: Sales Cycle/Stage Velocity, ROI/CAC, conversão por coorte, vigência/retenção atual.
- Próximo passo: declarar processo, grão, dimensões, fatos e medidas, desenhar modelo antes de construir Gold; testar cardinalidade, totais, não aditividade, fórmulas do tracker e resumos exigidos.
- Sem confirmação de CRM externo. Não alegar certificação comercial ou conclusão do case.
