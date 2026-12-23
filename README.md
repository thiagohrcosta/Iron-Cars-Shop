![Iron Cars Shop: automotive CRM and marketplace](docs/images/readme-banner.webp)

# 🚗 Iron Cars Shop

**The automotive CRM and marketplace that takes a customer from the first question to the money in the seller's account.**

An AI assistant captures and qualifies the lead, the CRM matches it to the inventory, buyer and seller negotiate in one thread with email alerts, and [Kinko](https://github.com/thiagohrcosta/Kinko-FinancialApp-Monorepo) collects the payment and pays the seller automatically.

[Why Iron Cars Shop](#-why-iron-cars-shop) · [Customer journey](#-the-customer-journey) · [Features](#-features) · [Kinko payments](#-kinko-the-integrated-payment-gateway) · [Plans](#-plans) · [Run it locally](#-running-locally) · [CI/CD](#-continuous-integration)

![The public home page](docs/images/home.webp)

---

## 💡 Why Iron Cars Shop

Dealers usually sell across a chat app, a spreadsheet, an inbox and a bank statement. Iron Cars Shop puts all of it on one record.

| | Separate tools | Iron Cars Shop |
|---|---|---|
| **Leads** | Wait until someone is free to answer | Answered and qualified by AI, 24/7 |
| **Customer data** | Retyped from chat to spreadsheet | Written by the conversation itself |
| **Finding the car** | Someone searches the stock by hand | Inventory scored in one click |
| **Conversation** | Spread across apps and inboxes | One thread per vehicle, with email alerts |
| **Getting paid** | Chase the transfer, calculate the commission | Split and paid out automatically with Kinko |

---

## 🧭 The customer journey

```mermaid
flowchart LR
    A["💬 AI chat<br/>qualifies the visitor"] --> B["👤 Lead<br/>created by the AI"]
    B --> C["🎯 Match<br/>scored against inventory"]
    C --> D["✉️ Email<br/>connects both sides"]
    D --> E["🤝 Negotiation<br/>chat and offers"]
    E --> F["💳 Payment<br/>with Kinko"]
    F --> G["💸 Payout<br/>90% to the seller"]
```

1. **AI chat**: the assistant on the site asks about brand, model, budget and region, one or two short questions at a time.
2. **Lead**: once the visitor gives a name, an email and what they want, and confirms, a structured lead lands in the CRM.
3. **Match**: from the leads board, an operator distributes the lead in one click. Every candidate listing gets a score: a strong match opens the negotiation right away, a weaker one is suggested and waits for approval.
4. **Email**: when the seller writes, the lead gets an email with a private link and can reply **without creating an account**. If they sign up later with the same email, the conversation follows them.
5. **Negotiation**: real-time chat and up to 3 offers per buyer. Accepting one marks the vehicle as sold.
6. **Payment and payout**: the buyer pays with Kinko; the platform keeps 10% and the seller's share is sent as soon as the payment is confirmed.

---

## ✨ Features

### 🤖 AI lead capture
- Conversational assistant on the public pages, built on the OpenAI Responses API with a strict JSON schema, so the answer is always structured data
- Collects name, email, phone and interests (brand, model, year, body style, budget, city, state)
- Creates the lead only after the visitor confirms

### 🎯 Lead matching
- Rule-based score by brand, model, price, location, transmission, color and mileage
- The search widens step by step when nothing fits exactly
- Internal listings API for other AI agents: `GET /api/v1/listings` (token protected)

### 🗂️ CRM
- Leads board by stage: **New → Contacted → Negotiation → Won / Lost**, with totals and revenue potential
- **Seller dashboard**: sales, new leads, conversion, sales funnel, revenue for six months, goals against last month and Kinko payouts
- Search across the seller's own vehicles and conversations

![Seller dashboard](docs/images/dashboard.webp)

### 💬 Negotiation and email
- One real-time thread per vehicle (Turbo Streams), with unread counts
- Email alerts for new messages, at most one every 30 minutes per conversation for account holders, so nobody is flooded
- Offers, acceptance, rejection, payment and payout status side by side with the chat

![Negotiation with the offer accepted, paid with Kinko and paid out](docs/images/negotiation.webp)

### 📈 Analytics
- Revenue, daily sales, average deal, conversion rate and most viewed vehicles, from 30 days to 12 months (`GET /user/analytics`, for subscribers)

---

## 💸 Kinko: the integrated payment gateway

![How a sale is split with Kinko](docs/images/kinko.webp)

Sellers with a Kinko account set in Iron Cars Shop are paid with no manual step, which matters most to dealers who close many deals a day.

```mermaid
sequenceDiagram
    actor B as Buyer
    participant I as Iron Cars Shop
    participant K as Kinko
    actor S as Seller
    S->>I: Accepts the offer ($35,500)
    I->>K: Creates the charge
    K-->>B: Payment code, QR code or checkout
    B->>K: Pays $35,500
    K->>I: Signed webhook: paid
    Note over I: Keeps 10% ($3,550)
    I->>K: Payout of $31,950
    K->>S: $31,950 in the seller's Kinko account
```

- **Set up once**: sellers add their Kinko account number under **Kinko Payouts** (current password required). Buyers can pay with Kinko only once the seller has one.
- **Exactly one payout per sale**: it is created together with the payment's `paid` status and sent by `PayoutTransferJob` with `Idempotency-Key: iron-cars-payout-<id>`, so retries never pay twice.
- **Failures are visible**: timeouts and Kinko 5xx are retried; refusals (`insufficient_funds`, `account_not_found`…) wait for an admin under **Admin → Payouts**, who retries once the cause is fixed.
- **Nothing gets stuck**: `KinkoReconciliationJob` runs every 15 minutes in production, settles payments whose webhook never arrived and resends stalled payouts.
- **Refunds**: one that arrives before the payout cancels it. Kinko payouts can't be reversed, so a refund after the payout comes out of the shop's balance.
- **Trust**: a payment is marked paid only from the signed webhook or from `GET /merchant/payment_requests/:id`, never from the success redirect.

The fee is `Payment::PLATFORM_FEE_PERCENT`. Setup is under [Kinko configuration](#kinko).

---

## 🏷️ Plans

| Plan | Price | For |
|---|---|---|
| **Iron Cars Pro** | $19/month | Stores with up to 5 cars listed |
| **Iron Cars Premium** | $49/month | Stores with more than 5 cars listed |
| **Iron Cars Premium AI** | $69/month | Everything in Premium + AI insights |

Plans are billed monthly through Stripe and shown publicly at `GET /crm`. They live in `Subscription::PLANS`.

---

## ⚙️ Tech stack

| | |
|---|---|
| **Backend** | Ruby 3.3, Rails 8.1, PostgreSQL |
| **Front end** | Hotwire (Turbo and Stimulus), Tailwind CSS 4, importmap, no Node build |
| **Jobs, cache, websockets** | Solid Queue, Solid Cache and Solid Cable |
| **AI** | OpenAI Responses API |
| **Payments** | Kinko (vehicle sales and payouts), Stripe (subscriptions) |
| **Authentication** | Devise |
| **Quality and delivery** | Minitest, RuboCop, Brakeman, GitHub Actions, Docker, Kamal |

---

## 🚀 Running locally

You need Ruby 3.3.14 and PostgreSQL.

```bash
git clone https://github.com/thiagohrcosta/Iron-Cars-Shop.git
cd Iron-Cars-Shop
bundle install
bin/rails db:prepare
bin/dev
```

A new database is seeded with 12,000 users and 250,000 vehicles. For a lighter one, set the size first:

```bash
VEHICLES_COUNT=2000 USERS_COUNT=100 bin/rails db:prepare
```

> `bin/rails db:seed` starts by deleting every brand. Don't run it on a database you want to keep.

In development, emails open at `/letter_opener` instead of being sent.

---

## 🔧 Configuration

Set these in `.env` (loaded by `bin/dev`, not by a bare `bin/rails server`) or in the deployment secrets. Each integration works on its own: without its keys, only that feature is unavailable.

### OpenAI

```bash
OPENAI_API_KEY=sk-...
OPENAI_LEAD_AGENT_MODEL=gpt-5-mini         # optional, this is the default
INTERNAL_AI_API_TOKEN=...                  # protects GET /api/v1/listings
```

### Kinko

```bash
KINKO_API_URL=http://localhost:3000        # Kinko API
KINKO_SECRET_KEY=kinko_sk_test_...         # business account → API & webhooks (test key while developing)
KINKO_WEBHOOK_SECRET=kinko_whsec_...       # signing secret of the webhook endpoint below
```

Webhook endpoint (set it in Kinko under **API & webhooks**): `POST /webhooks/kinko`. Events used: `payment_request.paid`, `.canceled`, `.expired`, `.refunded`, `payout.paid` and `payout.failed`.

Running both apps locally: Kinko runs in Docker, so its webhook URL is `http://host.docker.internal:<port>/webhooks/kinko` (allowed in development). With a test key, open the checkout link and click **Simulate successful payment**.

### Stripe

Create one product per plan, each with a monthly price:

```bash
STRIPE_SECRET_KEY=sk_test_...
STRIPE_WEBHOOK_SECRET=whsec_...
STRIPE_PRODUCT_ID_PRO=prod_...
STRIPE_PRODUCT_ID_PREMIUM=prod_...
STRIPE_PRODUCT_ID_PREMIUM_AI=prod_...
```

Webhook endpoint: `POST /webhooks/stripe`. Events: `checkout.session.completed` and `customer.subscription.created`, `.updated` and `.deleted`.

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
