"""
 Banco DuckDB para desenvolvimento local com dbt.

    Fornecidas pelo case:
        - raw_bookings.bookings
        - raw_bookings.spaces
        - raw_bookings.companies
        - raw_bookings.plans

    Inferidas (informação incompleta):
        - raw_bookings.users
        - raw_bookings.booking_types
        - raw_bookings.booking_statuses
        - raw_bookings.groups
        - raw_bookings.booking_reasons
        - raw_bookings.packages
"""

import argparse
import csv
import logging
import os
import random
from datetime import datetime, timedelta
from pathlib import Path

import duckdb

try:
    from faker import Faker
except ImportError:
    print("Faker não encontrado")
    raise

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
logger = logging.getLogger(__name__)

fake = Faker("pt_BR")
Faker.seed(42)
random.seed(42)


BASE_DIR = Path(__file__).resolve().parent.parent
DATA_DIR = BASE_DIR / "data" / "generated"
DB_PATH = DATA_DIR / "woba_analytics.duckdb"


DEFAULT_CONFIG = {
    "num_companies": 200,
    "num_spaces": 500,
    "num_users": 2000,
    "num_plans": 30,
    "num_groups": 40,
    "num_packages": 20,
    "num_bookings": 50000,
}

BOOKING_TYPES = [
    {"booking_type_id": 1, "type_name": "Hot Desk", "type_description": "Mesa compartilhada em área aberta", "is_active": True},
    {"booking_type_id": 2, "type_name": "Private Room", "type_description": "Sala privativa para equipe", "is_active": True},
    {"booking_type_id": 3, "type_name": "Meeting Room", "type_description": "Sala de reunião por hora", "is_active": True},
    {"booking_type_id": 4, "type_name": "Day Use", "type_description": "Uso do espaço por dia inteiro", "is_active": True},
    {"booking_type_id": 5, "type_name": "Dedicated Desk", "type_description": "Mesa fixa dedicada ao colaborador", "is_active": True},
    {"booking_type_id": 6, "type_name": "Event Space", "type_description": "Espaço para eventos corporativos", "is_active": True},
]

BOOKING_STATUSES = [
    {"status_id": 1, "status_name": "Pending", "status_description": "Reserva aguardando confirmação", "is_terminal": False},
    {"status_id": 2, "status_name": "Confirmed", "status_description": "Reserva confirmada pelo espaço", "is_terminal": False},
    {"status_id": 3, "status_name": "Completed", "status_description": "Reserva realizada com check-in e check-out", "is_terminal": True},
    {"status_id": 4, "status_name": "Cancelled", "status_description": "Reserva cancelada pelo usuário ou empresa", "is_terminal": True},
    {"status_id": 5, "status_name": "No Show", "status_description": "Usuário não compareceu à reserva", "is_terminal": True},
    {"status_id": 6, "status_name": "Expired", "status_description": "Reserva expirou sem confirmação", "is_terminal": True},
]

BOOKING_REASONS = [
    {"reason_id": 1, "reason_name": "Focus Work", "reason_description": "Trabalho individual que exige concentração"},
    {"reason_id": 2, "reason_name": "Team Meeting", "reason_description": "Reunião presencial com equipe"},
    {"reason_id": 3, "reason_name": "Client Meeting", "reason_description": "Reunião com cliente externo"},
    {"reason_id": 4, "reason_name": "Workshop", "reason_description": "Workshop ou treinamento"},
    {"reason_id": 5, "reason_name": "Onboarding", "reason_description": "Integração de novo colaborador"},
    {"reason_id": 6, "reason_name": "Offsite", "reason_description": "Dia de trabalho fora do escritório principal"},
    {"reason_id": 7, "reason_name": "Interview", "reason_description": "Entrevista presencial com candidato"},
    {"reason_id": 8, "reason_name": "Event", "reason_description": "Evento corporativo ou social"},
    {"reason_id": 9, "reason_name": "Other", "reason_description": "Outro motivo não categorizado"},
]

INDUSTRIES = [
    "Technology", "Financial Services", "Healthcare", "Education",
    "Consulting", "Marketing & Advertising", "Legal", "Real Estate",
    "E-commerce", "SaaS", "Logistics", "Manufacturing",
    "Media & Entertainment", "Telecommunications", "Insurance",
    "Human Resources", "Architecture & Design", "Non-profit",
]

