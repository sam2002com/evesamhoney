# Legacy removal — batch 3 plan (LOCAL ONLY)

Prepared 2026-08-11. Batches 1–2 already removed 35 files + the Reports cluster.
`settings/` is at 189 php files locally.

**Rules for this batch**
- Localhost only: `C:\xampp\htdocs\laquete_tours` and the local DB. Do NOT SSH,
  SFTP or run remote migrations — Sam deploys to the server himself.
- Before deleting: `tar czf _legacy_removed/legacy_batch3_<stamp>.tar.gz <files>`
- For a file with a router act, also remove from `dashboard.php`: (a) the
  `case "<act>":` block in the switch, (b) the matching
  `else if(@$_GET['act']=='<act>')` rights block, (c) the `is_allowed("<act>")`
  sidebar `<li>`.
- After deleting: `php -l dashboard.php`, then confirm every router include still
  resolves, then render the live acts with
  `php C:\Users\Admin\StudioProjects\laquetesafaris\portal_probe.php <act>`.
- Watch out: `dashboard.php` sidebar blocks sit INSIDE php, so don't introduce a
  stray `<?php` when removing one (that broke the file once already).

---

## A. DELETE — inherited module, no tourism use (34 files)

### Production / stock / kitchen — router-reachable (remove case + menu too)
| file | router act |
|---|---|
| add_product_ingredient.php | add-product-ingredient |
| add_product_item_activity.php | add-product-item-activity |
| add_product_item_byproduct.php | add-product-byproduct |
| add_product_items.php | add-product-items |
| add_request_ingredient.php | request-ingredient |
| add_stock_purchase.php | add-stock-purchase |
| approve_ingredient_request_details.php | approve-ingredient-request-details |
| approve_stock_purchase_details.php | approve-stock-purchase-details |
| product_item_details.php | product-item-details |
| stock_purchase_details.php | stock-purchase-details |
| view_approve_ingredient_request.php | ingredient-request |
| view_approve_stock_purchase.php | view-approve-stock-purchase |
| view_approved_ingredients.php | view-approved-ingredients |
| view_kitchen_stock.php | view-kitchen-stock |
| view_product_ingredient.php | view-product-ingredient |
| view_product_item_activity.php | view-product-item-activity |
| view_product_item_byproduct.php | view-product-item-byproduct |
| view_product_items.php | view-product-item |
| view_stock_purchase.php | view-stock-purchase |
| view_stock_purchase_history.php | view-stock-purchase-history |
| view_stock.php | view-stock  *(verify: references bare `stock` table)* |

Sidebar groups that become empty and should go with them: **Stock** and
**Kitchen/Requisition**, plus the product-item entries under Settings.

### Production includes / orphans (no router case)
obj_approve_ingredient_request_details.php, obj_approve_stock_purchase_details.php,
obj_stock_purchase_details.php, obj_product_in_production.php,
obj_product_in_production_details.php

### ShortTerm RSL (SACCO)
add_shortterm_rsl.php (add-shortterm-rsl), view_shortterm_rsl.php
(view-shortterm-rsl), func_shortterm_rsl_details.php (shortterm-rsl-details)

### Datacapture / device / stage-operator (SACCO roles)
view_datacapture.php (view-client-datacapture),
func_client_datacapture_details.php (client-datacapture-details),
func_obj_client_datacapture_details.php,
func_obj_client_stage_operator_details.php, func_obj_device_mobile_details.php,
obj_device_mobile_update.php

---

## B. EDIT, do NOT delete — live tourism files with legacy references (11)

**False positive — cosmetic only.** These matched the scan solely because of a
leftover local variable `$production_cost = $site[4];`. There is no `production_*`
table access. Rename the variable or leave it; do not delete these files:
`obj_site_details.php`, `obj_hotel_details.php`, `obj_site_activity_details.php`,
`obj_hotel_activity_details.php`

**Real breakage to fix (these pages currently fatal on PHP 8):**
- `func_vehicle_details.php` — references `crew` / `vehicle_crew`; strip the crew
  block. Vehicle details is live (transport assignment).
- `func_obj_vehicle_crew.php` — `vehicle_product`; delete once the crew block above
  is gone and nothing includes it.
- `func_obj_vehicle_details.php` — references `route` and
  `route_terminal_queue_removed`. Remove the Route table section and the
  "Approved routes" / "Return to fleet" buttons. **Note the delete-on-empty bug at
  ~line 233: `delete from client_driver_vehicle where id='$vehicle[0]'` uses the
  vehicle id against the join table's own id column.**
- `func_obj_vehicle_route.php` — `route`; goes with "Approved routes".
- `view_archived_vehicle.php` — strip the `client_datacapture_vehicle` reference.
- `view_pending_driver.php` (view-pending-client) — `client_datacapture_driver`;
  decide keep-and-strip vs delete.
- `func_client_director_details.php` (client-director-details),
  `func_client_tourist_details.php`,
  `func_obj_client_stage_operator_stages.php` — strip
  `client_stage_operator_stage` / `route` references. Directors and Customers are
  live screens.

---

## C. Also outstanding
Dead sidebar links with no file and no router case: `view-booking`,
`view-active-bookings`, `view-trip`.