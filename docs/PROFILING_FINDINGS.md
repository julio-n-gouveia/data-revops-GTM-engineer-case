# Data Profiling | Resultados executados

Escopo: linhas de dados das três fontes; sem tratamento persistente e sem KPIs finais.

### Evidência estrutural
opportunities: 253 linhas × 17 campos; calls: 867 linhas × 4 campos; channels: 35 linhas × 4 campos. Os campos correspondem ao dicionário do enunciado; a unicidade e validade ainda precisam ser avaliadas. Não existe coluna explícita de criação da oportunidade ou histórico de mudanças de etapa; velocidade de progressão não é diretamente observável. Não há porte ou setor da empresa como atributos explícitos.

### Evidência de completude
calls.Unique ID: 57.67% preenchido, calls.Account: 57.67% preenchido, calls.Owner: 57.67% preenchido, opportunities.Term End: 30.04% preenchido, opportunities.Loss Reason: 75.89% preenchido, opportunities.Evaluation End Date: 84.98% preenchido, opportunities.Partnerships Owner: 91.70% preenchido, opportunities.Data Strategy Owner: 94.07% preenchido. Ausências podem ser válidas conforme estágio ou contrato. A tabela de Loss Reason por estágio é evidência para os testes condicionais de Data Quality, não uma ordem de preenchimento.

### Evidência de granularidade
distinct_ids: 160, multirow_ids: 34, multicategory_ids: 32, cross_account_ids: 0, multistage_ids: 5, ids_with_multiple_values: 0. Contas distintas na visão textual original: 83. Repetição legítima por categoria sustenta a hipótese de bridge; IDs multi-conta, conflitos de estágio e valor exigem testes específicos. A contagem de valores distintos usa texto com trim, não equivalência monetária já validada. Não somar valor por linha antes de resolver o grão.

**Est. Annual Deal Value:** n=253, média=401,285.68, mediana=396,667.00, assimetria=0.34 (assimetria pequena pela regra exploratória |skew|≤0,5); a média supera a mediana. A faixa central Q1–Q3 vai de 100,000.00 a 680,004.00; 0 candidatos pelo IQR e 0 valores não vazios não convertíveis. Isso orienta o exame dos extremos e da representatividade da média. Não prova normalidade, erro ou desempenho comercial; neste grão repetições podem influenciar a distribuição.

**Outreach Volume:** n=35, média=86.17, mediana=13.00, assimetria=2.14 (cauda à direita); a média supera a mediana. A faixa central Q1–Q3 vai de 9.00 a 37.50; 7 candidatos pelo IQR e 0 valores não vazios não convertíveis. Isso orienta o exame dos extremos e da representatividade da média. Não prova normalidade, erro ou desempenho comercial; neste grão repetições podem influenciar a distribuição.

**Meetings Held:** n=35, média=8.86, mediana=7.00, assimetria=1.05 (cauda à direita); a média supera a mediana. A faixa central Q1–Q3 vai de 5.00 a 11.00; 2 candidatos pelo IQR e 0 valores não vazios não convertíveis. Isso orienta o exame dos extremos e da representatividade da média. Não prova normalidade, erro ou desempenho comercial; neste grão repetições podem influenciar a distribuição.

**Leitura:** a mediana de 13 está na região dos valores baixos; a média de 86.17 desloca-se para a direita. Os poucos valores altos influenciam a média. A unidade é canal-trimestre, não oportunidade; verificar as diferenças estruturais entre canais antes de interpretar extremos como erros.