PLAN_TYPES = ["Flex", "Business", "Enterprise", "Starter", "Scale"]

SPACE_CATEGORIES = ["Premium", "Standard", "Basic", "Executive"]
SPACE_TIERS = ["Platinum", "Gold", "Silver", "Bronze"]
SPACE_TYPES = ["Coworking", "Business Center", "Creative Hub", "Tech Hub", "Hybrid Office"]

APP_TYPES = ["web", "ios", "android", "api"]

CITIES = [
    {"city": "São Paulo", "state": "SP", "country": "Brazil", "lat": -23.5505, "lon": -46.6333},
    {"city": "Rio de Janeiro", "state": "RJ", "country": "Brazil", "lat": -22.9068, "lon": -43.1729},
    {"city": "Belo Horizonte", "state": "MG", "country": "Brazil", "lat": -19.9167, "lon": -43.9345},
    {"city": "Curitiba", "state": "PR", "country": "Brazil", "lat": -25.4284, "lon": -49.2733},
    {"city": "Porto Alegre", "state": "RS", "country": "Brazil", "lat": -30.0346, "lon": -51.2177},
    {"city": "Florianópolis", "state": "SC", "country": "Brazil", "lat": -27.5954, "lon": -48.5480},
    {"city": "Brasília", "state": "DF", "country": "Brazil", "lat": -15.7975, "lon": -47.8919},
    {"city": "Salvador", "state": "BA", "country": "Brazil", "lat": -12.9714, "lon": -38.5124},
    {"city": "Recife", "state": "PE", "country": "Brazil", "lat": -8.0476, "lon": -34.8770},
    {"city": "Campinas", "state": "SP", "country": "Brazil", "lat": -22.9099, "lon": -47.0626},
    {"city": "Goiânia", "state": "GO", "country": "Brazil", "lat": -16.6869, "lon": -49.2648},
    {"city": "Fortaleza", "state": "CE", "country": "Brazil", "lat": -3.7172, "lon": -38.5433},
    {"city": "Manaus", "state": "AM", "country": "Brazil", "lat": -3.1190, "lon": -60.0217},
    {"city": "Vitória", "state": "ES", "country": "Brazil", "lat": -20.3155, "lon": -40.3128},
    {"city": "Balneário Camboriú", "state": "SC", "country": "Brazil", "lat": -26.9906, "lon": -48.6352},
]

NEIGHBORHOODS_BY_CITY = {
    "São Paulo": ["Vila Olímpia", "Pinheiros", "Itaim Bibi", "Faria Lima", "Berrini", "Paulista", "Moema", "Jardins", "Brooklin", "Vila Madalena"],
    "Rio de Janeiro": ["Botafogo", "Flamengo", "Centro", "Barra da Tijuca", "Leblon", "Copacabana", "Ipanema", "Lapa"],
    "Belo Horizonte": ["Savassi", "Funcionários", "Lourdes", "Centro", "Buritis"],
    "Curitiba": ["Batel", "Centro Cívico", "Água Verde", "Centro", "Ecoville"],
    "Porto Alegre": ["Moinhos de Vento", "Centro Histórico", "Bela Vista", "Petrópolis"],
    "Florianópolis": ["Centro", "Trindade", "Itacorubi", "Campeche"],
    "Brasília": ["Asa Sul", "Asa Norte", "Lago Sul", "Sudoeste"],
    "Salvador": ["Caminho das Árvores", "Pituba", "Comércio", "Barra"],
    "Recife": ["Boa Viagem", "Espinheiro", "Centro", "Derby"],
    "Campinas": ["Cambuí", "Barão Geraldo", "Centro", "Taquaral"],
    "Goiânia": ["Setor Bueno", "Setor Marista", "Centro", "Jardim Goiás"],
    "Fortaleza": ["Aldeota", "Meireles", "Centro", "Cocó"],
    "Manaus": ["Centro", "Adrianópolis", "Vieiralves", "Ponta Negra"],
    "Vitória": ["Praia do Canto", "Enseada do Suá", "Centro", "Jardim da Penha"],
    "Balneário Camboriú": ["Centro", "Barra Sul", "Pioneiros", "Nações"],
}

