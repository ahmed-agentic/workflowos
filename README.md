# WorkflowOS ⚙️

> **Visual Enterprise AI Workflow Orchestrator**
> Build, deploy, and monitor automation workflows with native AI nodes — a self-hosted N8N/Zapier alternative built from scratch for engineering teams.

[![Node.js 20](https://img.shields.io/badge/Node.js-20-339933?logo=nodedotjs)](https://nodejs.org)
[![TypeScript](https://img.shields.io/badge/TypeScript-5.3-3178C6?logo=typescript)](https://typescriptlang.org)
[![React](https://img.shields.io/badge/React-18-61DAFB?logo=react)](https://reactjs.org)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql)](https://postgresql.org)
[![BullMQ](https://img.shields.io/badge/BullMQ-5-DC143C)](https://docs.bullmq.io)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                            WorkflowOS                                    │
│                                                                           │
│  ┌──────────────────────────────────────┐                                │
│  │      React Frontend (Vite + TS)      │                                │
│  │  ┌────────────┐  ┌─────────────────┐ │                                │
│  │  │ React Flow │  │  Run History    │ │                                │
│  │  │  Canvas    │  │  Dashboard      │ │                                │
│  │  └────────────┘  └─────────────────┘ │                                │
│  └────────────────────┬─────────────────┘                                │
│                        │ REST / WebSocket                                 │
│  ┌─────────────────────▼──────────────┐                                  │
│  │       Express.js API               │                                  │
│  │  ┌─────────────┐ ┌───────────────┐ │                                  │
│  │  │  Workflow   │ │  Execution    │ │                                  │
│  │  │  CRUD API   │ │  Trigger API  │ │                                  │
│  │  └─────────────┘ └───────────────┘ │                                  │
│  └────────────────────────────────────┘                                  │
│            │                    │                                         │
│  ┌─────────▼──────┐  ┌──────────▼────────────────────────────┐          │
│  │   PostgreSQL    │  │            BullMQ Workers              │          │
│  │  - workflows    │  │  ┌──────────────────────────────────┐  │          │
│  │  - runs         │  │  │  DAG Executor (async, parallel)  │  │          │
│  │  - credentials  │  │  │  - topological sort              │  │          │
│  │  - audit log    │  │  │  - conditional branching         │  │          │
│  └─────────────────┘  │  │  - retry / dead-letter queue     │  │          │
│                        │  └──────────────────────────────────┘  │          │
│  ┌─────────────────┐  └────────────────────────────────────────┘          │
│  │      Redis       │                                                       │
│  │  - BullMQ queue  │                                                       │
│  │  - run events    │                                                       │
│  └─────────────────┘                                                        │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## Node Library

### Trigger Nodes
| Node | Description |
|------|-------------|
| `webhook` | Receive HTTP POST on unique URL |
| `cron` | Schedule with cron expression |
| `manual` | Manual trigger from UI |
| `http-poll` | Poll an HTTP endpoint on interval |

### Action Nodes
| Node | Description |
|------|-------------|
| `http-request` | Make HTTP/REST API calls |
| `postgres-query` | Execute parameterised SQL |
| `send-email` | SendGrid transactional email |
| `slack-message` | Post to Slack channel |
| `google-sheets` | Read/write Google Sheets rows |
| `transform` | JavaScript expression transformer |
| `filter` | Drop items not matching condition |
| `split` | Fan-out array items |
| `merge` | Merge parallel branch outputs |

### AI Nodes
| Node | Model | Output |
|------|-------|--------|
| `ai-classify` | GPT-4o-mini | `{category: str, confidence: float}` |
| `ai-extract` | GPT-4o | Structured JSON matching user schema |
| `ai-summarise` | GPT-4o-mini | Plain-text summary (configurable length) |
| `ai-generate` | GPT-4o | Free-form text generation |
| `ai-decide` | GPT-4o-mini | `{decision: bool, reasoning: str}` |
| `ai-translate` | GPT-4o-mini | Translated text with source language detected |

---

## Quickstart

```bash
git clone https://github.com/dr-ahmed-ai/workflowos && cd workflowos
cp .env.example .env
make up            # starts api, worker, postgres, redis
make seed          # loads 12 example workflow templates
open http://localhost:5173
```

**Demo credentials:** `admin@workflowos.dev` / `Admin#2025!`

---

## API Reference

| Method | Path | Description |
|--------|------|-------------|
| POST | `/api/v1/workflows` | Create workflow |
| GET | `/api/v1/workflows` | List workflows (org-scoped) |
| GET | `/api/v1/workflows/{id}` | Get workflow with graph JSON |
| PUT | `/api/v1/workflows/{id}` | Update graph (auto-versions) |
| DELETE | `/api/v1/workflows/{id}` | Soft delete |
| POST | `/api/v1/workflows/{id}/activate` | Enable/disable |
| POST | `/api/v1/workflows/{id}/trigger` | Manual trigger with payload |
| GET | `/api/v1/workflows/{id}/versions` | List all versions |
| POST | `/api/v1/workflows/{id}/rollback/{version}` | Rollback to version |
| GET | `/api/v1/runs` | List runs (paginated, filterable) |
| GET | `/api/v1/runs/{id}` | Run detail with step log |
| GET | `/api/v1/webhooks/{token}` | Inbound webhook receiver |
| GET | `/api/v1/credentials` | List (names only, no values) |
| POST | `/api/v1/credentials` | Create encrypted credential |

---

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Frontend | React 18, TypeScript, Vite, React Flow 11, Tailwind CSS, Zustand |
| Backend | Node.js 20, Express.js 4, TypeScript, Zod validation |
| AI Nodes | OpenAI GPT-4o + GPT-4o-mini, structured JSON output |
| Execution | Custom async DAG executor, Node.js worker_threads |
| Queue | BullMQ 5 (Redis-backed), exponential backoff retry |
| Database | PostgreSQL 16 (node-postgres) |
| Credential Vault | AES-256-GCM, env-managed master key |
| Auth | JWT (jsonwebtoken), bcrypt, team invite flow |
| Scheduler | node-cron + BullMQ delayed jobs |
| Deployment | Docker Compose, GitHub Actions |

---

## Repo Structure

```
workflowos/
├── apps/
│   ├── api/                    # Express.js backend
│   │   ├── src/
│   │   │   ├── routes/         # workflows, runs, webhooks, credentials, auth
│   │   │   ├── executor/       # DAG execution engine
│   │   │   │   ├── dag.ts      # topological sort + parallel runner
│   │   │   │   ├── context.ts  # execution context / variable resolution
│   │   │   │   └── nodes/      # one file per node type
│   │   │   ├── nodes/          # node definitions + schemas
│   │   │   ├── vault/          # AES-256-GCM credential vault
│   │   │   ├── scheduler/      # cron job management
│   │   │   └── db/             # migrations, queries
│   │   └── Dockerfile
│   └── frontend/               # React + Vite
│       ├── src/
│       │   ├── canvas/         # React Flow canvas + node components
│       │   ├── nodes/          # visual node config panels
│       │   ├── stores/         # Zustand state
│       │   └── pages/
│       └── Dockerfile
├── database/
│   ├── migrations/
│   └── seeds/
├── sample_workflows/
│   ├── customer_onboarding.json
│   ├── daily_briefing.json
│   └── support_triage.json
├── docker-compose.yml
├── .env.example
├── .github/workflows/ci.yml
└── Makefile
```
