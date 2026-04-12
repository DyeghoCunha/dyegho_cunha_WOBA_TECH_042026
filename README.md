# Woba Analytics — Teste Tecnico Analytics Engineer

> Camada semantica do dominio **Bookings** da Woba, construida com **dbt Core**, **DuckDB** (dev) e arquitetada para **AWS Athena + Apache Iceberg** (prod).

---

## Por que este projeto existe

Este projeto foi construido como resposta ao teste tecnico para a posicao de Analytics Engineer na Woba. Mais do que cumprir os requisitos minimos, o objetivo foi demonstrar como eu construiria essa camada semantica se estivesse realmente entrando no time: com cuidado na nomenclatura, rigor nos testes, clareza nas decisoes e uma arquitetura que escala.

Quero trabalhar na Woba porque o problema e real e interessante, eu mesmo ja trabalhei em projeto similar no passado entao sei que conectar empresas a espacos flexiveis geram dados ricos em comportamento, geografia e sazonalidade.

---

## Arquitetura

O projeto segue a **arquitetura Medallion** (Bronze, Silver, Gold), alinhada com a stack lakehouse da Woba:

```
Sources (raw_bookings)          Dados brutos no S3 via Airbyte/DLT
       |
   BRONZE (stg_)                Views — cast, trim, tipagem. 1:1 com source
       |
   SILVER (pre_dim_, pre_fct_)  Tables — dedup, coalesce, renaming padronizado
       |
   SNAPSHOTS (snp_)             SCD Type 2 automatico via dbt snapshot
       |
   GOLD (dim_, fct_)            Tables — Star Schema com surrogate keys
       |
   MARTS (mart_)                Tables — OBTs desnormalizadas para consumo BI e produto
```

### Por que Medallion e nao staging/intermediate/marts

A nomenclatura Medallion (Bronze/Silver/Gold) foi escolhida por alinhamento com a arquitetura lakehouse que a Woba esta adotando (S3 + Iceberg). Em ambientes lakehouse, essa terminologia e padrao e facilita a comunicacao com times de infraestrutura e engenharia de dados. As camadas seguem o mesmo principio do modelo dbt Labs (staging/intermediate/marts), apenas com nomes diferentes, espero nao perder ponto por isto

---

## Decisoes de Modelagem

### Materializacao

| Camada | Materializacao | Justificativa |
|--------|---------------|---------------|
| Bronze (stg_) | **View** | Nao armazena dados e apenas uma lente de limpeza sobre a source. Custo zero de storage, sempre atualizada |
| Silver (pre_) | **Table** | Precisa materializar para servir de input estavel para snapshots e Gold. Dedup e coalesce sao operacoes que nao devem ser recalculadas a cada query |
| Gold (dim_) | **Table** | Dimensoes sao pequenas e consultadas frequentemente. Table garante performance |
| Gold (fct_bookings) | **Incremental (merge)** | 50k+ registros crescendo diariamente. Full refresh seria custoso. Merge via unique_key permite upsert eficiente no Iceberg |
| Gold (mart_) | **Table** | Marts sao recalculadas integralmente porque dependem de agregacoes que mudam com novos dados |

### Particionamento Iceberg (producao)

| Tabela | Particionamento | Justificativa |
|--------|----------------|---------------|
| fct_bookings | `month(fbk_dt_booking)` | Tabela principal, pruning por mes em queries temporais |
| pre_fct_bookings | `month(bkg_dt_booking)` | Volume alto na Silver, mesma logica da fato |
| dim_date | `dat_aa_year` | Date spine, queries por ano |
| mart_credit_utilization | `dat_no_year_month` | Queries mensais |
| mart_company_cohort | `mcc_no_cohort_month` | Queries por cohort |
| mart_space_performance | `dat_no_year_month` | Queries mensais |
| Demais dimensoes | Sem particionamento | Volume baixo — particionamento geraria overhead desnecessario |

Em desenvolvimento (DuckDB), todas as tabelas rodam como table simples. Os configs de Iceberg estao documentados como comentarios nos modelos, prontos para ativacao em producao.

### SCD — Slowly Changing Dimensions