def generate_groups(num_groups: int) -> list[dict]:
    """Gera grupos de escritórios (regiões ou redes)."""
    logger.info(f"Gerando {num_groups} groups...")
    groups = []
    group_names = [
        "Rede Sul", "Rede Sudeste", "Rede Nordeste", "Rede Centro-Oeste", "Rede Norte",
        "Premium Collection", "Tech Hubs", "Creative Spaces", "Corporate Centers",
        "Startup Garages", "Enterprise Suites", "Flex Offices", "Innovation Labs",
        "Downtown Network", "Suburban Network", "Airport Proximity", "University District",
        "Financial District", "Beachfront Offices", "Mountain View", "Riverside",
        "Historic Centers", "Modern Towers", "Green Buildings", "Smart Offices",
        "Colab Spaces", "Hub Digital", "Work & Play", "Focus Zones", "Meeting Points",
        "Solo Pods", "Team Rooms", "Executive Floors", "Maker Spaces", "Design Studios",
        "Media Houses", "Law Offices Hub", "Health Tech Center", "EdTech Hub",
        "FinTech Corner", "Agro Business Center",
    ]
    for i in range(min(num_groups, len(group_names))):
        groups.append({
            "group_id": i + 1,
            "group_name": group_names[i],
            "group_description": fake.sentence(nb_words=8),
            "is_active": random.choices([True, False], weights=[90, 10])[0],
            "created_at": fake.date_time_between(start_date="-3y", end_date="-1y").isoformat(),
            "updated_at": fake.date_time_between(start_date="-1y", end_date="now").isoformat(),
        })
    return groups


def generate_spaces(num_spaces: int, groups: list[dict]) -> list[dict]:
    """Gera espaços de coworking"""
    logger.info(f"Gerando {num_spaces} spaces...")
    spaces = []
    group_ids = [g["group_id"] for g in groups]

    for i in range(num_spaces):
        city_info = random.choice(CITIES)
        city_name = city_info["city"]
        neighborhoods = NEIGHBORHOODS_BY_CITY.get(city_name, ["Centro"])
        neighborhood = random.choice(neighborhoods)

        lat_offset = random.uniform(-0.05, 0.05)
        lon_offset = random.uniform(-0.05, 0.05)

        total_seats = random.choice([10, 20, 30, 50, 80, 100, 150, 200])
        available_pct = random.uniform(0.3, 0.9)
        available_seats = int(total_seats * available_pct)
        total_private_rooms = random.choice([0, 1, 2, 3, 5, 8, 10, 15])

        space_name = f"{random.choice(['Hub', 'Lab', 'Office', 'Space', 'Work', 'Studio', 'Colab', 'Deck'])} {fake.last_name()} {neighborhood}"
        vanity = space_name.lower().replace(" ", "-").replace("á", "a").replace("ã", "a").replace("ç", "c").replace("é", "e").replace("ó", "o").replace("ú", "u")

        created = fake.date_time_between(start_date="-4y", end_date="-6m")
        spaces.append({
            "space_id": i + 1,
            "space_name": space_name,
            "vanity_name": vanity,
            "country": city_info["country"],
            "city": city_name,
            "state": city_info["state"],
            "neighborhood": neighborhood,
            "address": fake.street_address(),
            "latitude": round(city_info["lat"] + lat_offset, 6),
            "longitude": round(city_info["lon"] + lon_offset, 6),
            "timezone": "America/Sao_Paulo",
            "space_type": random.choice(SPACE_TYPES),
            "category": random.choice(SPACE_CATEGORIES),
            "level": random.randint(1, 5),
            "tier": random.choice(SPACE_TIERS),
            "total_seats": total_seats,
            "available_seats": available_seats,
            "total_private_rooms": total_private_rooms,
            "group_id": random.choice(group_ids),
            "is_active": random.choices([True, False], weights=[85, 15])[0],
            "created_at": created.isoformat(),
            "updated_at": fake.date_time_between(start_date=created, end_date="now").isoformat(),
        })
    return spaces


