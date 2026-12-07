# Data Quality 03.3 | Call Data

Commit executado: 5bbb69571ede08b7652befcfc17696c787535e5a

**A — identidade:** 867 linhas; 500 IDs preenchidos e 500 IDs distintos não vazios; 0 IDs repetidos não vazios. Ausências: Nenhum: 500 linhas; Unique ID, Account, Owner: 367 linhas. Não é seguro atribuir chamada a uma conta sem evidência de vínculo.

**B — duplicatas:** 230 linhas em grupos de duplicatas exatas; 132 excedentes. Por ID ausente/presente, consultar a tabela de distribuição. Entre as 367 linhas sem ID, 213 têm uma única correspondência textual usando os atributos disponíveis e 142 múltiplas. Mesmo uma correspondência única por data não permite recuperar ID/conta com segurança.

**C — datas:** 863 datas convertidas com formatos explícitos; 4 não vazias não convertíveis; 0 datas com mês/dia potencialmente ambíguos. Formato US é premissa; não corrigir datas impossíveis. Consultar a distribuição por presença de ID.

**Leitura:** a distribuição temporal compara cobertura dos registros com e sem ID. Não representa volume certificado de chamadas; concentração ou lacunas podem refletir o processo de exportação.

**D — integridade e elegibilidade:** 500 linhas vinculáveis a contas; 499 elegíveis sob a política estrita de ID único, conta correspondente e data convertível; 499 também possuem owner. Data de corte candidata 2026-11-30. A tabela compara janelas diagnósticas, não KPIs finais; datas ambíguas dependem de confirmação da convenção US. Sem conta, não é possível atribuir chamada ao tracker.

**Disposição candidata:** preservar todos os registros brutos. Não contar chamadas sem identidade/conta recuperável no tracker; registrar separadamente a cobertura e os motivos de exclusão. Manter datas brutas e flags; não imputar data. Adotar a maior data observada apenas como premissa candidata, não confirmação externa. Agregar por conta antes do join. Próximo bloco: qualidade temporal das oportunidades; não iniciar Silver.

Fonte e Bronze preservadas. Nenhuma correção aplicada.
