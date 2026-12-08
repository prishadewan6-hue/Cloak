# Cloak

Cloak is a compliance and tracking app for **bulk waste generators** in Delhi: housing societies (RWAs), hostels, hotels, malls and campuses.

Bulk generators are expected to manage their wet waste on-site and keep records under the Solid Waste Management Rules. Most do this on paper, or not at all. Cloak turns that obligation into three things: a 20-second daily log, a live dashboard, and a one-click monthly compliance report.

> Before pitching, check the exact rule and clause numbers against the current official text, and quote them from there.

---

## Table of contents
1. [What the app does](#1-what-the-app-does)
2. [Who uses it](#2-who-uses-it)
3. [Architecture](#3-architecture)
4. [Tech stack and why](#4-tech-stack-and-why)
5. [Repository structure](#5-repository-structure)
6. [Data model](#6-data-model)
7. [API design](#7-api-design)
8. [Key flows](#8-key-flows)
9. [Local setup](#9-local-setup)
10. [Step-by-step build guide](#10-step-by-step-build-guide)
11. [Testing](#11-testing)
12. [Deployment](#12-deployment)
13. [Team workflow](#13-team-workflow)
14. [Four-week roadmap](#14-four-week-roadmap)
15. [Pilot plan](#15-pilot-plan)
16. [Troubleshooting](#16-troubleshooting)
17. [Status](#17-status)

---

## 1. What the app does

| Feature | Purpose |
|---|---|
| Waste log | Staff record weight, waste type and a photo once or twice a day |
| Pickups | Vendors see scheduled pickups and confirm the weight collected |
| Dashboard | Daily and weekly totals, on-site vs sent-out split, days with no log |
| Reports | Monthly compliance report as CSV and PDF |
| Alerts | Reminders for missed logs and upcoming pickups |

The core idea: **a legal obligation becomes a dashboard**. A generator that logs every day can produce an audit-ready report in one click.

## 2. Who uses it

Three roles, each with its own screens. The role is stored on the user's profile and checked by both the frontend and the backend.

| Role | Device | Can do |
|---|---|---|
| `staff` | Phone (PWA) | Create and edit today's waste logs for their own generator |
| `vendor` | Phone (PWA) | See assigned pickups, confirm collected weight |
| `admin` | Laptop | See everything for their generator: dashboard, vendors, schedule pickups, export reports |

## 3. Architecture

Cloak has four tiers: users, features, one backend API, and data and services.

```mermaid
flowchart TD
  subgraph Users
    S[Generator staff<br/>mobile PWA]
    V[Vendor / composter<br/>mobile PWA]
    A[RWA admin<br/>web dashboard]
  end

  subgraph Frontend["Frontend (Next.js)"]
    L[Waste log]
    P[Pickups]
    D[Dashboard]
    R[Reports]
  end

  API[Backend API<br/>FastAPI: auth, roles, rules, alert checks]

  subgraph Data["Data and services (Supabase + others)"]
    DB[(PostgreSQL)]
    FS[File storage<br/>waste photos]
    N[Notifications<br/>SMS / WhatsApp / email]
  end

  S --> L
  V --> P
  A --> D
  A --> R
  L --> API
  P --> API
  D --> API
  R --> API
  API --> DB
  API --> FS
  API --> N
```

How the tiers fit together:

- **One frontend, three experiences.** A single Next.js app shows different screens depending on the logged-in role. It is installable as a PWA so staff and vendors do not need a native app.
- **One backend.** Every rule (who can see what, what counts as a valid log, which days are missed) lives in the FastAPI backend, so the frontend stays thin.
- **Supabase for the plumbing.** It provides PostgreSQL, login and photo storage, which saves roughly a week of setup.
- **Notifications are optional for the pilot.** Email alone is enough to prove the idea. WhatsApp or SMS can come later.

## 4. Tech stack and why

| Layer | Choice | Why |
|---|---|---|
| Frontend | Next.js (React) as a PWA | One codebase for phone and laptop; easy deploy on Vercel |
| Backend | FastAPI (Python) | Quick to write, automatic API docs at `/docs`, good typing with Pydantic |
| Database | PostgreSQL via Supabase | Relational data fits logs and pickups; includes auth and storage |
| Reports | `reportlab` (PDF), Python `csv` module | Simple and runs on the backend |
| Hosting | Vercel (frontend), Render (backend) | Free tiers, auto-deploy from GitHub |
| CI | GitHub Actions | Lint, test and build on every pull request |

Swap anything you are more comfortable with (for example Node instead of FastAPI). The architecture stays the same.

## 5. Repository structure

```
cloak/
  frontend/               Next.js app (create it with create-next-app)
  backend/
    app/
      main.py             FastAPI entry point, CORS, /health
    db/
      schema.sql          Full database schema
    tests/
      test_health.py      First test
    pytest.ini            Makes `app` importable in tests
    requirements.txt
  docs/
    issues.md             26 GitHub issues grouped by week
  .github/
    workflows/ci.yml      CI for backend and frontend
    pull_request_template.md
  .env.example            Names of required environment variables
  .gitignore
  README.md
```

Planned backend layout as it grows (add files as each feature is built):

```
backend/app/
  main.py
  auth.py                 Verify Supabase token, load the user's role
  deps.py                 Reusable dependencies (current user, role guards)
  routers/
    logs.py               Waste log endpoints
    pickups.py            Pickup endpoints
    vendors.py            Vendor endpoints
    dashboard.py          Summary endpoints
    reports.py            CSV and PDF export
  services/
    alerts.py             Missed-log and reminder checks
    reports.py            Report building
```

## 6. Data model

```mermaid
erDiagram
  GENERATORS ||--o{ PROFILES : has
  GENERATORS ||--o{ WASTE_LOGS : records
  GENERATORS ||--o{ PICKUPS : receives
  VENDORS ||--o{ PICKUPS : performs
  PROFILES ||--o{ WASTE_LOGS : writes

  GENERATORS {
    uuid id PK
    text name
    text kind
    text address
  }
  PROFILES {
    uuid id PK
    text full_name
    enum role
    uuid generator_id FK
    text phone
  }
  VENDORS {
    uuid id PK
    text name
    text phone
    text service_type
  }
  WASTE_LOGS {
    uuid id PK
    uuid generator_id FK
    uuid logged_by FK
    date log_date
    enum type
    numeric weight_kg
    enum disposal
    text photo_url
  }
  PICKUPS {
    uuid id PK
    uuid generator_id FK
    uuid vendor_id FK
    date scheduled_for
    enum status
    numeric collected_kg
  }
```

Notes:
- **Enums:** `user_role` (staff, vendor, admin), `waste_type` (wet, dry, garden, other), `disposal_method` (on_site, vendor_pickup), `pickup_status` (scheduled, completed, missed).
- **Two views** in `schema.sql` do the heavy lifting: `monthly_waste_summary` (feeds the dashboard and the report) and `days_without_log` (feeds missed-log alerts).
- **Row-level security** is switched on so a user only sees their own generator's data. The starter policies cover profiles, waste logs and pickups. Review and extend them before the pilot, especially for the vendor role and for admin write access.

## 7. API design

These are the planned endpoints. FastAPI will generate interactive docs for them at `/docs` once they exist. Every endpoint except `/health` needs a valid login token.

| Method | Path | Role | Description |
|---|---|---|---|
| GET | `/health` | public | Health check (exists now) |
| GET | `/me` | any | Current user, role and generator |
| POST | `/logs` | staff, admin | Create a waste log entry |
| GET | `/logs?from=&to=` | staff, admin | List entries for the user's generator |
| PATCH | `/logs/{id}` | staff, admin | Edit an entry (same day for staff) |
| DELETE | `/logs/{id}` | admin | Delete an entry |
| POST | `/logs/{id}/photo` | staff, admin | Attach a photo |
| GET | `/dashboard/summary?range=` | admin | Totals, split, trend |
| GET | `/dashboard/missed-days` | admin | Days with no log |
| GET | `/vendors` | admin | List vendors |
| POST | `/vendors` | admin | Add a vendor |
| POST | `/pickups` | admin | Schedule a pickup |
| GET | `/pickups?date=` | vendor, admin | Pickups for today or a date |
| PATCH | `/pickups/{id}/confirm` | vendor | Confirm collected weight |
| GET | `/reports/monthly?month=&format=csv|pdf` | admin | Compliance report |

Validation rules to implement in the backend:
- `weight_kg` must be zero or more, and below a sensible upper limit (reject obvious typos such as 5000 kg for one entry).
- `log_date` cannot be in the future.
- Staff can only edit entries from the current day.
- A pickup can only be confirmed by the vendor it was assigned to.

## 8. Key flows

### Daily waste logging

```mermaid
sequenceDiagram
  participant Staff
  participant App as Next.js app
  participant API as FastAPI
  participant DB as Supabase

  Staff->>App: Enter weight, type, photo
  App->>API: POST /logs (with login token)
  API->>API: Check role and validate fields
  API->>DB: Insert waste_logs row
  App->>DB: Upload photo to storage
  API-->>App: Saved
  App-->>Staff: Confirmation and today's total
```

### Missed-log alert
1. A scheduled job (once a day, in the evening) reads the `days_without_log` view.
2. For each generator with no log today, it sends a reminder to that generator's staff.
3. If a second day is missed, it also notifies the admin.

### Monthly report
1. Admin picks a month and a format.
2. Backend reads `monthly_waste_summary` for that generator and month.
3. It builds a CSV or PDF with totals by waste type and by disposal method, the number of days logged, and the list of pickups with collected weights.
4. The file is returned as a download.

## 9. Local setup

You need: Git, Python 3.12, Node.js 20, and a free Supabase account.

1. **Clone and configure**
   ```
   git clone https://github.com/<your-org>/cloak.git
   cd cloak
   cp .env.example .env
   ```
   Fill in `.env` with your own keys. Never commit this file.

2. **Database**
   Create a Supabase project, open the SQL editor, paste `backend/db/schema.sql` and run it.
   Copy the project URL and keys into `.env`.

3. **Backend**
   ```
   cd backend
   python -m venv .venv
   source .venv/bin/activate        # Windows: .venv\Scripts\activate
   pip install -r requirements.txt
   uvicorn app.main:app --reload
   ```
   Open `http://localhost:8000/health`. You should see `{"status":"ok"}`.
   Interactive docs are at `http://localhost:8000/docs`.

4. **Frontend**
   ```
   cd frontend
   npx create-next-app@latest .
   npm run dev
   ```
   Open `http://localhost:3000`.

## 10. Step-by-step build guide

Build in this order. Each step is one or more GitHub issues (see `docs/issues.md`) and one pull request.

### Step 1: Foundation (week 1)
1. Set up the repo, branch protection and PR template.
2. Scaffold the frontend and confirm the backend `/health` works.
3. Run `schema.sql` in Supabase.
4. Add login with Supabase auth in the frontend.
5. In the backend, write `auth.py`: read the token from the `Authorization` header, verify it, load the user's profile and role.
6. Add role-based routing in the frontend (staff, vendor and admin land on different home screens).

**Done when:** you can sign up, log in, and the app shows a different home screen per role.

### Step 2: Waste log (week 2)
1. Backend: `POST /logs` and `GET /logs` with validation.
2. Frontend: a log form with big touch-friendly inputs. Weight, type buttons, a photo button, Save.
3. Photo upload to Supabase storage; save the URL on the log.
4. List today's entries with edit and delete for the same day.

**Done when:** a staff member can record a day's waste in under 20 seconds on a phone.

### Step 3: Dashboard (week 2)
1. Backend: `GET /dashboard/summary` reading `monthly_waste_summary` and daily sums.
2. Frontend: totals cards, a daily trend chart, an on-site vs sent-out split.
3. Highlight days with no log using `days_without_log`.

**Done when:** an admin sees live numbers that change as staff add logs.

### Step 4: Vendors and pickups (week 3)
1. Backend and frontend for adding vendors.
2. Admin can schedule a pickup.
3. Vendor home screen lists today's pickups; vendor confirms collected weight.
4. Confirmed pickups appear in the dashboard and report.

**Done when:** a pickup goes from scheduled to completed with a recorded weight.

### Step 5: Alerts and reports (week 3)
1. Write `services/alerts.py` and run it on a schedule (Render cron job or a GitHub Actions scheduled workflow).
2. Start with email, add WhatsApp or SMS later if time allows.
3. Report endpoints for CSV first, then PDF with `reportlab`.

**Done when:** a missed log sends a reminder and an admin can download a monthly report.

### Step 6: Pilot and polish (weeks 3 and 4)
1. Run the pilot (see section 15).
2. Fix what real users struggle with.
3. Add screenshots, a demo GIF and your pilot numbers to this README.

## 11. Testing

| Level | Tool | What to test |
|---|---|---|
| Backend unit and API | `pytest` with FastAPI `TestClient` | Validation rules, role checks, report totals |
| Backend lint | `ruff` | Style and common mistakes |
| Frontend | `npm run lint` and `npm run build` | Build must pass before merge |
| Manual | Real phone | Log flow, photo upload, install as PWA |

Run backend checks:
```
cd backend
ruff check .
pytest
```

Run the same checks automatically: GitHub Actions runs them on every pull request (`.github/workflows/ci.yml`).

Write tests as you build each endpoint. The most valuable ones check the rules above: a staff user cannot read another generator's logs, a negative weight is rejected, and a vendor cannot confirm someone else's pickup.

## 12. Deployment

| Part | Where | How |
|---|---|---|
| Database, auth, storage | Supabase | Already hosted |
| Backend | Render (web service) | Connect the repo, root directory `backend`, start command `uvicorn app.main:app --host 0.0.0.0 --port $PORT` |
| Frontend | Vercel | Connect the repo, root directory `frontend` |
| Scheduled alerts | Render cron job or GitHub Actions schedule | Runs the alert script once a day |

Set the same environment variables (see `.env.example`) in Render and Vercel. Set `FRONTEND_ORIGIN` on the backend to your live Vercel URL so CORS allows it.

Free tiers can sleep when idle, so open the app a few minutes before a demo.

## 13. Team workflow

- Never commit to `main`. Use branches such as `feature/waste-log` or `fix/login-bug`.
- One pull request per issue, linked with `Closes #<number>`.
- At least one teammate reviews each PR, and CI must be green.
- Merge small and often, at least every two or three days.
- Never commit `.env`, keys or real user data.
- Tag the demo version as `v1.0` and freeze `main` before the hackathon.

Suggested split for a team of four: one person on auth and the backend core, one on the waste log and dashboard screens, one on vendors, pickups and alerts, one on reports, deployment and the pitch.

## 14. Four-week roadmap

| Week | Goal | Output |
|---|---|---|
| 1 | Foundation | Repo, schema, login, role routing, 2 or 3 real conversations with generators |
| 2 | Core product | Waste log and dashboard working end to end |
| 3 | Vendors, alerts, reports | Pickups, reminders, report export, pilot started |
| 4 | Polish and pitch | Pilot fixes, real numbers, deployed app, demo script |

## 15. Pilot plan

A real pilot is worth more than any mock demo.

1. **Pick one site** you can reach easily, such as a hostel mess, a college canteen or a nearby society.
2. **Agree the scope** with the person in charge: who will log, how often, for how long.
3. **Train staff in five minutes**, on their own phones.
4. **Collect numbers:** kilograms logged, days covered, missed days, time per entry.
5. **Collect feedback** after one week and fix the top three complaints.
6. **Use it in the pitch:** "We turn a legal obligation into a dashboard, and two weeks of real data shows it works."

## 16. Troubleshooting

| Problem | Likely cause | Fix |
|---|---|---|
| `ModuleNotFoundError: app` when running tests | Running pytest from the wrong folder | Run it from `backend/` (see `pytest.ini`) |
| Frontend cannot reach backend | CORS or wrong URL | Check `FRONTEND_ORIGIN` and `BACKEND_URL` in `.env` |
| Login works but no data shows | Row-level security blocks the query | Check the user has a profile row with a `generator_id` |
| CI fails on frontend `npm ci` | Missing `package-lock.json` | Commit the lock file that `create-next-app` creates |
| Photo upload fails | Storage bucket missing or private | Create a bucket in Supabase and add an upload policy |
| Backend slow on first request | Free tier was asleep | Open the `/health` URL a few minutes before the demo |

## 17. Status

| Item | State |
|---|---|
| Repo skeleton, CI, schema, issue list | Written |
| `/health` endpoint and first test | Written, not yet run in a full environment |
| `schema.sql` | Written, not yet run against a real PostgreSQL database |
| Frontend | Not started |
| Features in sections 7 and 10 | Planned |

Update this table as you go. Honest status in the README helps teammates and judges.

## Team
Add names and roles here.

## Licence
MIT
