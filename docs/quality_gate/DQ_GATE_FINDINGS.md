# Data Quality 03.7 | Quality Gate

Commit executado: 0e27611bce02022caf8b678589385a0c0c5e44b9

**A:** cinco sidecars publicados reconciliados por chave, com cobertura exata e unicidade. O registro 03.1 é por regra e será incorporado abaixo. Hashes identificam os artefatos lidos; isto não certifica dados do CRM externo.

**B:** proposta de uma linha por ID preserva todas as categorias/integrações em detalhe. Status Ambiguous mantém o ID no total de oportunidades, mas fora do numerador e denominador do Win Rate entre fechados classificados. Reportar quantidade, valor e cobertura ambígua separadamente; mostrar sensibilidade quando material.

**C:** consolidação por conta não significa escolher um estágio único. Manter resumo de conta + detalhe de oportunidade. As métricas por categoria e as chamadas por segmentos de conta são não aditivas; total geral deve ser calculado diretamente do fato, nunca somando colunas de categorias/times com sobreposição de contas.

**D:** as populações elegíveis dependem do uso. As 6 linhas temporais sinalizadas não são excluídas de contagem de oportunidades. O filtro estrito de chamadas deixa 368 linhas não elegíveis para atribuição temporal por conta. A cobertura não é garantia de completude do CRM.

**F:** todas as métricas solicitadas podem ser construídas de forma observacional ou condicional. As quatro interpretações que exigem fontes ausentes ficam bloqueadas. A matriz governa a entrega formula-driven, não substitui as fórmulas.

**G — gate de entrada:** APROVADO COM RESTRIÇÕES para implementar Silver conforme políticas documentadas, sujeito à revisão de Julio. Nenhum KPI final certificado; nenhuma transformação aplicada; validação pós-tratamento e idempotência pendentes. Bronze e XLSX intactos.
