<?php
/* EHMS API foundation. Include this once; it pulls in the template helpers (password_check, rate_limit_hit)
   and the shared honey core, then the v1 API modules. */
require_once dirname(__DIR__) . '/dbinfo.inc.php';
require_once dirname(__DIR__) . '/admin.func.php';
require_once dirname(__DIR__) . '/honey.php';
require_once __DIR__ . '/http.php';
require_once __DIR__ . '/audit.php';
require_once __DIR__ . '/policy.php';
require_once __DIR__ . '/org.php';
require_once __DIR__ . '/auth.php';
require_once __DIR__ . '/idempotency.php';
require_once __DIR__ . '/farmers.php';
require_once __DIR__ . '/geo.php';
require_once __DIR__ . '/farms.php';
require_once __DIR__ . '/apiaries.php';
require_once __DIR__ . '/hives.php';
require_once __DIR__ . '/lifecycle_engine.php';
require_once __DIR__ . '/lifecycle_rules.php';
require_once __DIR__ . '/lifecycle.php';
require_once __DIR__ . '/tasks.php';
require_once __DIR__ . '/forecast.php';
require_once __DIR__ . '/fieldwork.php';
require_once __DIR__ . '/stock.php';
require_once __DIR__ . '/quality.php';
require_once __DIR__ . '/procurement.php';
require_once __DIR__ . '/processing.php';
require_once __DIR__ . '/packaging.php';
require_once __DIR__ . '/sales.php';
require_once __DIR__ . '/finance.php';
require_once __DIR__ . '/trace.php';
require_once __DIR__ . '/commercial_reports.php';
require_once __DIR__ . '/dashboard_cards.php';
require_once __DIR__ . '/sync.php';
require_once __DIR__ . '/reports.php';
require_once __DIR__ . '/report_export.php';
require_once __DIR__ . '/router.php';
