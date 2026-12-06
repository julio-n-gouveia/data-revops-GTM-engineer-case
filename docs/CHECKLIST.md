# Checklist | YipitData

## Preparação
- [x] Recuperar PDF e XLSX originais.
- [x] Interpretar enunciado e registrar modelo conceitual preliminar.
- [x] Preparar estrutura local, notebook de ingestão e checkpoint.
- [x] Publicar estrutura inicial no GitHub e verificar commit.
- [x] Verificar publicação dos originais e documentação específica.
- [x] Executar ingestão Bronze e reconciliar dimensões; cabeçalhos preservados como linhas (interpretação no profiling).
- [x] Data profiling: tipos, nulos, cardinalidades, distribuições, datas e chaves.
- [ ] Data quality: IDs multi-conta, duplicidades, categorias, status, valores, chamadas e cobertura temporal.
- [ ] Documentar correções/flags e produzir Silver; reconciliar registros e valores.
- [ ] Revisar grão, chaves e modelo dimensional; implementar SQL/DuckDB e Gold; testar fan-out e totais.

## Parte 1 | Pipeline and Channel Performance
- [ ] Tracker consolidado por conta, cobrindo Closed Won, Closed Lost e Data Evaluation; explicitar status e preservar múltiplas oportunidades; fórmulas auditáveis.
- [ ] Summary by Source Channel conforme template; fórmulas.
- [ ] Summary by Team conforme template; fórmulas.
- [ ] Summary by Data Category conforme template; fórmulas e política de multiatribuição.
- [ ] Recomendação Scale / Test / Stop, distinguindo resultados observados de incerteza; cerca de meia página.
- [ ] Conferir fórmulas, denominadores, períodos e reconciliar com SQL/Python.

## Parte 2 | Operating Cadence Design
- [ ] Rollout email em inglês: processo semanal detalhado, assíncrono, escalável, ferramentas, responsáveis e visibilidade.
- [ ] Incluir exemplos, pedidos sem resposta por duas semanas, duas contas com mesmo relationship owner e rota inviável.
- [ ] Explicar automação de pesquisa, enriquecimento, mapeamento, drafting e tracking; introdução pessoal pelo relationship owner.
- [ ] Apêndice IA: uso, validações, confiabilidade e limites; preparar revisão ao vivo.
- [ ] Entrega final em Excel/Sheets e Docs/Word/PDF; revisar instruções de submissão.
