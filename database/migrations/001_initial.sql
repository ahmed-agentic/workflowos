-- WorkflowOS — Initial Schema
-- PostgreSQL 16

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ── Organisations ─────────────────────────────────────────────────────────
CREATE TABLE organisations (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name        TEXT NOT NULL,
    slug        TEXT UNIQUE NOT NULL,
    plan        TEXT NOT NULL DEFAULT 'starter' CHECK (plan IN ('starter','growth','enterprise')),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ── Users ─────────────────────────────────────────────────────────────────
CREATE TABLE users (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    org_id          UUID NOT NULL REFERENCES organisations(id) ON DELETE CASCADE,
    email           TEXT UNIQUE NOT NULL,
    password_hash   TEXT NOT NULL,
    full_name       TEXT NOT NULL,
    role            TEXT NOT NULL DEFAULT 'member' CHECK (role IN ('admin','editor','viewer')),
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    last_login      TIMESTAMPTZ,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_users_org ON users(org_id);

-- ── Workflows ─────────────────────────────────────────────────────────────
CREATE TABLE workflows (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    org_id          UUID NOT NULL REFERENCES organisations(id) ON DELETE CASCADE,
    name            TEXT NOT NULL,
    description     TEXT,
    graph_json      JSONB NOT NULL DEFAULT '{"nodes":[],"edges":[]}',
    version         INTEGER NOT NULL DEFAULT 1,
    is_active       BOOLEAN NOT NULL DEFAULT FALSE,
    trigger_type    TEXT NOT NULL DEFAULT 'manual'
                        CHECK (trigger_type IN ('manual','webhook','cron','http-poll')),
    cron_expression TEXT,
    webhook_token   UUID UNIQUE DEFAULT uuid_generate_v4(),
    created_by      UUID NOT NULL REFERENCES users(id),
    updated_by      UUID REFERENCES users(id),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    tags            TEXT[] DEFAULT '{}'
);
CREATE INDEX idx_workflows_org     ON workflows(org_id);
CREATE INDEX idx_workflows_active  ON workflows(org_id, is_active);
CREATE INDEX idx_workflows_webhook ON workflows(webhook_token);

-- ── Workflow Versions ─────────────────────────────────────────────────────
CREATE TABLE workflow_versions (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    workflow_id UUID NOT NULL REFERENCES workflows(id) ON DELETE CASCADE,
    version     INTEGER NOT NULL,
    graph_json  JSONB NOT NULL,
    created_by  UUID NOT NULL REFERENCES users(id),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (workflow_id, version)
);

-- ── Runs ──────────────────────────────────────────────────────────────────
CREATE TABLE runs (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    workflow_id     UUID NOT NULL REFERENCES workflows(id) ON DELETE CASCADE,
    org_id          UUID NOT NULL REFERENCES organisations(id) ON DELETE CASCADE,
    trigger_type    TEXT NOT NULL,
    trigger_payload JSONB,
    status          TEXT NOT NULL DEFAULT 'queued'
                        CHECK (status IN ('queued','running','completed','failed','cancelled')),
    started_at      TIMESTAMPTZ,
    finished_at     TIMESTAMPTZ,
    duration_ms     INTEGER,
    step_count      INTEGER DEFAULT 0,
    error_message   TEXT,
    triggered_by    UUID REFERENCES users(id)
);
CREATE INDEX idx_runs_workflow   ON runs(workflow_id);
CREATE INDEX idx_runs_org_status ON runs(org_id, status);
CREATE INDEX idx_runs_started    ON runs(started_at DESC);

-- ── Run Steps ─────────────────────────────────────────────────────────────
CREATE TABLE run_steps (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    run_id      UUID NOT NULL REFERENCES runs(id) ON DELETE CASCADE,
    node_id     TEXT NOT NULL,
    node_type   TEXT NOT NULL,
    node_name   TEXT,
    status      TEXT NOT NULL CHECK (status IN ('success','failed','skipped')),
    input_json  JSONB,
    output_json JSONB,
    error       TEXT,
    duration_ms INTEGER,
    retries     INTEGER DEFAULT 0,
    started_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_steps_run_id ON run_steps(run_id);

-- ── Credentials ───────────────────────────────────────────────────────────
CREATE TABLE credentials (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    org_id          UUID NOT NULL REFERENCES organisations(id) ON DELETE CASCADE,
    name            TEXT NOT NULL,
    service         TEXT NOT NULL,   -- 'http', 'postgres', 'slack', 'google', 'smtp', etc.
    credential_type TEXT NOT NULL CHECK (credential_type IN ('api_key','oauth2','basic','connection_string','custom')),
    encrypted_value TEXT NOT NULL,   -- AES-256-GCM encrypted JSON
    iv              TEXT NOT NULL,   -- initialisation vector (hex)
    auth_tag        TEXT NOT NULL,   -- GCM auth tag (hex)
    created_by      UUID NOT NULL REFERENCES users(id),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (org_id, name)
);
CREATE INDEX idx_creds_org ON credentials(org_id);

-- ── Audit Log ─────────────────────────────────────────────────────────────
CREATE TABLE audit_log (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    org_id      UUID NOT NULL REFERENCES organisations(id) ON DELETE CASCADE,
    user_id     UUID REFERENCES users(id) ON DELETE SET NULL,
    action      TEXT NOT NULL,
    resource    TEXT NOT NULL,
    resource_id TEXT,
    metadata    JSONB,
    ip_address  INET,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_audit_org     ON audit_log(org_id, created_at DESC);
CREATE INDEX idx_audit_user    ON audit_log(user_id);
