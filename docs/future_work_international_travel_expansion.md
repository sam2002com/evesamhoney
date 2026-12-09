# Future Work: International Travel Expansion

Status: Deferred until domestic package and custom-booking flows are finalized.

INTERNATIONAL TRAVEL EXPANSION WORKPLAN

1. Define travel scope
   - Support Kenya to another country, another country to Kenya, multi-country
     tours, and foreign-only trips for Kenyan travellers.
   - Define supported transport: flights, rail, road border transfers, and ferries.
   - Keep staff quotation and availability confirmation mandatory.

2. Extend destination master data
   - Add country, region/state, city, and timezone to sites, hotels, airports,
     rail stations, and future transport terminals.
   - Create country and city setup pages.
   - Make Kenya the default country for existing records.

3. Extend routes and transport
   - Support international flight routes, rail routes, road transfers, and
     border crossings.
   - Store duration, operator, route status, and border or transfer notes.
   - Allow preset or custom routes with origin and destination terminals.

4. Update package itinerary creation
   - Show country and city with every stop.
   - Allow foreign hotels, sites, airports, and rail stations.
   - Keep Air transport and SGR transport as special itinerary destinations.
   - Apply timezone-aware timings and validate route order and terminals.

5. Update custom booking
   - Add Country > City > Destination Type > Destination selection.
   - Allow foreign attractions, hotels, airports, rail stations, and routes.
   - Preserve the current Kenya experience when Kenya is selected.
   - Support assisted international itinerary requests.

6. Add travel-document requirements
   - Set passport, visa, vaccination, transit, border, and emergency guidance
     by country.
   - Show traveller checklists and staff verification fields.

7. Add currency and quotation support
   - Store supplier currency for foreign services.
   - Lock the exchange rate used for each quotation.
   - Keep customer quotations in one chosen billing currency.

8. Update confirmation workflow
   - Validate country order, terminals, transport timing, border transfers,
     handovers, and documents.
   - Provide recovery actions: replace a stop, select another terminal, add
     pickup or drop-off, realign days, recalculate times, or add a route.
   - Retain blockers for unavailable suppliers, vehicle clashes, missing routes,
     and impossible timings.

9. Update app displays and bookings
   - Display countries, cities, terminal chains, requirements, and quotation
     information in package details, review, booking, tickets, and notifications.

10. Data migration and compatibility
    - Add fields without shifting positional API response indexes.
    - Backfill existing records with Kenya.
    - Append API fields and keep old app versions operational.

11. Testing
    - Test Kenya-only, Kenya to Zanzibar, Kenya to Kampala by road, and
      multi-country itineraries.
    - Test custom international bookings, staff confirmation, quotation,
      invoices, transport, timezone changes, and unavailable-stop scenarios.

12. Rollout order
    1. Country/city master data and migrations.
    2. Terminal and route enhancements.
    3. Package itinerary and confirmation updates.
    4. Custom-booking country selection.
    5. Traveller document checklist and quotation support.
    6. Pilot one or two countries before unrestricted international travel.