def generate_companies(num_companies: int) -> list[dict]:
    """Gera empresas B2B clientes"""
    logger.info(f"Gerando {num_companies} companies...")
    companies = []
    for i in range(num_companies):
        created = fake.date_time_between(start_date="-4y", end_date="-3m")
        companies.append({
            "company_id": i + 1,
            "company_name": fake.company(),
            "industry": random.choice(INDUSTRIES),
            "employee_count": random.choice([5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000]),
            "is_active": random.choices([True, False], weights=[80, 20])[0],
            "created_at": created.isoformat(),
            "updated_at": fake.date_time_between(start_date=created, end_date="now").isoformat(),
        })
    return companies


def generate_plans(num_plans: int) -> list[dict]:
    """Gera planos de assinatura."""
    logger.info(f"Gerando {num_plans} plans...")
    plans = []
    for i in range(num_plans):
        plan_type = random.choice(PLAN_TYPES)
        monthly_credits = random.choice([50, 100, 200, 300, 500, 800, 1000, 2000, 5000])
        credit_value = round(random.uniform(1.5, 4.0), 2)

        plans.append({
            "plan_id": i + 1,
            "plan_name": f"{plan_type} {monthly_credits}",
            "plan_type": plan_type,
            "monthly_credits": monthly_credits,
            "plan_value": round(monthly_credits * credit_value, 2),
            "is_active": random.choices([True, False], weights=[75, 25])[0],
            "created_at": fake.date_time_between(start_date="-3y", end_date="-6m").isoformat(),
            "updated_at": fake.date_time_between(start_date="-6m", end_date="now").isoformat(),
        })
    return plans


def generate_users(num_users: int, companies: list[dict]) -> list[dict]:
    """Gera usuários (colaboradores das empresas)."""
    logger.info(f"Gerando {num_users} users...")
    users = []
    active_company_ids = [c["company_id"] for c in companies if c["is_active"]]
    all_company_ids = [c["company_id"] for c in companies]

    for i in range(num_users):
        first_name = fake.first_name()
        last_name = fake.last_name()
        company_id = random.choice(active_company_ids if random.random() < 0.85 else all_company_ids)
        created = fake.date_time_between(start_date="-3y", end_date="-1m")

        users.append({
            "user_id": i + 1,
            "company_id": company_id,
            "user_name": f"{first_name} {last_name}",
            "email": f"{first_name.lower()}.{last_name.lower()}@{fake.free_email_domain()}",
            "role": random.choice(["Employee", "Manager", "Director", "C-Level", "Intern", "Contractor"]),
            "is_active": random.choices([True, False], weights=[85, 15])[0],
            "created_at": created.isoformat(),
            "updated_at": fake.date_time_between(start_date=created, end_date="now").isoformat(),
        })
    return users


def generate_packages(num_packages: int, plans: list[dict]) -> list[dict]:
    """Gera pacotes adicionais de créditos."""
    logger.info(f"Gerando {num_packages} packages...")
    packages = []
    plan_ids = [p["plan_id"] for p in plans]

    for i in range(num_packages):
        credits = random.choice([10, 25, 50, 100, 200, 500])
        packages.append({
            "package_id": i + 1,
            "plan_id": random.choice(plan_ids),
            "package_name": f"Pacote Extra {credits} créditos",
            "credits_included": credits,
            "price": round(credits * random.uniform(2.0, 5.0), 2),
            "is_active": random.choices([True, False], weights=[80, 20])[0],
            "created_at": fake.date_time_between(start_date="-2y", end_date="-3m").isoformat(),
            "updated_at": fake.date_time_between(start_date="-3m", end_date="now").isoformat(),
        })
    return packages