**opportunities.Opportunity Stage:** 3 categorias preenchidas; maior frequência: Closed Lost (192 linhas, 75.9% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**opportunities.Data Category:** 19 categorias preenchidas; maior frequência: Enterprise Cloud Spend Data (49 linhas, 19.4% de todas as linhas); 5 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**opportunities.Source Channel:** 7 categorias preenchidas; maior frequência: Cold Outbound (113 linhas, 44.7% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**opportunities.Team Name:** 5 categorias preenchidas; maior frequência: Gold Golems (195 linhas, 77.1% de todas as linhas); 1 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**opportunities.Partner Status:** 2 categorias preenchidas; maior frequência: Prospect (183 linhas, 72.3% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**opportunities.Integration Model:** 3 categorias preenchidas; maior frequência: Aggregated Flat File (202 linhas, 79.8% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**opportunities.Opportunity Type:** 2 categorias preenchidas; maior frequência: New Partnership (133 linhas, 52.6% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**opportunities.Loss Reason:** 15 categorias preenchidas; maior frequência: Bad Fit/Timing - Not a need/Deprioritized (58 linhas, 22.9% de todas as linhas); 3 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**opportunities.Consolidated Owner:** 15 categorias preenchidas; maior frequência: Sophia Wilson (84 linhas, 33.2% de todas as linhas); 6 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**opportunities.Partnerships Owner:** 7 categorias preenchidas; maior frequência: Sophia Wilson (84 linhas, 33.2% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**opportunities.Data Strategy Owner:** 22 categorias preenchidas; maior frequência: Abigail Adams (60 linhas, 23.7% de todas as linhas); 6 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**calls.Owner:** 14 categorias preenchidas; maior frequência: Sophia Wilson (119 linhas, 13.7% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**channels.Source Channel:** 7 categorias preenchidas; maior frequência: Cold Outbound (5 linhas, 14.3% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**channels.Quarter:** 5 categorias preenchidas; maior frequência: 2025 Q4 (7 linhas, 20.0% de todas as linhas); 0 categorias com até duas ocorrências. A concentração indica composição e suporte amostral, não eficiência. A raridade pode limitar comparação futura.

**Leitura:** das 253 linhas, 192 são Closed Lost, 18 estão em Data Evaluation e 43 são Closed Won. A cascata reconcilia categorias mutuamente exclusivas por linha; não é histórico de avanço. Há IDs repetidos e conflitos de estágio; não calcular conversão por este gráfico.

**opportunities.Term Start:** 2025-10-28 a 2027-02-01; 2 falhas de parsing não vazias; 2 meses sem registros válidos no intervalo. Lacuna não prova falta de cobertura da operação; a data representa contract start date.

**opportunities.Term End:** 2025-12-27 a 2027-07-30; 0 falhas de parsing não vazias; 3 meses sem registros válidos no intervalo. Lacuna não prova falta de cobertura da operação; a data representa contract end date.

**opportunities.Evaluation End Date:** 2025-12-20 a 2027-07-07; 1 falhas de parsing não vazias; 6 meses sem registros válidos no intervalo. Lacuna não prova falta de cobertura da operação; a data representa evaluation end date.

**calls.Date:** 2025-12-01 a 2026-11-30; 4 falhas de parsing não vazias; 0 meses sem registros válidos no intervalo. Lacuna não prova falta de cobertura da operação; a data representa call date.

**Channel Activity:** trimestres observados: 2025 Q4, 2026 Q1, 2026 Q2, 2026 Q3, 2026 Q4. A contagem de canais por trimestre indica cobertura do arquivo, não se houve ausência operacional. Falta confirmar data de corte e comparabilidade das janelas de chamadas, oportunidades e atividades. Velocidade de progressão não pode ser inferida das datas contratuais.

**opportunities ↔ calls (Account):** 83 chaves em comum, 0 apenas na esquerda e 0 apenas na direita. Correspondência após trim/casefold: 83. Não correspondência pode ser legítima (ex.: conta sem chamada registrada) ou problema de identidade.

**opportunities ↔ channels (Source Channel):** 7 chaves em comum, 0 apenas na esquerda e 0 apenas na direita. Correspondência após trim/casefold: 7. Não correspondência pode ser legítima (ex.: conta sem chamada registrada) ou problema de identidade.

**Fan-out observado:** para 83 contas correspondentes, um JOIN cru produziria 1493 linhas a partir de 253 linhas de oportunidades e 500 linhas de chamadas correspondentes. Isso demonstra por que devemos agregar chamadas por conta antes de enriquecer o tracker; não somar diretamente medidas após esse join.

### Testes para a próxima etapa
- Identidade: uma oportunidade não pode pertencer a várias contas; investigar IDs conflitantes e combinações repetidas.
- Atributos e valor: verificar estágio, owners, canal, categorias e natureza de valores diferentes/repetidos por ID.
- Completude condicional: Loss Reason conforme estágio; datas contratuais conforme status.
- Validade temporal: parsing, ordem e janela de referência documentada.
- Integridade relacional: cobertura de contas/canais e efeito dos joins.
- Numéricos: domínio, unidade, extremos e reconciliação antes de escolher política de agregação.

**Gate de profiling:** inventário, completude, chaves, distribuições, tempo e relações executados. Hashes Bronze e fonte preservados. Próxima etapa: Data Quality; não houve tratamento, certificação dos KPIs ou decisão comercial.
