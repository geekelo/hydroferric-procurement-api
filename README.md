# Hydroferric Procurement API

Standalone Rails 7 API for the Hydroferric requisition front end  
(`../hydroferric-procurement`).

Rails module name: **`Api`**  
Local URL: **http://127.0.0.1:3001**

## Setup

```bash
cd /Users/apple/Projects/geekelo/hydroferric-procurement-api
bundle config set --local path 'vendor/bundle'
bundle install
bin/rails db:prepare db:seed
```

`db:seed` creates the demonstration workspace only when it is missing. Existing requests and signed-in sessions stay in place across restarts. Use **Restore demonstration data** in the app, or `POST /api/v1/workspace/reset`, to wipe the workspace on purpose.

Node 20+ is required for the domain engine (`domain/` + `scripts/apply-action.mjs`).

```bash
export HYDROFERRIC_NODE="$(command -v node)"   # if needed
bin/rails server -p 3001 -b 127.0.0.1
```

## Front end

In `hydroferric-procurement`:

```bash
# .env.development
VITE_API_URL=http://127.0.0.1:3001
npm run dev
```

## Endpoints

| Method | Path | Purpose |
| --- | --- | --- |
| GET | `/api/v1/desks` | Active users for sign-in |
| POST | `/api/v1/session` | `{ userId }` → `{ token, workspace }` |
| DELETE | `/api/v1/session` | Sign out |
| GET | `/api/v1/workspace` | Full workspace |
| PUT | `/api/v1/workspace` | Restore backup |
| POST | `/api/v1/workspace/reset` | Restore demo data |
| POST | `/api/v1/commands` | `{ command: { type, ... } }` |

Use `Authorization: Bearer <token>` on authenticated routes.

## Deploy

This folder is its own project (includes `.git` from `rails new`). Deploy **this directory** as the Rails app root—not the front-end repo.
# hydroferric-procurement-api