def generate_bookings(
    num_bookings: int,
    spaces: list[dict],
    users: list[dict],
    companies: list[dict],
    plans: list[dict],
    groups: list[dict],
) -> list[dict]:
    """Gera reservas (fato principal do modelo)."""
    logger.info(f"Gerando {num_bookings} bookings...")
    bookings = []

    active_space_ids = [s["space_id"] for s in spaces if s["is_active"]]
    space_map = {s["space_id"]: s for s in spaces}
    user_map = {u["user_id"]: u for u in users}
    active_user_ids = [u["user_id"] for u in users if u["is_active"]]
    company_ids = [c["company_id"] for c in companies]
    plan_ids = [p["plan_id"] for p in plans if p["is_active"]]
    group_ids = [g["group_id"] for g in groups]
    booking_type_ids = [bt["booking_type_id"] for bt in BOOKING_TYPES]
    reason_ids = [r["reason_id"] for r in BOOKING_REASONS]

    now = datetime.now()

    for i in range(num_bookings):
        booking_id = i + 1

        days_ago = int(random.expovariate(1 / 180))  
        days_ago = min(days_ago, 730)  
        booking_date = now - timedelta(days=days_ago)

        space_id = random.choice(active_space_ids)
        space = space_map[space_id]
        user_id = random.choice(active_user_ids)
        user = user_map[user_id]
        company_id = user["company_id"]
        plan_id = random.choice(plan_ids)
        group_id = space.get("group_id", random.choice(group_ids))
        booking_type_id = random.choice(booking_type_ids)
        reason_id = random.choice(reason_ids)

        
        status_weights = [5, 10, 55, 15, 10, 5]  
        status_id = random.choices(range(1, 7), weights=status_weights)[0]

        is_cancelled = status_id == 4
        is_no_show = status_id == 5
        is_future = booking_date > now

        
        credit_ranges = {1: (5, 15), 2: (20, 50), 3: (10, 30), 4: (15, 40), 5: (10, 25), 6: (50, 200)}
        cr = credit_ranges.get(booking_type_id, (5, 20))
        credits = random.randint(cr[0], cr[1])
        credits_in_money = round(credits * random.uniform(2.0, 4.5), 2)

        
        check_in_datetime = None
        check_out_datetime = None
        check_in_latitude = None
        check_in_longitude = None

        if status_id == 3:  
            check_in_hour = random.randint(7, 18)
            check_in_dt = booking_date.replace(hour=check_in_hour, minute=random.randint(0, 59))
            duration_hours = random.uniform(1, 10)
            check_out_dt = check_in_dt + timedelta(hours=duration_hours)

            check_in_datetime = check_in_dt.isoformat()
            check_out_datetime = check_out_dt.isoformat()
            check_in_latitude = round(space["latitude"] + random.uniform(-0.001, 0.001), 6)
            check_in_longitude = round(space["longitude"] + random.uniform(-0.001, 0.001), 6)

       
        #! Alguns dados "sujos" para testar qualidade (2% de inconsistência)
        if is_cancelled and random.random() < 0.02:
            #! Dado inconsistente proposital que deve ser pego pelo teste singular
            check_in_datetime = booking_date.replace(hour=9).isoformat()

        created = booking_date - timedelta(days=random.randint(0, 14))
        updated = booking_date + timedelta(hours=random.randint(0, 48))

        bookings.append({
            "booking_id": booking_id,
            "date_id": int(booking_date.strftime("%Y%m%d")),
            "space_id": space_id,
            "user_id": user_id,
            "company_id": company_id,
            "group_id": group_id,
            "plan_id": plan_id,
            "booking_type_id": booking_type_id,
            "status_id": status_id,
            "reason_id": reason_id,
            "credits": credits,
            "credits_in_money": credits_in_money,
            "check_in_datetime": check_in_datetime,
            "check_out_datetime": check_out_datetime,
            "check_in_latitude": check_in_latitude,
            "check_in_longitude": check_in_longitude,
            "is_cancelled": is_cancelled,
            "is_no_show": is_no_show,
            "is_future": is_future,
            "app_type": random.choice(APP_TYPES),
            "created_at": created.isoformat(),
            "updated_at": updated.isoformat(),
        })

    return bookings



def export_to_csv(data: list[dict], filename: str) -> Path:
    """Exporta lista de dicts para CSV."""
    filepath = DATA_DIR / filename
    if not data:
        logger.warning(f"Nenhum dado para exportar em {filename}")
        return filepath

    with open(filepath, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=data[0].keys())
        writer.writeheader()
        writer.writerows(data)

    logger.info(f"  → {filepath.name}: {len(data)} registros")
    return filepath



