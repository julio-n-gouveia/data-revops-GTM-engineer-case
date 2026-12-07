# Data Quality 03.2 | Investigação forense

Commit executado: 1707899b5cffba712eaa67ae7d32cc63edb21a10

**A — chave tripla:** 253 combinações distintas em 253 linhas; 0 combinações repetidas, 0 linhas envolvidas, 0 linhas com chave ausente. A combinação é única e completa na amostra. A unicidade observada não certifica a chave comercial; preservar linhagem da linha original.

**B — sobreposição:** 18 de 160 IDs apresentam ao menos uma das sete variações/flags investigadas; 68 linhas pertencem a esses IDs. Soma das ocorrências dos flags: 47; IDs com duas ou mais flags: 16. A união conta entidades uma vez; variação não implica erro em todos os casos.

**C — conflitos:** 5 IDs; 2 compartilham categoria entre Won/Lost, 3 compartilham modelo de integração entre Won/Lost. Won com Term End preenchido: 5; Lost com Term End preenchido: 2; Won com Loss Reason preenchido: 0; Lost com Loss Reason preenchido em todas as linhas: 5. São evidências de preenchimento, não prova de ordem temporal ou validade de datas.

**D — hipótese de grão:** 0 combinações triplas com estágios conflitantes. Os cruzamentos mostram a concentração dos conflitos por variedade de categorias/modelos. Mesmo que nenhuma tripla tenha conflito, isso não prova que o estágio pertence à integração; o enunciado define o estágio como atributo do deal.

**E — impacto:** 5 IDs ambíguos, valor anual estimado associado 974,667.00. Cenários extremos de win rate diagnóstico: 25.35% a 28.87%; dependem da premissa de um valor por ID e de não haver outros problemas. O cenário separado é cobertura parcial, não win rate global certificado.

**Disposição candidata:** manter Bronze intacta; chave tripla como grão técnico candidato se o teste passar, sem declarar semântica confirmada. Preservar as associações e diferenças de atributos. Separar os IDs conflitantes para a classificação de estágio; reportar impacto e alternativas. Não descartar valores nem atribuir estágio com base em datas não equivalentes a histórico. Próxima investigação: Call Data. Regras finais e Silver somente após completar Data Quality.

Fonte e Bronze preservadas. Nenhuma correção aplicada.
