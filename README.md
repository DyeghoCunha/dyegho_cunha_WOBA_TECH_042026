# 📊 Woba Analytics — Teste Técnico Analytics Engineer

> Camada semântica do domínio **Bookings** da Woba, construída com **dbt Core**, **DuckDB** (dev) e arquitetada para **AWS Athena + Apache Iceberg** (prod).

---

## 🏗️ Arquitetura

O projeto segue a **arquitetura Medallion** (Bronze → Silver → Gold), alinhada com a stack lakehouse da Woba:

```
┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│   BRONZE    │     │   SILVER    │     │    GOLD     │
│   (stg_)    │ ──► │ (int_, pre_)│ ──► │(dim_, fct_, │
│  Limpeza    │     │  Enrichment │     │   mart_)    │
│  Tipagem    │     │  Business   │     │ Star Schema │
│  1:1 source │     │  Logic      │     │ OBTs / BI   │
└─────────────┘     └─────────────┘     └─────────────┘
```

### Camadas

| Camada | Prefixo | Materialização | Descrição |
|--------|---------|----------------|-----------|
| Bronze | `stg_` | View | Limpeza, tipagem, renaming. 1:1 com source |
| Silver | `int_`, `pre_dim_`, `pre_fct_` | Table | Joins, dedup, SCD prep, business logic |
| Gold | `dim_`, `fct_`, `mart_` | Table (incremental para fatos) | Star Schema final + OBTs para consumo |

---

## 📁 Estrutura do Projeto

```
woba/
├── .github/
│   ├── workflows/
│   │   ├── ci.yml              # Quality gate no PR
│   │   └── cd.yml              # Deploy no merge
│   ├── ISSUE_TEMPLATE/
│   └── pull_request_template.md
├── dbt_project/
│   ├── models/
│   │   ├── bronze/             # stg_* (views)
│   │   ├── silver/             # int_*, pre_dim_*, pre_fct_*
│   │   └── gold/               # dim_*, fct_*, mart_*
│   ├── macros/                 # Macros customizadas
│   ├── tests/                  # Testes singulares
│   ├── seeds/                  # CSVs de referência
│   ├── snapshots/              # SCD Type 2
│   ├── dbt_project.yml
│   ├── packages.yml
│   └── profiles.yml
├── scripts/
│   ├── seed_generator.py       # Geração de dados sintéticos
│   └── churn_detector.py       # Detecção de empresas com risco de churn
├── docs/
│   ├── dimensional_model.md    # Modelo dimensional documentado
│   ├── dbdiagram/              # DBML + PNGs do diagrama
│   ├── screenshots/            # Prints do dbt docs, lineage, etc.
│   ├── scenario_a.md           # Resposta Cenário A (demanda ambígua)
│   └── scenario_b.md           # Resposta Cenário B (dados como produto)
├── data/
│   └── generated/              # CSVs gerados pelo seed_generator.py
└── README.md
```

---

## 🛠️ Stack Tecnológica

| Componente | Tecnologia |
|------------|-----------|
| Transformação | dbt Core |
| Engine (dev) | DuckDB |
| Engine (prod) | AWS Athena (Trino) |
| Formato (prod) | Apache Iceberg |
| CI/CD | GitHub Actions |
| Gestão | GitHub Projects (Kanban) |
| Diagrama | dbdiagram.io |
| Lint SQL | sqlfluff |

---

## 🚀 Como Executar

### Pré-requisitos
- Python 3.11+
- pip

### Setup
```bash
# Clonar repositório
git clone https://github.com/dyegho/dyegho_cunha_WOBA_TECH_042026.git
cd dyegho_cunha_WOBA_TECH_042026/woba

# Instalar dependências
pip install dbt-core dbt-duckdb pandas faker

# Gerar dados sintéticos
python scripts/seed_generator.py

# Instalar pacotes dbt
cd dbt_project && dbt deps

# Build completo
dbt build --profiles-dir .

# Gerar documentação
dbt docs generate --profiles-dir .
dbt docs serve --profiles-dir .
```

---

## 📐 Modelo Dimensional

> Diagrama completo disponível em [`docs/dbdiagram/`](docs/dbdiagram/)

<!-- TODO: Inserir PNG do dbdiagram.io -->

---

## 🤖 Uso de IA

Este projeto foi desenvolvido com auxílio de **Claude (Anthropic)** como assistente de desenvolvimento. Detalhes:

- **Ferramenta utilizada:** Claude (claude.ai)
- **Etapas com auxílio de IA:** Estruturação do projeto, geração de dados sintéticos, scaffolding de modelos dbt, revisão de SQL, redação de documentação
- **Como dirigi e validei:** Cada output foi revisado manualmente, ajustado ao contexto específico do case, e testado via `dbt compile` / `dbt build` localmente
- **O que eu mudaria:** [A ser preenchido após conclusão]

> O uso de IA não substitui o julgamento técnico. Todas as decisões de modelagem, arquitetura e trade-offs refletem minha experiência profissional e entendimento do domínio.

---

## 📋 Decisões e Trade-offs

<!-- TODO: Documentar decisões principais -->

---

## 👤 Autor

**Dyegho Cunha** — Senior Analytics Engineer / Senior Data Engineer
