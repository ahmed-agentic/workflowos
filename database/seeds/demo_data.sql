BEGIN;

INSERT INTO organisations (id, name, slug, plan) VALUES
  ('10000000-0000-0000-0000-000000000001', 'Acme Operations Ltd', 'acme-ops', 'growth'),
  ('10000000-0000-0000-0000-000000000002', 'DevCo Engineering',   'devco-eng', 'starter');

INSERT INTO users (id, org_id, email, password_hash, full_name, role) VALUES
  ('20000000-0000-0000-0000-000000000001',
   '10000000-0000-0000-0000-000000000001',
   'admin@workflowos.dev',
   '$2b$12$EixZaYVK1fsbw1ZfbX3OXePaWxn96p36WQoeG6Lruj3vjPGga31lW',
   'Alex Rivera', 'admin'),
  ('20000000-0000-0000-0000-000000000002',
   '10000000-0000-0000-0000-000000000001',
   'editor@workflowos.dev',
   '$2b$12$EixZaYVK1fsbw1ZfbX3OXePaWxn96p36WQoeG6Lruj3vjPGga31lW',
   'Jordan Kim', 'editor');

-- Workflows
INSERT INTO workflows (id, org_id, name, description, trigger_type, is_active, created_by, version, tags) VALUES
  ('30000000-0000-0000-0000-000000000001',
   '10000000-0000-0000-0000-000000000001',
   'Customer Onboarding Automation', 'Webhook-triggered signup routing with AI segmentation',
   'webhook', TRUE, '20000000-0000-0000-0000-000000000001', 3, ARRAY['onboarding','crm']),
  ('30000000-0000-0000-0000-000000000002',
   '10000000-0000-0000-0000-000000000001',
   'Daily Intelligence Briefing', 'Cron-scheduled AI news briefing to team email',
   'cron', TRUE, '20000000-0000-0000-0000-000000000001', 1, ARRAY['briefing','intelligence']),
  ('30000000-0000-0000-0000-000000000003',
   '10000000-0000-0000-0000-000000000001',
   'Support Ticket Triage', 'Classifies and routes inbound support tickets',
   'webhook', TRUE, '20000000-0000-0000-0000-000000000002', 2, ARRAY['support','ai']),
  ('30000000-0000-0000-0000-000000000004',
   '10000000-0000-0000-0000-000000000001',
   'Invoice Processing Pipeline', 'Extracts invoice data from email attachments and logs to ERP',
   'http-poll', FALSE, '20000000-0000-0000-0000-000000000001', 1, ARRAY['finance','ocr']);

-- Sample completed runs
INSERT INTO runs (id, workflow_id, org_id, trigger_type, status, started_at, finished_at, duration_ms, step_count) VALUES
  (uuid_generate_v4(), '30000000-0000-0000-0000-000000000001',
   '10000000-0000-0000-0000-000000000001', 'webhook', 'completed',
   NOW() - INTERVAL '2 hours', NOW() - INTERVAL '2 hours' + INTERVAL '4200ms', 4200, 7),
  (uuid_generate_v4(), '30000000-0000-0000-0000-000000000002',
   '10000000-0000-0000-0000-000000000001', 'cron', 'completed',
   NOW() - INTERVAL '5 hours', NOW() - INTERVAL '5 hours' + INTERVAL '18400ms', 18400, 6),
  (uuid_generate_v4(), '30000000-0000-0000-0000-000000000001',
   '10000000-0000-0000-0000-000000000001', 'webhook', 'failed',
   NOW() - INTERVAL '1 day', NOW() - INTERVAL '1 day' + INTERVAL '2100ms', 2100, 3);

COMMIT;
