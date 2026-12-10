# Phase 7 device test: commercial screens (FR-13 to FR-21, AC-05)

Not yet executed. Write PASS or FAIL and a note against each step; keep screenshots as evidence.

## Setup
1. Start Apache and MySQL in XAMPP. The dev database has migrations 010-014; the web copy is updated with `tools/deploy_local.ps1`.
2. Emulator: `flutter run`. Phone on the same Wi-Fi: `flutter run --dart-define=EHMS_HOST=<PC LAN IP>` (allow Apache through the Windows firewall). Use a debug build; release builds block plain http.
3. Accounts are `<role>@demo.ehms` with the demo password from the seed script (see PROGRESS.md). Log out and in to change role.
4. The money figures below assume no other sales, expenses or payables this month. If the database has older data, check the differences instead.

## A. Receive and approve (storekeeper, quality officer)
| # | Role | Step | Expected | Result |
|---|------|------|----------|--------|
| 1 | storekeeper | Deliveries > + > new supplier "Farmer Group A"; raw honey, net 60, price 400 | Received; lot in quarantine; amount KES 24000 | |
| 2 | storekeeper | Repeat for "Farmer Group B": net 40, price 500 | Amount KES 20000 | |
| 3 | storekeeper | Open delivery A | No Accept or Reject buttons | |
| 4 | quality officer | Open delivery A | Accept is disabled while the lot is quarantined | |
| 5 | quality officer | Quality queue > lot A > Record sample, moisture 25 | Sample failed; Release is refused | |
| 6 | quality officer | Record a second sample, moisture 18; Release with a reason | Sample passed; lot released | |
| 7 | quality officer | Do the same for lot B (moisture 18); accept both deliveries | Payables created | |
| 8 | storekeeper | Stock > lot A > Move more than 60 kg from QUAR to MAIN | Refused: not enough stock | |
| 9 | storekeeper | Move 60 kg (A) and 40 kg (B) to MAIN | Locations show MAIN | |

## B. Process and pack (production officer, quality officer)
| # | Role | Step | Expected | Result |
|---|------|------|----------|--------|
| 10 | production officer | Processing > + > lots A (60) and B (40) | Draft, input 100 kg | |
| 11 | production officer | Start; record "extraction" and "filtering" | In progress; lots A and B at 0 | |
| 12 | production officer | Complete with output 80, loss 5 | Refused: mass balance difference 15 kg | |
| 13 | production officer | Complete with output 98, loss 2 | Completed; yield 98%; output lot in quarantine | |
| 14 | quality officer | Sample (moisture 18) and release the output lot | Released | |
| 15 | storekeeper | Stock > Receive packaging: "Jar 500g", 300 units | Packaging lot created | |
| 16 | production officer | Packaging > SKUs > +: code H500, 500 g, price 600, shelf life 730 | SKU listed | |
| 17 | production officer | Packaging > +: bulk 98 kg, 150 packs, waste 0 | Refused: weight does not reconcile | |
| 18 | production officer | Same with 196 packs | Run created; best-before shown; 196 serials. Note one serial and its QR token | |

## C. Sell and get paid (sales officer, storekeeper, accountant)
| # | Role | Step | Expected | Result |
|---|------|------|----------|--------|
| 19 | sales officer | Sales > +: new customer; 20 packs; discount 15% | Refused: discount needs approval | |
| 20 | sales officer | Same with discount 0; Confirm | Total KES 12000; invoice issued; stock reserved; no Dispatch button | |
| 21 | storekeeper | Open the order; Dispatch | Dispatched; finished lot 176 | |
| 22 | accountant | Invoice: pay 5000 (M-Pesa, ref T1), then try ref T1 again | Partial; duplicate reference refused | |
| 23 | accountant | Pay 7000 (ref T2) | Paid; balance 0 | |
| 24 | sales officer | Order > Customer return: 2 packs, restock on | Credit KES 1200; refund due; no refund button | |
| 25 | accountant | Record refund 1200 | Paid; refund due 0 | |
| 26 | accountant | Supplier payables: pay Farmer Group A 10000 | Balance 14000 | |
| 27 | accountant | Expenses > +: transport 800, batch = the run number; open Finance | Revenue 10800; cost of goods 4040.82; gross margin 6759.18; operating profit 5959.18 | |

## D. Trace, recall, reports
| # | Role | Step | Expected | Result |
|---|------|------|----------|--------|
| 28 | any | Open `http://<host>/evesamhoney/appi/v1/index.php/v1/public/verify/<token>` in a browser | Product, batch, approved; no names, phones or GPS | |
| 29 | quality officer | Trace a pack with the noted serial | Both deliveries and suppliers, and the customer | |
| 30 | sales officer | Create and Confirm a second order for 5 packs (do not dispatch) | Reserved | |
| 31 | quality officer | Stock > lot A > Recall, with a reason | 3 lots recalled; customer listed; second order listed as blocked | |
| 32 | storekeeper | Dispatch the second order | Refused: lot not released | |
| 33 | any | Reload the public page from step 28 | Status recalled | |
| 34 | quality officer | Close the recall | Refused; names the finished lot | |
| 35 | quality officer | Open the finished lot: dispose 176 from MAIN and 2 from QUAR; record "stock disposed" for that lot; close | Recall closed | |
| 36 | accountant | Stock and sales reports > Receivables and Sales by product; export PDF and CSV | Tables with totals; share sheet opens; files readable | |
| 37 | storekeeper | Open a report | No export button | |

## E. Connection handling
| # | Step | Expected | Result |
|---|------|----------|--------|
| 38 | Open the delivery form, turn on airplane mode, save | "Cannot reach the server"; nothing is queued | |
| 39 | Fill a delivery form, go offline, tap save, go online, tap save again on the same form | Exactly one delivery | |

## Not covered here
The settings for moisture limit, mass-balance tolerance, VAT and maximum discount have no app screen; they are changed through the API and stay provisional until the owner approves them.
