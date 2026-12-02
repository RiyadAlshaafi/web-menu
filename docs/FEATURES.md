# Tawla: All Features and Non-Features

Version 2.8.8. Written 1 November 2026 from the code, not from memory.

- **Part 1:** what each person can do
- **Part 2:** big and small features shown in the Windows setup
- **Part 3:** non-features, meaning what Tawla does not do
- **Part 4:** behind the scenes, meaning work users never see

---

# Part 1: Features

## Guests (phone, no app, no account)

### Getting in
- Scan the table's QR code to open the menu
- Choose English or Arabic; Arabic reads right to left
- See the cafe's name and colours
- Get a clear message if the QR code is invalid

### Menu
- Read dishes with photos and prices
- Filter by category
- See featured dishes (Spotlight, Chef's Pick)
- See discounted prices
- Two menu designs, picked by the admin: list or photo grid
- Sold-out and unavailable dishes are marked

### Ordering
- Add dishes and change quantities (up to 99 of one dish at a time)
- Remove ingredients and add paid or free extras
- Review the order before sending
- Add more rounds to the same table later
- Only one phone orders per table; other phones can browse
- If a dish has just run out, the guest is told which one

### After ordering
- Live tab with status: Received, Preparing, Ready, Served
- Notice when the cashier refuses a dish
- Call staff
- Request the bill, once the order is served
- Choose how they will pay
- See the final bill and a "Paid" screen

### When ordering is blocked (guests can still browse)
- Guest is too far from the cafe (location check)
- Location is denied or unreadable, with Allow and Retry buttons
- No cashier is online
- Too many requests from one phone or table

## Cashier (Windows till or web)

### Signing in
- Tap your name and type a 4-digit PIN
- Too many wrong PINs locks that cashier for a while

### Quick takeout
- Sell without a table
- Two screen designs: classic with a category bar, or category picture cards
- Search dishes and filter by category
- Hold a dish, or tap a ticket line, to change its ingredients and extras
- The Pay button shows the total
- Dish cards are sized for touch screens

### Live alerts and queue
- Incoming orders, staff calls and bill requests
- Filter buttons with a count on each
- New-order pop-up and sound
- Sound on or off for each type, saved per device
- Accept an order, or refuse one dish (it is also marked unavailable)
- Accept or refuse waiter orders
- Mark a call as attended
- Mark an order as served

### Floor overview
- See every table: free, dining, bill due or staff call
- Filter by status, with counts
- Active tables counter
- Open a table and add dishes yourself (open tab, pay later)
- View the cart and the full bill
- Move a table's tab to a free table
- Merge a table into one that is eating
- Clear a table: cancels unpaid orders, empties the cart, frees the table
- Warning shown if the guest has not confirmed a changed order

### Taking payment
- Settle a table's whole bill
- Split the bill by dish; the rest stays open on the table
- Enter the cash amount
- See and change the guest's chosen payment type; the change is logged with who and when
- Leave the service charge off a bill
- Print a receipt or a chit
- Receipt prints automatically if the admin turned this on
- Cash drawer opens after cash sales

### Refunds
- Refund a whole sale, with a written reason
- Refund one dish or part of a quantity
- Refunded sales stay in the log, marked Refunded
- Refunded money stops counting in sales and the drawer
- Only the cashier who took the sale can refund it, while their shift is open

### Shifts and cash
- Open a shift with opening cash
- Record expenses and cash withdrawals
- Pick a category and who was paid
- Edit a cash-out from your open shift; the original stays visible
- See shift sales, receipt count and pending balance
- Close the shift step by step: expected cash, counted cash, difference
- A shift cannot close while tables have unpaid orders

### Log and dishes
- See your own transactions, filtered by table or takeout
- Export to CSV or PDF
- Reprint a receipt
- Print a sales report
- Turn dishes on or off, one by one or a whole category
- Search dishes and filter by active or inactive

## Waiters

### Tawla Waiter app (Android, cafe Wi-Fi, no internet needed)
- Finds the till on Wi-Fi automatically, or type its address
- The cashier taps Allow or Deny for each new phone
- Cashier can see phones with last-seen time, and remove them
- See tables: free, dining, bill, or number waiting
- Search dishes, filter by category, build and review an order
- Send to the cashier, who must accept it
- "My orders" shows Waiting, Accepted or Refused
- Alerts for food ready, guest calls and bill requests
- Alerts keep working in the background, with notifications and vibration
- Sound on or off
- Reconnects by itself
- Orders pause if an online till loses internet
- Can clear a table once everything is paid

### Waiter sign-in on the staff site
- A staff member marked "Uses tablet/phone" signs in with a PIN
- Sees only the floor and its tables, never money pages

## Admin (web or Windows)

### Signing in
- Email and password; PIN only on an offline till
- First admin account needs a setup code from the provider
- Forgot password by email; offline PIN reset through the setup
- Remember my email and Keep me signed in options
- Change your password
- Wrong passwords lock the sign-in for a while
- Signs out after 10 minutes without use

### Dashboard
- Today, this month, or a chosen range
- Sales, expenses and net cards
- Sales vs expenses chart
- Recent sales, expenses and refunds

### Menu
- Create, rename, reorder, hide and delete categories
- Category pictures
- Add, edit and delete dishes with Arabic and English names and a price
- Dish photo up to 10 MB by click or drag; it is shrunk automatically
- Mark a dish as featured
- Add ingredients and extras, with a price and an "in by default" option

### Stock
- Set how many of a dish are left, or "No limit"
- Each sale lowers the number; at 0 the dish is sold out

### Discounts
- Percent off a dish, a category, or everything
- Optional promo label
- Activate immediately
- See and remove active promos

### Tables and QR
- Add and delete tables; past sales are kept
- A table with an open order cannot be deleted
- Search tables
- Print a stand card as PDF, or save the QR image
- Replace one QR code or all of them; old printed codes stop working

### Sales log
- Filter by date, cashier, table, payment type, shift and status
- Search by table, cashier or transaction
- Load more, with totals
- Export to CSV or PDF
- Reprint receipts

### Sales report
- Today, a month, or from-to dates
- Sales by payment type, expenses by type and employee, and net
- Refunds listed
- Best and slow sellers
- Prints on the cashier printer, or opens a print preview

### Wages and expenses
- Filter by date, type and employee
- Totals come from the server
- Export to CSV or PDF

### Settings: whole cafe
- Cafe name and logo
- Colours for header, sidebar, background and buttons, with reset
- Language
- Staff: add or remove, with job (cashier, chef, server, cleaner) and PIN
- Payment types in both languages: add, disable or delete; old sales keep the name
- Expense categories: add or delete; old rows keep the name
- Service charge percent
- Kitchens, each making chosen categories
- Auto-print receipts
- Takeout screen design
- Guest menu design
- Guest location check: point, "use my location", radius of 30 to 500 m
- Pause guest ordering when no cashier is online
- Receipt editor: logo, name, header, footer and which lines show, with live previews
- Send feedback to the provider: problem, idea, question or other, with a daily limit

### Settings: this till only
- Pick the kitchen printer and cashier printer
- Paper width per printer
- Test kitchen ticket
- Cash drawer switch and test button
- Alert sounds

## Printing
- Cashier receipt and takeout receipt, in both languages
- Kitchen tickets with no prices
- One ticket per kitchen, and an "Added to the order" ticket for new rounds
- Printing with no dialog on Windows; print dialog on the web
- If printing fails, the sale is still saved and a message says so

## Working without internet

### Online till that loses connection
- Keeps selling quick takeout and recording expenses
- Saves everything on the PC
- Reserves receipt numbers ahead of time
- Uploads when the connection returns
- A cashier enters a PIN to claim offline sales
- Shows how many items wait to upload, and any that failed

### Fully offline till (chosen in setup)
- All data stays in a local database on that PC
- Tables work as open tabs the cashier fills in
- Waiter phones still work over Wi-Fi
- Reports come from the till's own sales
- Admin signs in with a PIN

## Setup and updates (Windows)

### Installer
- Setup password; only the seller can install
- Choose online or offline
- Choose the cafe slot, 1 to 8
- Tick features per cafe
- Update and keep settings, or set up again
- Offline admin PIN reset: once, within 24 hours

### Auto-update
- Till checks for updates and downloads them
- Installs from the sign-in screen
- Before installing: checks all sales reached the server, backs up the till, verifies the download
- Update is blocked if sales are missing or the backup fails
- "What's new" notes after updating
- The provider can set a minimum app version that tills must meet

## Provider tools

### Developer screen (password protected)
- See cafe slots and link a device to one
- Issue a one-time setup code
- Reset admin
- Export, import or delete logs
- Delete all dishes
- See tills and their app versions, and set the minimum version
- Set the guest menu address for QR codes

### Server functions for a vendor dashboard
- List cafes, suspend a slot, database health, visitor counts, feedback inbox, log export
- No screen for these exists in this repo

## Public sales page (tawla.ly and tawla.ly/ar)
- English and Arabic
- Animated hero, how it works, who it is for
- WhatsApp button and live-menu demo button; each hides if not configured
- No link to any staff screen

---

# Part 2: Features in the setup exe

The setup's Features page shows these two groups, and each cafe gets the ones ticked. Items marked "online only" are hidden when the setup is set to Offline.

## Big features
1. Stock (count what is left; sold out at 0)
2. Discounts
3. Tables & live alerts (open a table, add dishes, settle the bill)
4. QR & web ordering (guests order from their phones; needs Tables) (online only)
5. Waiter app (phones send table orders over Wi-Fi; needs Tables)
6. Printers & kitchens (a kitchen ticket for each order)
7. Ingredients & toppings (remove ingredients, add toppings)

## Small features
1. Appearance & theme colours
2. Two languages (English and Arabic)
3. Ordering online (guest location check; needs QR ordering) (online only)
4. Takeout screen (2 designs)
5. Menu design (how guests see the menu; needs QR ordering) (online only)
6. Receipts & printouts
7. Merge & move tables (needs Tables)
8. Cashier dishes on/off
9. Service charge on dine-in bills (needs Tables)
10. Cash drawer (opens after each cash sale)

## Always included (not ticked in setup)
Dashboard, menu catalog, sales and expenses logs, cafe info, cashier and staff access, payment types, admin password, expense categories and feedback.

---

# Part 3: Non-features

## Money
- No online or card payment; the guest picks a method, the cashier takes the money
- No tips
- No tax calculation
- No discount on a whole bill at the till
- No split by amount, only by dish, because each order holds one payment
- No manager approval for refunds
- No currency other than LYD
- No time zone other than Tripoli for reports

## Customers
- No guest accounts
- No loyalty points or coupons
- No reservations
- No delivery
- No receipts by email or WhatsApp
- No customer-facing second screen

## Menu and stock
- No combos
- No recipes or ingredient-level stock; stock counts whole dishes only
- No suppliers or purchasing
- No allergen labels
- No barcode scanning

## Staff
- No clock in or clock out
- No payroll; "Wages" records cash paid out
- Only admin, cashier and waiter access levels; chef and cleaner are job labels

## Kitchen
- No kitchen display screen; kitchens get printed tickets only

## Reports
- No busy-hours report

## Platforms
- No guest app to install; guests use the browser
- The till runs on Windows and the web, not Mac or Linux
- The waiter app is Android only
- The web till does not work offline
- A fully offline till has no QR ordering, location check or menu design
- An online till that loses internet sells takeout only; tables wait
- No languages beyond English and Arabic
- No dark mode

## Removed on purpose
- Guest screens in the Flutter app, moved to the Next.js guest site
- Admin "Customer View" button
- Old-sales archive to Cloudflare R2; sales stay in Supabase
- Automatic database backup from GitHub; the owner backs up from the dashboard

---

# Part 4: Behind the scenes

## Security
- Each cafe sees only its own data (row-level security)
- Guests and tills change data only through checked server functions
- Guest requests go through the guest site's server; guests have no direct table access
- Rate limits on the guest site and in the database
- PIN attempt limits per cashier and per cafe
- Server sets the price, cashier and shift on offline uploads
- Signed tickets for offline admin reset
- Deleting a table, dish or cashier keeps sales history
- CSV exports are protected against formula injection
- Secret scanning (gitleaks), `npm audit` and Dependabot checks

## Speed and reliability
- Live updates through small pings, so screens refresh within seconds
- Fewer database calls: lighter heartbeat, and the staff app loads only the paid orders it shows
- Offline outbox on SQLite
- A fully offline till keeps its data in one SQLite file

## Quality
- Flutter unit and widget tests
- Guest site tests: Vitest for unit, API and UI; Playwright for end to end
- SQL database tests, run in Docker
- Rollback scripts for database migrations
- Checks must pass before a Windows release or a staff site deploy

## Hosting and releases
- Staff app: Flutter, on `staff.tawla.ly`
- Guest site and sales page: Next.js, on `tawla.ly`
- Database: Supabase
- Hosting: Cloudflare Workers
- Pushing `main` deploys live; a `v*` tag releases the Windows installer