def populate_duckdb(csv_files: dict[str, Path]) -> None:
    """Cria tabelas no DuckDB"""
    logger.info(f"Populando DuckDB em {DB_PATH}...")

    if DB_PATH.exists():
        DB_PATH.unlink()

    conn = duckdb.connect(str(DB_PATH))

    try:
        conn.execute("CREATE SCHEMA IF NOT EXISTS raw_bookings")

        for table_name, csv_path in csv_files.items():
            conn.execute(f"""
                CREATE TABLE raw_bookings.{table_name} AS
                SELECT * FROM read_csv_auto('{csv_path}', header=true)
            """)
            count = conn.execute(f"SELECT count(*) FROM raw_bookings.{table_name}").fetchone()[0]
            logger.info(f"  → raw_bookings.{table_name}: {count} registros")

        
        tables = conn.execute("""
            SELECT table_schema, table_name
            FROM information_schema.tables
            WHERE table_schema = 'raw_bookings'
            ORDER BY table_name
        """).fetchall()

        logger.info("\n Resumo do DuckDB:")
        for schema, table in tables:
            row_count = conn.execute(f"SELECT count(*) FROM raw_bookings.{table}").fetchone()[0]
            logger.info(f"  {schema}.{table}: {row_count} registros")

    finally:
        conn.close()



def main(config: dict | None = None) -> None:
    """Executa a geração completa de dados"""
    cfg = config or DEFAULT_CONFIG

    logger.info("=" * 60)
    logger.info("Geração de Dados Sintéticos")
    logger.info("=" * 60)

    
    DATA_DIR.mkdir(parents=True, exist_ok=True)

    
    booking_types = BOOKING_TYPES
    booking_statuses = BOOKING_STATUSES
    booking_reasons = BOOKING_REASONS

    
    groups = generate_groups(cfg["num_groups"])
    spaces = generate_spaces(cfg["num_spaces"], groups)
    companies = generate_companies(cfg["num_companies"])
    plans = generate_plans(cfg["num_plans"])
    users = generate_users(cfg["num_users"], companies)
    packages = generate_packages(cfg["num_packages"], plans)

    
    bookings = generate_bookings(
        num_bookings=cfg["num_bookings"],
        spaces=spaces,
        users=users,
        companies=companies,
        plans=plans,
        groups=groups,
    )

    
    logger.info("\nExportando CSVs...")
    csv_files = {
        "booking_types": export_to_csv(booking_types, "booking_types.csv"),
        "booking_statuses": export_to_csv(booking_statuses, "booking_statuses.csv"),
        "booking_reasons": export_to_csv(booking_reasons, "booking_reasons.csv"),
        "groups": export_to_csv(groups, "groups.csv"),
        "spaces": export_to_csv(spaces, "spaces.csv"),
        "companies": export_to_csv(companies, "companies.csv"),
        "plans": export_to_csv(plans, "plans.csv"),
        "users": export_to_csv(users, "users.csv"),
        "packages": export_to_csv(packages, "packages.csv"),
        "bookings": export_to_csv(bookings, "bookings.csv"),
    }

    
    populate_duckdb(csv_files)

    logger.info("\nGeração concluída com sucesso!")
    logger.info(f"   CSVs em: {DATA_DIR}")
    logger.info(f"   DuckDB em: {DB_PATH}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Woba Analytics — Gerador de Dados Sintéticos")
    parser.add_argument("--bookings", type=int, default=DEFAULT_CONFIG["num_bookings"], help="Número de bookings")
    parser.add_argument("--spaces", type=int, default=DEFAULT_CONFIG["num_spaces"], help="Número de espaços")
    parser.add_argument("--companies", type=int, default=DEFAULT_CONFIG["num_companies"], help="Número de empresas")
    parser.add_argument("--users", type=int, default=DEFAULT_CONFIG["num_users"], help="Número de usuários")
    parser.add_argument("--plans", type=int, default=DEFAULT_CONFIG["num_plans"], help="Número de planos")

    args = parser.parse_args()

    config = {
        **DEFAULT_CONFIG,
        "num_bookings": args.bookings,
        "num_spaces": args.spaces,
        "num_companies": args.companies,
        "num_users": args.users,
        "num_plans": args.plans,
    }

    main(config)