| Dimensao | SCD Type | Justificativa |
|----------|----------|---------------|
| dim_spaces | **SCD2** | O case diz explicitamente que espacos mudam de tier, capacidade e categoria. Precisamos do historico para analisar se um downgrade de tier correlaciona com queda de bookings |
| dim_companies | **SCD2** | Employee count e industry podem mudar (empresa cresce, pivota). Para cohort analysis e churn, importa saber o estado da empresa no momento da reserva |
| dim_plans | **SCD1** | Planos raramente mudam retroativamente. Se o valor muda, o novo valor e o correto nao ha necessidade de historico |
| dim_users | **SCD1** | Role pode mudar (promocao), mas o historico de cargo nao impacta a analise de bookings |
| dim_booking_types | **SCD0** | Tipos de reserva sao estaticos (Hot Desk, Meeting Room). Nao mudam |
| dim_booking_statuses | **SCD0** | Status sao fixos no sistema |
| dim_groups | **SCD1** | Grupos podem ser renomeados, mas o historico do nome nao e relevante |
| dim_booking_reasons | **SCD0** | Motivos sao estaticos |
| dim_packages | **SCD1** | Preco pode mudar, mas o valor atual e o que importa |

### Por que Snapshots e nao DDL manual de historico

Optei por **dbt snapshots** para SCD2 em vez de manter uma tabela de historico com DDL manual (INSERT com valid_from/valid_to controlado por trigger ou procedure). Razoes:

1. **Reprodutibilidade**: snapshots sao declarativos o dbt controla a logica de deteccao de mudanca e versionamento. Nao depende de triggers ou procedures no banco
2. **Testabilidade**: posso testar o snapshot como qualquer outro modelo dbt
3. **Portabilidade**: funciona em qualquer engine (DuckDB, Athena, Snowflake) sem adaptar DDL
4. **Trade-off de storage**: sim, snapshots criam uma tabela extra. Para dimensoes de baixo volume (500 espacos, 200 empresas), o custo adicional e negligivel. Se fossem milhoes de registros, avaliaria uma abordagem incremental com merge manual

### Por que Marts separadas

As marts (credit_utilization, cohort, space_performance, cross_sell, rfm) existem como tabelas desnormalizadas separadas porque:

1. **Cada mart atende um consumidor diferente**: space_performance atende o Head de Operacoes (Cenario A), credit_utilization atende CS/Finance, rfm atende Growth, cross_sell atende Sales
2. **Performance**: BI tools (Power BI) performam melhor com tabelas pre-agregadas do que com queries complexas em tempo real sobre o Star Schema
3. **Desacoplamento**: mudar a logica de RFM nao impacta o dashboard de performance de espacos
4. **Reusabilidade**: o script Python de churn detection (churn_detector.py) consome diretamente a mart_credit_utilization

### Por que fui alem do pedido

O case pedia fact_bookings, dim_spaces e dim_companies. Entreguei 10 dimensoes, 1 fato, 5 marts, 4 testes singulares, 5 macros, CI/CD com DevSecOps, dados sinteticos, e um script Python. 
Fiz isso porque:

1. **Um Star Schema incompleto nao resolve problema de ninguem**: sem dim_date nao da pra fazer analise temporal, sem dim_users nao da pra fazer RFM, sem dim_booking_types nao da pra fazer cross-sell
2. **Marts demonstram pensamento de produto**: nao basta modelar, precisa entregar valor. As marts respondem perguntas reais que a Woba teria
3. **O case avalia capacidade de raciocinar com informacao incompleta**: inferir tabelas faltantes e construi-las mostra autonomia e visao de negocio

---

## Nomenclatura de Colunas

Segui um padrao de nomenclatura inspirado em convencoes de data warehousing corporativo:

```
{entidade}_{natureza}_{nome}
```

**Prefixos de entidade:**

| Prefixo | Tabela |
|---------|--------|
| bkg / fbk | bookings / fct_bookings |
| spc | spaces |
| comp | companies |
| pln | plans |
| usr | users |
| bkt | booking_types |
| bks | booking_statuses |
| grp | groups |
| bkr | booking_reasons |
| pkg | packages |
| dat | date |
| mcu | mart_credit_utilization |
| mcc | mart_company_cohort |
| msp | mart_space_performance |
| mcs | mart_cross_sell |
| mrf | mart_rfm |

**Prefixos de natureza:**

