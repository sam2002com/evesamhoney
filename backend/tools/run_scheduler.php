<?php
/* Daily lifecycle scheduler (FR-10). Run once a day (and optionally hourly to retry failed deliveries), e.g.
     Windows Task Scheduler:  C:\xampp\php\php.exe C:\xampp\htdocs\evesamhoney\tools\run_scheduler.php
     Linux cron:              5 6 * * * php /var/www/evesamhoney/tools/run_scheduler.php
   Safe to run repeatedly: notifications are deduplicated and a lock stops overlapping runs. It never records lifecycle events. */
if (PHP_SAPI !== 'cli') { http_response_code(403); exit("CLI only\n"); }
chdir(dirname(__DIR__));
require_once 'include/ehms/bootstrap.php';
$r = ehms_scheduler_run(null);
echo json_encode($r, JSON_PRETTY_PRINT), "\n";
exit($r['status'] === 'ok' || $r['status'] === 'skipped_locked' ? 0 : 1);
