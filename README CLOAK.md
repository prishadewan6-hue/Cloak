# Cloak

A compliance and tracking app for bulk waste generators in Delhi (RWAs, hostels, hotels, malls, campuses).
It turns the on-site wet-waste obligation under the Solid Waste Management Rules into a daily log, a live dashboard and a one-click audit report.

> Hackathon project, Delhi Technical University. Built in 4 weeks.

## The problem
Bulk waste generators must process wet waste on-site and keep records, but most do it on paper or not at all.
Cloak gives them a 20-second daily log, vendor pickup tracking and a monthly compliance report.

## Features
| Feature | Who uses it | What it does |
|---|---|---|
| Waste log | Generator staff | Record weight, waste type and a photo each day |
| Pickups | Vendors / composters | See scheduled pickups, confirm collected weight |
| Dashboard | RWA admin | Daily and weekly trends, on-site vs sent-out split, missed-log flags |
| Reports | RWA admin | One-click monthly compliance report (PDF / CSV) |
| Alerts | Everyone | Reminders for missed logs and upcoming pickups |

## Tech stack
- Frontend: Next.js (React, PWA)
- Backend: FastAPI (Python)
- Database, auth, file storage: Supabase (PostgreSQL)
- Hosting: Vercel (frontend), Render (backend)
- CI: GitHub Actions

## Repo structure
```
cloak/
  frontend/        Next.js app
  backend/
    app/           FastAPI code
    db/schema.sql  Database schema
  docs/            Plan, issues, pitch notes
  .github/         CI workflow, PR template
```

## Getting started
1. Clone the repo and copy `.env.example` to `.env`, then fill in your own keys.
2. Create a Supabase project and run `backend/db/schema.sql` in its SQL editor.
3. Backend:
   ```
   cd backend
   python -m venv .venv && source .venv/bin/activate
   pip install -r requirements.txt
   uvicorn app.main:app --reload
   ```
4. Frontend:
   ```
   cd frontend
   npx create-next-app@latest .
   npm run dev
   ```

## Team workflow
- Never commit to `main`. Use branches like `feature/waste-log` or `fix/login-bug`.
- One pull request per issue, linked with `Closes #<number>`.
- At least one teammate reviews each PR. CI must be green before merging.
- Never commit `.env` or any keys.

## Roadmap
- Week 1: auth, roles, database
- Week 2: waste log and dashboard
- Week 3: pickups, alerts, report export, start the pilot
- Week 4: fix issues from the pilot, collect real numbers, prepare the pitch

## Team
Add names and roles here.

## Licence
MIT
