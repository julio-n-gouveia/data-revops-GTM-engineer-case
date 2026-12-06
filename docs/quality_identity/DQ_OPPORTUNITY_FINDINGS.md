# Data Quality 03.1 | Identidade

Commit executado: d3fe5ea79766145c498b6543fffd245c9a309877

**DQ-OP-01:** 160 IDs; 0 linhas sem ID, 0 IDs multi-conta (0 linhas), 0 IDs com conta ausente. Teste de identidade aprovado para a regra do enunciado. Não certifica acurácia externa.

**DQ-OP-02:** 7 combinações repetidas, 14 linhas envolvidas e 7 ocorrências excedentes da chave. Duplicatas exatas: 0 linhas. Se os atributos diferem, deduplicar por chave apagaria evidência; uma bridge futura pode guardar associações distintas, mas a resolução dos atributos do negócio é outra decisão.

**DQ-OP-03:** 5 IDs com múltiplos estágios, envolvendo 10 linhas. Combinações: Closed Lost + Closed Won: 5 IDs. Sem histórico, não é seguro impor prioridade Won/Lost/Evaluation. Bloquear classificação definitiva desses IDs até definir política documentada; não excluir as linhas brutas.

**DQ-OP-04:** divergências não vazias por atributo: Opportunity Stage: 5 IDs; Term Start: 8 IDs; Term End: 1 IDs; Integration Model: 8 IDs; Evaluation End Date: 11 IDs; Loss Reason: 10 IDs. Não confundir atributo multivalorado, ausência parcial e conflito comercial. Definir uma política por atributo; não escolher primeira linha.

**DQ-OP-05:** 0 IDs com valores numéricos distintos, 0 linhas não convertíveis/ausentes, 34 IDs multi-linha com valor constante. Soma de linhas: 101,525,276.00; cenário de um valor por ID consistente: 57,423,170.00. O contraste demonstra risco de dupla contagem; não é receita nem valor ganho, e o cenário não foi aprovado como política final.

**Disposição intermediária:** identidade por conta testada; a chave ID+categoria não é única no raw; estágio ambíguo exige resolução; valor constante sustenta grão por oportunidade, sem autorizar agregação final. Próximos blocos: qualidade das chamadas, datas, canais e completude condicional. Não somar contagens de regras sobrepostas.

Bronze e XLSX preservados. Nenhum tratamento executado. Data Quality permanece em andamento.
