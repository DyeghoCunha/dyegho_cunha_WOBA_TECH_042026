# Cenario B — Dados para Alem de BI

> O time de Produto quer lancar uma feature de recomendacao de espacos para colaboradores, baseada em historico de reservas, preferencias e localizacao.

## 1. Como estruturar os dados para produto (nao apenas BI)

A modelagem para consumo de produto difere de BI em tres aspectos fundamentais:

**Latencia:** BI tolera dados com horas de atraso. Produto precisa de dados frescos o idealmente near real-time para recomendacoes contextuais.

**Formato:** BI consome Star Schema via SQL. Produto consome APIs, feature stores ou tabelas desnormalizadas otimizadas para leitura por chave.

**Granularidade:** BI agrega. Produto precisa do detalhe — historico de cada usuario, cada reserva, cada interacao.

O que eu criaria alem do modelo atual:

- **`feature_user_profile`**  tabela desnormalizada por usuario com: cidade mais frequente, tipo de espaco preferido, horario tipico, dias da semana preferidos, media de duracao, historico de cancelamento/no-show, ultimo booking
- **`feature_space_similarity`**  matriz de similaridade entre espacos baseada em usuarios compartilhados, tipo, localizacao e tier
- **`feature_user_space_affinity`**  score de afinidade usuario/espaco baseado em historico + preferencias declaradas

Essas tabelas seriam materializadas como **Iceberg tables** no mesmo data lake, mas com schema e SLA proprios para consumo de produto.

## 2. Data Contracts

Definiria contratos formais entre a camada analitica e o produto:

**Contrato de Schema:**
- Nomes de colunas, tipos e descricoes versionados no `schema.yml` do dbt
- Mudancas breaking (remover ou renomear coluna) requerem bump de versao e janela de migracao de 2 sprints
- Mudancas non-breaking (adicionar coluna) sao sempre seguras

**Contrato de Qualidade:**
- SLA de freshness: dados atualizados a cada 1 hora para features de recomendacao
- Cobertura de testes: 100% das colunas criticas com testes not_null e range
- Monitoramento: alertas automaticos se freshness ou testes falharem

**Contrato de Disponibilidade:**
- Uptime de 99.5% para as tabelas de features
- Fallback: se a tabela de features estiver indisponivel, o produto usa cache local com dados de ate 24h atras

**Governanca:**
- Owner de cada tabela definido no dbt (meta owner)
- Changelog automatico via dbt docs + CI
- Reuniao mensal entre dados e produto para revisar contratos

## 3. Trade-offs: Batch vs Near Real-Time

**Batch (atual -> Airflow + dbt + Iceberg):**
- Pros: mais simples de operar, mais barato, suficiente para 90% dos casos de uso
- Contras: latencia de minutos a horas, nao serve para recomendacoes contextuais em tempo real
- Quando usar: dashboards, relatorios, segmentacao RFM, cohort analysis, churn detection

**Near Real-Time (Kafka/Flink + Iceberg):**
- Pros: latencia de segundos, recomendacoes contextuais, personalizacao instantanea
- Contras: complexidade operacional alta, custo de infraestrutura maior, equipe precisa dominar streaming
- Quando usar: recomendacao de espacos no app, notificacoes de disponibilidade, pricing dinamico


Comecar com batch a cada 1 hora para as feature tables de recomendacao. Isso cobre 90% do valor com 10% da complexidade. Se o produto validar que recomendacoes em tempo real geram mais conversao, entao investir em uma camada de streaming com Kafka + Flink alimentando as mesmas tabelas Iceberg.

A arquitetura Iceberg e a mesma nos dois cenarios — o que muda e o mecanismo de escrita. Isso significa que a migracao de batch para near real-time nao exige reconstruir o data lake, apenas adicionar uma camada de ingestao streaming.

Impacto na arquitetura:
- **S3 + Iceberg** permanece como storage layer (nao muda)
- **Athena/Trino** permanece como query engine para BI (nao muda)
- **Adicionar Kafka** como event bus para eventos de booking em tempo real
- **Adicionar Flink** para processar eventos e escrever incrementalmente nas tabelas Iceberg de features
- **dbt** continua gerando as tabelas de BI em batch e as duas camadas coexistem