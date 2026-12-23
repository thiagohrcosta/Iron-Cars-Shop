![Iron Cars Shop: automotive CRM and marketplace](docs/images/readme-banner.webp)

# 🚗 Iron Cars Shop

A full-featured vehicle marketplace platform with **AI-driven lead generation**, **automatic offer matching**, **an integrated negotiation CRM**, and a **paid analytics dashboard (Stripe subscriptions)**.

> Buying and selling a car should feel easy, clear, and secure.

![Iron Cars Shop](https://github.com/user-attachments/assets/af48828e-e076-4811-abf3-7afb28720632)

---

## 📌 About the project

Iron Cars Shop connects car buyers and sellers by automating the slowest parts of a traditional marketplace: **lead qualification**, **matching against the right inventory**, and **negotiation**.

The flow was designed to reduce friction at every step:

1. **AI chatbot capture** — A conversational assistant on the landing page asks questions to identify the vehicle the visitor is looking for (make, model, budget, location, etc.) and collects their contact information.
2. **Automatic lead creation** — Using the collected data, the system generates a structured lead that enters the queue in the **admin panel**.
3. **AI-powered distribution** — From the admin panel, an operator can trigger automatic distribution: the AI scans the vehicle database and looks for the **best matching offer** for that lead's profile.
4. **Match & notification** — Once a match is found, the buyer receives a **match email**, and the buyer and seller are connected directly within the platform.
5. **CRM negotiation** — Inside the user area, buyer and seller can chat, adjust terms, and the buyer can submit **bids (offers)** until a deal is closed.

---

## ✨ Key features

### 🤖 AI-powered lead funnel
- Conversational chatbot for lead qualification on the landing page
- Structured intent extraction (make, model, price range, etc.)
- Automatic lead creation from the conversation

### 🗂️ Admin Panel (Leads CRM)
- Real-time metrics dashboard: total leads, new leads today, open negotiations, revenue potential
- Visual Kanban pipeline by status: **New → Contacted → Negotiation → Won / Lost**
- AI-assisted lead distribution, searching for the best matching offer in the inventory
- Filters by status, sales agent, and date range

### 🔄 Automatic matching
- Recommendation engine that cross-references lead criteria against available vehicles in the database
- Automatic email notification to the buyer when a match is found

### 💬 Negotiation CRM (user area)
- Conversations organized by vehicle/negotiation
- Offer history (sent, rejected, and accepted offers)
- Negotiation status (e.g., accepted, vehicle reserved for N days)

### 💳 Analytics + Subscription (Stripe)
Paid analytics area for sellers, with recurring plans:

| Plan | Price | Benefits |
|---|---|---|
| **Iron Cars Pro** | $19/month | Up to 5 listed cars |
| **Iron Cars Premium** | $49/month | More than 5 listed cars |
| **Iron Cars Premium AI** | $69/month | Everything in Premium + AI insights |

- Public CRM and pricing page: `GET /crm`
- Route: `GET /user/analytics`
- Users with an active subscription can access the dashboard; without one, they see the paywall with plan options.

---

## 🖼️ Screenshots

**Landing page with lead-qualification chatbot**
> AI assistant identifies the desired vehicle and collects the visitor's contact information.
<img width="1917" height="900" alt="Captura de tela 2026-07-20 104811" src="https://github.com/user-attachments/assets/e193ba91-301b-4c16-bd42-2a4afd0111ae" />

**Leads Management (Admin)**
> Kanban pipeline with leads across New, Contacted, Negotiation, Won, and Lost, plus revenue potential metrics.
<img width="1917" height="940" alt="Captura de tela 2026-07-20 105228" src="https://github.com/user-attachments/assets/35c5571a-410b-4a0a-be20-01716f441104" />

**Negotiations (user area)**
> Negotiation chat between buyer and seller, with offer history and transaction status.
<img width="1917" height="955" alt="image" src="https://github.com/user-attachments/assets/017b264e-3793-413a-b80d-efa9c39c96da" />

---

## 🏎️ Performance & architecture

The system was designed to handle high data volume and request throughput with fast, lean queries:

- **Eager loading** (`includes(:vehicle_listing)`) to avoid **N+1** issues when loading analytics data
- **In-memory aggregation** from preloaded collections, avoiding multiple database round-trips to build the dashboard cards
- Backend queries optimized for high-traffic scenarios

---

## ⚙️ Tech stack

> Adjust this section to match the project's actual technologies.

- **Backend:** Ruby on Rails
- **Database:** PostgreSQL (or the DBMS in use)
- **Payments:** Stripe (recurring subscriptions)
- **AI:** chatbot engine + lead-matching engine

---

## 🔧 Configuration

### Environment variables (Stripe)

Add these values to your `.env`/deployment secrets:

```bash
STRIPE_SECRET_KEY=sk_live_or_test_xxx
STRIPE_WEBHOOK_SECRET=whsec_xxx
```

### Kinko payments (buyers pay for cars)

Once a seller accepts an offer, the buyer pays the agreed price with [Kinko](https://github.com/thiagohrcosta/Kinko-FinancialApp-Monorepo): a payment code, a QR code or Kinko's hosted checkout. The money goes to Iron Cars Shop's **Kinko business account**, which keeps a 10% platform fee (`Payment::PLATFORM_FEE_PERCENT`) and **pays the rest out to the seller's Kinko account right away** (`POST /api/v1/merchant/payouts`).

- Sellers add their Kinko account number under **Settings** (current password required). Buyers can pay with Kinko only once the seller has one.
- The payout is created together with the payment's `paid` status (one per payment) and sent by `PayoutTransferJob` with `Idempotency-Key: iron-cars-payout-<id>`: retries never pay twice. Timeouts and Kinko 5xx are retried; refusals (`insufficient_funds`, `account_not_found`…) wait for an admin under **Admin → Payouts**, who retries once the cause is fixed.
- A refund that arrives before the payout cancels it. Kinko payouts can't be reversed, so a refund after the payout comes out of the shop's balance.
- `KinkoReconciliationJob` runs every 15 minutes (`config/recurring.yml`): it settles payments whose webhook never arrived and resends stalled payouts.

```bash
KINKO_API_URL=http://localhost:3000        # Kinko API
KINKO_SECRET_KEY=kinko_sk_test_...         # business account → API & webhooks (test key while developing)
KINKO_WEBHOOK_SECRET=kinko_whsec_...       # signing secret of the webhook endpoint below
```

Webhook endpoint (set it in Kinko under **API & webhooks**): `POST /webhooks/kinko`. Events used: `payment_request.paid`, `.canceled`, `.expired`, `.refunded`, `payout.paid` and `payout.failed`. A payment is marked paid only from the signed webhook or from `GET /merchant/payment_requests/:id`, never from the success redirect.

Running both apps locally: Kinko runs in Docker, so its webhook URL is `http://host.docker.internal:<port>/webhooks/kinko` (allowed in development). With a test key, open the checkout link and click **Simulate successful payment**.

### Stripe products/prices

Create 3 monthly recurring prices in Stripe with the following **lookup keys**:

- `iron_cars_pro_monthly`
- `iron_cars_premium_monthly`
- `iron_cars_premium_ai_monthly`

### Webhook

Set up the Stripe webhook endpoint:

- `POST /webhooks/stripe`

Recommended events:
- `checkout.session.completed`
- `customer.subscription.created`
- `customer.subscription.updated`
- `customer.subscription.deleted`

### Database

Run the migrations:

```bash
bin/rails db:migrate
```

This creates the `subscriptions` table and adds Stripe customer support to the `users` table.

---

## 🚀 Running locally

```bash
# clone the repository
git clone <repository-url>
cd iron-cars-shop

# install dependencies
bundle install

# set up the database
bin/rails db:setup

# run the migrations
bin/rails db:migrate

# start the server
bin/rails server
```

---

## ✅ Continuous integration

Every pull request and every push to `main` runs [`.github/workflows/ci.yml`](.github/workflows/ci.yml).
Run the same gates locally before pushing:

```bash
bin/ci
```

| Job | What it checks |
|---|---|
| Lint Ruby | RuboCop (rails-omakase) and `zeitwerk:check`, so production eager loading cannot break |
| Lint workflows and Dockerfile | actionlint on the workflows, hadolint on the `Dockerfile` |
| Scan Ruby | Brakeman (fails on any warning) and bundler-audit for gems with known CVEs |
| Scan JavaScript | `bin/importmap audit` |
| Scan for leaked secrets | Gitleaks over the whole git history (false positives go in `.gitleaksignore`, with the reason) |
| Review new dependencies | Blocks pull requests that add a vulnerable dependency or a GPL/AGPL license |
| Check migrations | `db/schema.rb` matches the migrations, and the migrations a pull request adds roll back cleanly |
| Unit and integration tests | `bin/rails test`, with a SimpleCov coverage report in the job summary and artifacts |
| System tests | `bin/rails test:system` in headless Chrome, with screenshots of failures |
| Build and scan the Docker image | Builds the production image, boots it against PostgreSQL until `/up` answers, then Trivy fails on fixable HIGH/CRITICAL vulnerabilities |
| CI passed | Passes only when every job above passed: the one check to require in branch protection |

Two more workflows feed the repository's **Security** tab: [CodeQL](.github/workflows/codeql.yml)
(Ruby, JavaScript and the workflows themselves, on every pull request and weekly) and
[OpenSSF Scorecard](.github/workflows/scorecard.yml). Dependabot opens grouped update pull requests
every Monday for gems, GitHub Actions and the Docker base image. Every third-party action is pinned
to a commit SHA, and Dependabot keeps the pins current.

## 🚢 Continuous delivery

When CI passes on `main`, [`.github/workflows/cd.yml`](.github/workflows/cd.yml) builds the image
from that exact commit and pushes it to `ghcr.io/thiagohrcosta/iron_cars_shop`, tagged with the
commit SHA and `latest`, with an SBOM and a signed build provenance attestation.

Deploying with Kamal stays off until you configure it. In **Settings → Environments**, create a
`production` environment (add required reviewers if every deploy should wait for approval), then set:

| Kind | Name | Value |
|---|---|---|
| Variable | `KAMAL_DEPLOY_ENABLED` | `true` |
| Variable | `KAMAL_WEB_HOST` | The server's IP or hostname |
| Variable | `KAMAL_PROXY_HOST` | The public domain, e.g. `ironcars.example.com` |
| Secret | `KAMAL_SSH_PRIVATE_KEY` | A private key whose public half is in the server's `authorized_keys` |
| Secret | `RAILS_MASTER_KEY` | The contents of `config/master.key` |

The deploy job then runs `bin/kamal deploy --skip-push --version <sha>`: production runs the very
image CI verified, never a rebuild. To roll back, run `bin/kamal rollback <previous-sha>`.