| Prefixo | Significado | Exemplo |
|---------|-------------|---------|
| id | Identificador natural | comp_id_company |
| sk | Surrogate key | comp_sk |
| no | Nome/descricao | comp_no_company |
| qt | Quantidade | comp_qt_employee |
| vl | Valor monetario | pln_vl_plan |
| dt | Data | bkg_dt_booking |
| dh | Data e hora | bkg_dh_check_in |
| in | Indicador (0/1) | spc_in_active |
| pc | Percentual | mcu_pc_utilization |
| ds | Descricao livre | bkt_ds_type |
| sg | Sigla | spc_sg_state |
| cd | Codigo/hash | mrf_cd_rfm_segment |
| aa | Ano | dat_aa_year |
| mm | Mes | dat_mm_month |
| dd | Dia | dat_dd_day |

---

## Stack Tecnologica

| Componente | Tecnologia |
|------------|-----------|
| Transformacao | dbt Core 1.11 |
| Engine (dev) | DuckDB |
| Engine (prod) | AWS Athena (Trino) + Apache Iceberg |
| CI/CD | GitHub Actions |
| Gestao | GitHub Projects (Kanban) |
| Diagrama | dbdiagram.io |
| Lint SQL | sqlfluff |
| Lint Python | ruff + bandit |
| Testes | dbt test + dbt_expectations |
| Dados sinteticos | Python + Faker |

---

## Como Executar

```bash
# Clonar repositorio
git clone https://github.com/DyeghoCunha/dyegho_cunha_WOBA_TECH_042026.git
cd dyegho_cunha_WOBA_TECH_042026

# Instalar dependencias
pip install -r requirements.txt

# Gerar dados sinteticos (cria CSVs + DuckDB)
python scripts/seed_generator.py

# Instalar pacotes dbt
cd woba_analytics && dbt deps

# Executar por camada
dbt run --select bronze --profiles-dir .
dbt run --select silver --profiles-dir .
dbt snapshot --profiles-dir .
dbt run --select gold --profiles-dir .

# Testar
dbt test --profiles-dir .

# Gerar documentacao
dbt docs generate --profiles-dir .
dbt docs serve --profiles-dir .
```

---

## Estrutura do Projeto

```
dyegho_cunha_WOBA_TECH_042026/
|-- .github/
|   |-- workflows/
|   |   |-- ci.yml                    CI — DevSecOps + dbt por camada
|   |   |-- cd.yml                    CD — Deploy no merge
|   |-- ISSUE_TEMPLATE/
|   |-- pull_request_template.md
|-- woba_analytics/
|   |-- models/
|   |   |-- bronze/                   10 stg_* (views)
|   |   |-- silver/                   10 pre_dim_*/pre_fct_* (tables)
|   |   |-- gold/
|   |       |-- dims + facts          10 dim_* + fct_bookings
|   |       |-- marts/                5 mart_*
|   |-- macros/                       5 macros customizadas
|   |-- tests/                        4 testes singulares
|   |-- snapshots/                    2 snapshots SCD2
|   |-- dbt_project.yml
|   |-- packages.yml
|   |-- profiles.yml
|-- scripts/
|   |-- seed_generator.py             Gerador de dados sinteticos
|   |-- churn_detector.py             Detector de churn (Python)
|-- docs/
|   |-- dbdiagram/                    Diagrama dimensional (DBML + PNG)
|   |-- scenario_a.md                 Resposta Cenario A
|   |-- scenario_b.md                 Resposta Cenario B
|   |-- missing_tables.md             Tabelas inferidas + impacto agente IA
|-- data/
|   |-- generated/                    CSVs + DuckDB (gitignored)
|   |-- output/                       Output do churn_detector.py
|-- requirements.txt
|-- .gitignore
|-- .sqlfluff
|-- README.md
```

---

## Modelo Dimensional

> Diagrama completo disponivel em `docs/dbdiagram/`

O modelo segue **Star Schema** com 1 tabela fato (fct_bookings) no centro, 10 dimensoes ao redor, e 5 marts desnormalizadas para consumo direto.

**Grain da fato**: 1 linha por reserva (booking_id). Cada reserva e um evento atomico com espaco, usuario, empresa, plano, tipo, status, motivo, data, creditos e geolocalizacao.

---

## Testes

### Testes genericos (schema.yml)

Implementei em todas as camadas (Silver e Gold):

- **unique** e **not_null** em todas as PKs e SKs
- **accepted_values** em campos categoricos (status, tipo, tier, role, app_type, opportunity_score, segment_label)
- **relationships** validando integridade referencial entre camadas (Silver-Silver e Gold-Gold)
- **dbt_expectations.expect_column_values_to_be_between** para ranges numericos (level 1-5, quarter 1-4, RFM scores 1-5, utilization >= 0)

