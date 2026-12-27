# Grand Oasis Hotel — Offline LAN Backend Server

PostgreSQL + Node.js/TypeScript REST API and WebSocket real-time hub for multi-terminal hotel operations (3+ Receptionist/Cashier Desktops + Kitchen KDS Tablets) running completely offline over the hotel Local Area Network (LAN).

---

## Key Features
- **Zero-Internet LAN Operation:** Listens on `http://0.0.0.0:3000` (REST API) and `ws://0.0.0.0:3000/ws` (WebSocket broadcast).
- **Concurrency & Anti-Double-Booking:** Uses PostgreSQL connection pooling (`pg`), atomic transactions (`BEGIN ... COMMIT / ROLLBACK`), and row-level locking (`SELECT ... FOR UPDATE`) on room check-ins, reservations, check-outs, order updates, folio adjustments, campaigns, and cash drawer shifts.
- **Instant Multi-Terminal Push Sync:** Broadcasts `room_updated`, `folio_updated`, `kds_order_updated`, `expense_updated`, `campaign_updated`, `audit_updated`, and `bootstrap_synced` over WebSocket to all connected clients.

---

## Prerequisites (Windows Master PC)
1. **PostgreSQL 15+** installed locally (`psql` / pgAdmin).
2. **Node.js 20+** installed locally.

---

## Setup & Startup Instructions (Windows)

### 1. Create the Local PostgreSQL Database
Open PowerShell or SQL Shell (`psql`) on the master reception PC:
```sql
CREATE DATABASE grand_oasis_hotel;
```
*(Optional: if your PostgreSQL `postgres` user password is not `postgres`, update `.env` in step 3.)*

### 2. Install Dependencies & Configure `.env`
```powershell
cd d:\hotel\server
copy .env.example .env
# Edit .env if your PGPASSWORD or PORT differs from defaults
npm install
```
*(If PowerShell execution policy blocks `npm`, run `npm.cmd install`.)*

### 3. Build & Initialize Schema
```powershell
npm run build
npm run db:init
```
The server also runs `ensureLanSchema()` automatically on startup (`AUTO_INIT_DB=true`), applying `../database/schema.sql` and LAN sync extensions idempotently.

### 4. Start the LAN Server
```powershell
npm start
```
You should see:
```text
================================================================
 Grand Oasis Hotel - Offline LAN Server listening
 HTTP REST API : http://0.0.0.0:3000/api
 WebSocket Hub : ws://0.0.0.0:3000/ws
 Health Check  : http://0.0.0.0:3000/health
================================================================
```

### 5. Connect Other Desktops & KDS Tablets over LAN
1. Find the Master PC's local IP address (`ipconfig`, e.g., `192.168.1.100`).
2. Allow **TCP Port 3000** inbound in Windows Defender Firewall on the Master PC (Private/LAN network profile):
   ```powershell
   New-NetFirewallRule -DisplayName "Grand Oasis Hotel LAN Server" -Direction Inbound -Protocol TCP -LocalPort 3000 -Action Allow
   ```
3. On Desktop 2, Desktop 3, and KDS tablets, click the **Sync Status Pill** (`PostgreSQL` / `Offline`) in the app bar and enter `http://192.168.1.100:3000`, then press **Save & Reconnect**.

---

## Health Check & Tests
- Verify server health in browser or PowerShell:
  ```powershell
  Invoke-RestMethod http://localhost:3000/health
  ```
- Run backend unit/transaction tests:
  ```powershell
  npm test
  ```
