# Deployment Guide: Lemon Squeezy Integration

This guide provides step-by-step instructions for deploying the blog payment app to production with Lemon Squeezy.

---

## Table of Contents

1. [Pre-Deployment Checklist](#pre-deployment-checklist)
2. [Deployment Options](#deployment-options)
3. [Production Configuration](#production-configuration)
4. [Database Migration](#database-migration)
5. [Lemon Squeezy Production Setup](#lemon-squeezy-production-setup)
6. [Verification & Testing](#verification--testing)
7. [Monitoring & Logs](#monitoring--logs)
8. [Rollback Procedures](#rollback-procedures)

---

## Pre-Deployment Checklist

### Code & Configuration

- [ ] All code committed to git
- [ ] No hardcoded secrets or API keys in code
- [ ] `.env` file in `.gitignore` (not committed)
- [ ] `config/environments/production.rb` reviewed
- [ ] Asset precompilation tested locally
- [ ] Database migrations tested locally
- [ ] All tests passing locally

### Security

- [ ] HTTPS/SSL enabled
- [ ] `force_ssl` enabled in production config
- [ ] SECRET_KEY_BASE generated uniquely
- [ ] CSRF protection enabled
- [ ] Devise security settings reviewed
- [ ] Webhook signature verification enabled
- [ ] API keys in environment variables only

### Environment Setup

- [ ] Production database created
- [ ] All environment variables documented
- [ ] Backup strategy in place
- [ ] Monitoring/alerting configured

---

## Deployment Options

### Option 1: Heroku (Simplest)

**Advantages**:

- One-command deployment
- Automatic SSL
- Built-in PostgreSQL
- Easy environment variable management

**Steps**:

```bash
# 1. Create Heroku app
heroku create your-app-name

# 2. Set environment variables
heroku config:set RAILS_ENV=production
heroku config:set SECRET_KEY_BASE=$(rails secret)
heroku config:set LEMON_SQUEEZY_API_KEY=sk_live_xxxxx
heroku config:set LEMON_SQUEEZY_STORE_ID=12345
heroku config:set LEMON_SQUEEZY_PRO_VARIANT_ID=67890
heroku config:set LEMON_SQUEEZY_ULTRA_VARIANT_ID=67891
heroku config:set LEMON_SQUEEZY_SIGNING_SECRET=whsec_xxxxx

# 3. Create database
heroku addons:create heroku-postgresql:standard-0

# 4. Deploy
git push heroku main

# 5. Run migrations
heroku run bin/rails db:migrate

# 6. View logs
heroku logs --tail
```

**Verify**:

```bash
# Check environment variables
heroku config

# Check app is running
heroku ps

# Open in browser
heroku open
```

### Option 2: Railway

**Advantages**:

- Modern platform
- Generous free tier
- GitHub integration
- Easy scaling

**Steps**:

```bash
# 1. Connect GitHub repo to Railway

# 2. Set environment variables in Railway dashboard:
# RAILS_ENV=production
# SECRET_KEY_BASE=generated_key
# DATABASE_URL=auto-generated
# LEMON_SQUEEZY_API_KEY=sk_live_xxxxx
# etc.

# 3. Railway auto-deploys on push to main

# 4. Monitor in Railway dashboard
```

### Option 3: Digital Ocean App Platform

**Advantages**:

- Affordable pricing
- Good performance
- Transparent pricing

**Steps**:

```bash
# 1. Connect GitHub repo through DigitalOcean dashboard

# 2. Configure app:
# - Build: bin/rails db:migrate && bin/rails assets:precompile
# - Run: bundle exec puma -t 5:5 -p ${PORT:-3000} -e production

# 3. Add PostgreSQL database

# 4. Set environment variables in dashboard

# 5. Deploy automatically on push
```

### Option 4: VPS (AWS EC2, Linode, etc.)

**Advantages**:

- Full control
- Can scale to any size
- Cost-effective for high traffic

**Steps**:

```bash
# 1. Provision server with:
sudo apt-get update
sudo apt-get install ruby-full postgresql nginx

# 2. Clone repository
git clone your-repo.git
cd repo

# 3. Install dependencies
bundle install --production --without development test

# 4. Set environment variables
export LEMON_SQUEEZY_API_KEY=sk_live_xxxxx
# ... etc

# 5. Precompile assets
RAILS_ENV=production bin/rails assets:precompile

# 6. Run migrations
RAILS_ENV=production bin/rails db:migrate

# 7. Configure systemd service
# Create /etc/systemd/system/rails.service

# 8. Start service
sudo systemctl start rails
sudo systemctl enable rails

# 9. Configure Nginx as reverse proxy
# Create /etc/nginx/sites-available/default
```

---

## Production Configuration

### Environment Variables

Create production environment configuration:

```bash
# Via Heroku
heroku config:set KEY=value

# Or in .env.production (if using dotenv)
RAILS_ENV=production
SECRET_KEY_BASE=your-secret-key-here
DATABASE_URL=postgresql://user:pass@host/dbname
LEMON_SQUEEZY_API_KEY=sk_live_xxxxx
LEMON_SQUEEZY_STORE_ID=your_store_id
LEMON_SQUEEZY_PRO_VARIANT_ID=pro_variant_id
LEMON_SQUEEZY_ULTRA_VARIANT_ID=ultra_variant_id
LEMON_SQUEEZY_SIGNING_SECRET=whsec_xxxxx
RAILS_LOG_LEVEL=info
```

### Rails Production Config

Update `config/environments/production.rb`:

```ruby
Rails.application.configure do
  # Enable caching
  config.action_controller.perform_caching = true

  # Force HTTPS
  config.force_ssl = true

  # Secure cookies
  config.secure_cookies_secure = true
  config.secure_cookies_http_only = true
  config.secure_cookies_same_site = :strict

  # Email configuration
  config.action_mailer.default_url_options = {
    host: 'yourdomain.com',
    protocol: 'https'
  }

  # Cache store (use Redis in production)
  config.cache_store = :redis_cache_store, {
    url: ENV.fetch("REDIS_URL", "redis://localhost:6379/1")
  }

  # Logging
  config.log_tags = [:request_id]
  config.logger = ActiveSupport::TaggedLogging.logger(STDOUT)
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", :info)
end
```

### Puma Web Server Config

Update `config/puma.rb` for production:

```ruby
workers Integer(ENV['WEB_CONCURRENCY'] || 2)
threads_count = Integer(ENV['RAILS_MAX_THREADS'] || 5)
threads threads_count, threads_count

preload_app!

rackup      DefaultRackup
port        ENV.fetch("PORT") { 3000 }
environment ENV.fetch("RAILS_ENV") { "development" }

on_worker_boot do
  ActiveRecord::Base.establish_connection
end
```

---

## Database Migration

### Backup Before Migration

```bash
# Heroku
heroku pg:backups:capture

# AWS RDS
# Use AWS console to create snapshot

# Manual backup
pg_dump dbname > backup.sql
```

### Run Migrations

```bash
# Heroku
heroku run bin/rails db:migrate

# VPS
RAILS_ENV=production bin/rails db:migrate

# Check status
bin/rails db:migrate:status
```

### Seed Data (if needed)

```bash
# Add initial plans if needed
heroku run bin/rails db:seed

# Or manually in Rails console
heroku run bin/rails c

# In Rails console
Plan.create(name: "Pro", price: 9.00, variant_id: 67890)
Plan.create(name: "Ultra", price: 19.00, variant_id: 67891)
```

---

## Lemon Squeezy Production Setup

### 1. Create Live Products

In Lemon Squeezy dashboard:

1. **Go to Products**
2. **Create Product**: "Pro Plan"
   - Price: $9.00/month
   - Billing interval: Monthly
   - Copy variant ID → `LEMON_SQUEEZY_PRO_VARIANT_ID`

3. **Create Product**: "Ultra Plan"
   - Price: $19.00/month
   - Billing interval: Monthly
   - Copy variant ID → `LEMON_SQUEEZY_ULTRA_VARIANT_ID`

### 2. Get Live API Key

1. **Settings** → **API**
2. **Create API Key** or use existing live key
3. Copy key (starts with `sk_live_`) → `LEMON_SQUEEZY_API_KEY`

### 3. Configure Webhook

1. **Settings** → **Webhooks**
2. **Create Endpoint**:
   - URL: `https://yourdomain.com/subscriptions/webhook`
   - Select Events:
     - `subscription_created`
     - `subscription_updated`
     - `subscription_cancelled`
     - `subscription_expired`
3. Copy Signing Secret → `LEMON_SQUEEZY_SIGNING_SECRET`

### 4. Update Environment Variables

```bash
# Heroku example
heroku config:set LEMON_SQUEEZY_API_KEY=sk_live_xxxxx
heroku config:set LEMON_SQUEEZY_PRO_VARIANT_ID=live_pro_id
heroku config:set LEMON_SQUEEZY_ULTRA_VARIANT_ID=live_ultra_id
heroku config:set LEMON_SQUEEZY_SIGNING_SECRET=whsec_live_xxxxx

# Verify
heroku config | grep LEMON
```

---

## Verification & Testing

### 1. Health Check

```bash
# Check if app is running
curl https://yourdomain.com/up
# Should return 200 OK

# Check logs
heroku logs --tail
# Look for "Puma is running"
```

### 2. Create Test User

```bash
# Via Rails console
heroku run bin/rails c

user = User.create(
  email: "test@example.com",
  password: "TestPassword123",
  role: "free"
)
# Should create user with role "free"
```

### 3. Test Checkout Flow

1. Open https://yourdomain.com
2. Sign up with test email
3. Go to pricing page
4. Click "Upgrade to Pro"
5. Complete payment with **Lemon Squeezy test card** (if in test mode)
   - Card: 4242 4242 4242 4242
   - Expiry: Any future date
   - CVC: Any 3 digits

### 4. Verify User Upgrade

```bash
heroku run bin/rails c

user = User.find_by(email: "test@example.com")
user.role          # Should be "pro"
user.subscription_id  # Should have value
user.subscription_status  # Should be "active"
```

### 5. Webhook Verification

Check logs for webhook processing:

```bash
heroku logs --tail | grep -i webhook
```

Should see:

```
WEBHOOK ENDPOINT CALLED AT ...
Webhook received - Signature: ...
Parsed event: {...}
Processing subscription_created for user ...
User updated: role=pro, subscription_id=sub_...
```

### 6. Create Test Post (Pro User)

1. Logged in as upgraded user
2. Go to `/posts/new`
3. Create a post
4. Verify it appears in posts list

---

## Monitoring & Logs

### Heroku Logs

```bash
# View last 100 lines
heroku logs -n 100

# Stream live logs
heroku logs --tail

# Filter by component
heroku logs --dyno=web
heroku logs --dyno=worker

# Search for errors
heroku logs | grep ERROR
heroku logs | grep Webhook
```

### Sentry Error Tracking (Optional)

Add to Gemfile:

```ruby
gem "sentry-rails"
gem "sentry-sidekiq"  # If using Sidekiq
```

Configure:

```ruby
# config/initializers/sentry.rb
Sentry.init do |config|
  config.dsn = ENV["SENTRY_DSN"]
  config.environment = Rails.env
  config.traces_sample_rate = 0.1
end
```

### Application Performance Monitoring (Optional)

- **New Relic**: https://newrelic.com
- **DataDog**: https://datadoghq.com
- **Scout**: https://scoutapm.com

### Key Metrics to Monitor

1. **Webhook Processing**:
   - Webhook response time
   - Webhook error rate
   - Failed webhooks (check Lemon Squeezy dashboard)

2. **Payment Flow**:
   - Checkout creation success rate
   - Time to redirect to Lemon Squeezy
   - User role updates

3. **Application**:
   - Response time
   - Error rate
   - Database connection pool
   - Disk space

---

## Rollback Procedures

### Quick Rollback (Last Deployment)

```bash
# Heroku
heroku releases:rollback

# Check current version
heroku releases

# View full rollback
heroku releases --json
```

### Rollback to Specific Version

```bash
# List releases
heroku releases

# Rollback to specific version
heroku releases:rollback v42

# Verify
heroku logs --tail
```

### Database Rollback (If Migration Failed)

```bash
# If migration can't be reversed, restore from backup
heroku pg:backups:restore b001 DATABASE_URL

# Verify
heroku run bin/rails db:migrate:status
```

---

## Post-Deployment Tasks

### 1. Update Lemon Squeezy Webhook URL

If changing domains:

1. Update webhook URL in Lemon Squeezy dashboard
2. Use test button to verify
3. Monitor logs for successful webhooks

### 2. SSL Certificate

- **Heroku**: Automatic (https://yourdomain.com)
- **Railway**: Automatic
- **VPS**: Use Let's Encrypt
  ```bash
  sudo apt-get install certbot python3-certbot-nginx
  sudo certbot certonly --nginx -d yourdomain.com
  sudo systemctl restart nginx
  ```

### 3. Backup Automation

- **Heroku**: Automatic (you can manually backup)

  ```bash
  heroku pg:backups:schedule --at "02:00 UTC"
  ```

- **VPS**: Set up cron job
  ```bash
  0 2 * * * pg_dump mydb > /backup/db_$(date +\%Y\%m\%d).sql
  ```

### 4. Monitoring & Alerts

Set up alerts for:

- Server down (HTTP 5xx errors)
- Webhook failures
- Database connection errors
- Payment processing errors

---

## Troubleshooting Deployment

### App Won't Start

```bash
# Check logs
heroku logs --tail

# Common issues:
# - Missing environment variable: check heroku config
# - Database not migrated: heroku run bin/rails db:migrate
# - Assets not precompiled: should be automatic

# Restart app
heroku restart
```

### Webhook Not Receiving

1. Check webhook URL in Lemon Squeezy dashboard
   - Must be HTTPS
   - No trailing slash
   - Correct domain

2. Test webhook:
   - Go to Lemon Squeezy → Settings → Webhooks
   - Click endpoint
   - Click "Send test event"
   - Check logs: `heroku logs --tail | grep webhook`

3. Verify signing secret:
   ```bash
   heroku config | grep LEMON_SQUEEZY_SIGNING_SECRET
   # Must match Lemon Squeezy dashboard
   ```

### User Role Not Updating After Payment

1. Check webhook is being received: `heroku logs | grep webhook`
2. Check signature verification:
   ```bash
   heroku logs | grep "signature"
   ```
3. Manually verify user:
   ```bash
   heroku run bin/rails c
   user = User.find(1)
   user.role
   ```

### Database Connection Issues

```bash
# Check DATABASE_URL
heroku config:get DATABASE_URL

# Reset connections
heroku restart

# Check database size
heroku pg:info

# Upgrade if needed
heroku addons:upgrade heroku-postgresql:standard-1
```

---

## Production Checklist (Final)

Before going live:

- [ ] All environment variables set
- [ ] Database migrated and verified
- [ ] Webhook URL configured in Lemon Squeezy
- [ ] Test payment completed successfully
- [ ] User role updated after webhook
- [ ] HTTPS enabled
- [ ] Logs monitored
- [ ] Backup strategy confirmed
- [ ] Monitoring/alerts configured
- [ ] Team trained on deployment process
- [ ] Rollback procedure documented
- [ ] Contact info for support issues

---

## Support & Resources

- **Heroku Docs**: https://devcenter.heroku.com/articles/getting-started-with-rails8
- **Lemon Squeezy Docs**: https://docs.lemonsqueezy.com
- **Rails Deployment**: https://guides.rubyonrails.org/v8.1.x/

Good luck with your deployment! 🚀