### Testes singulares (custom)

1. **Canceladas sem check-in** (`assert_cancelled_no_checkin.sql`)  reservas canceladas nao devem ter check-in registrado. Configurado como severity: warn com 143 inconsistencias propositais nos dados sinteticos para validar a capacidade de deteccao do pipeline. Em producao, seria severity: error
2. **Creditos nao negativos** (`assert_credits_not_negative.sql`)  toda reserva deve ter credits >= 0 e credits_in_money >= 0
3. **No-show consistente** (`assert_noshow_consistent_status.sql`)  reservas marcadas como no-show devem ter status_id = 5
4. **Check-out apos check-in** (`assert_checkout_after_checkin.sql`)  check-out nao pode ser anterior ao check-in

### Monitoramento em producao

Em producao, os testes seriam monitorados via:

- **Airflow**: task de dbt test apos cada dbt run, com alerta no Slack em caso de falha
- **dbt Cloud ou Elementary**: dashboard de observabilidade com historico de execucoes, freshness e volume
- **Alertas graduais**: testes criticos (unique, not_null em PKs) como severity: error bloqueiam o pipeline. Testes de qualidade (ranges, accepted_values) como severity: warn geram alerta sem bloquear

---

## CI/CD

### Pipeline CI (Pull Request)

O workflow CI roda automaticamente em todo PR para main/develop:

1. **DevSecOps Checks**: deteccao de SELECT *, credenciais hardcoded, arquivos .env/.duckdb, validacao de naming conventions por camada
2. **Python Quality**: ruff lint + bandit security scan nos scripts
3. **dbt Build por Camada**: Bronze run/test, Silver run/test, Snapshot, Gold dims/facts run/test, Gold marts run/test
4. **Test Summary**: resumo consolidado de resultados

### Pipeline CD (Merge)

O workflow CD roda no merge para main: dbt build --full-refresh + docs generate + upload de artifacts.

---

## Macros Customizadas

| Macro | Descricao |
|-------|-----------|
| `generate_surrogate_key` | Gera surrogate key via MD5 hash de uma lista de campos. Usada em todas as dimensoes e fato Gold |
| `clean_string` | Aplica trim + lower + nullif em campos de texto. Padroniza strings na Silver |
| `safe_cast` | Cast com fallback para valor default em caso de null |
| `scd2_effective_date_range` | Helper para preparacao de dados SCD2 com hash e calculo de valid_from/valid_to |
| `incremental_filter` | Abstrai o filtro de janela incremental para uso consistente em tabelas incrementais |

---

## Respostas do Case

As respostas completas dos cenarios estao nos documentos dedicados:

- **Cenario A** (demanda ambigua do Head de Operacoes): `docs/scenario_a.md`
- **Cenario B** (dados como produto, data contracts, batch vs real-time): `docs/scenario_b.md`
- **Tabelas inferidas**: `docs/missing_tables.md`

---

## Uso de IA

Este projeto foi desenvolvido com auxilio de **Claude (Anthropic)** como assistente de desenvolvimento.

### Ferramenta utilizada

Claude via claude.ai

### Etapas com auxilio de IA

- **Estruturacao do projeto**: scaffolding de diretorios, templates de CI/CD, .gitignore
- **Geracao de dados sinteticos**: auxilio com a distribuicao realista no script seed_generator.py, nao na geracao do codigo.
- **Scaffolding de schemas**: geracao dos schema.yml a partir das tabelas que eu ja havia construido para evitar repeticao
- **Documentacao**: reescrita dos cenarios A e B de forma mais estruturada, seguindo minhas ideias mas com redacao mais legivel assim como deste Readme
- **Debug**: resolucao de incompatibilidades entre versoes do DuckDB (INTEGER vs BIGINT, boolean vs integer cast) pois nao trabalho diretamente com DuckDB a algum tempo
- **Codigo**: eu amo programar e escrever minhas queries, nao uso a IA para fazer elas por mim, mesmo durante este teste que estou em pos operatorio.


---

De coracao, tentei fazer o melhor possivel para garantir o meu lugar junto a equipe da WOBA, infelizmente devido a minha cirurgia eu nao consegui entregar o teste a tempo, mas mesmo assim, fiz questao de terminar ele. 

## Autor

**Dyegho Cunha** — Senior Analytics Engineer / Senior Data Engineer