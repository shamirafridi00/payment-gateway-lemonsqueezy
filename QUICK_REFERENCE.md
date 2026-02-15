# Quick Reference: Lemon Squeezy Integration Tasks

## Checklist for Future Implementations

### Initial Setup (First Time Only)

```bash
# 1. Create Rails app
rails new blog_payment_app --database=postgresql

# 2. Add gems to Gemfile
gem "devise", "~> 5.0"
gem "lemonsqueezy", "~> 1.1"
gem "dotenv-rails", "~> 3.2"

# 3. Bundle and install
bundle install

# 4. Setup Devise
bin/rails generate devise:install
bin/rails generate devise User
bin/rails generate migration AddRoleToUsers role:string
bin/rails generate migration AddSubscriptionFieldsToUsers

# 5. Add subscription fields to migration
class AddSubscriptionFieldsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :subscription_id, :string
    add_column :users, :subscription_status, :string
    add_column :users, :lemon_squeezy_customer_id, :string
  end
end

# 6. Setup database
bin/rails db:create
bin/rails db:migrate

# 7. Create models
bin/rails generate model Post title:string content:text user:references
bin/rails generate model Comment content:text user:references post:references

# 8. Setup initializer
# Create config/initializers/lemonsqueezy.rb
```

### Environment Variables Setup

Create `.env` file with:

```
LEMON_SQUEEZY_API_KEY=sk_live_xxxxx
LEMON_SQUEEZY_STORE_ID=your_store_id
LEMON_SQUEEZY_PRO_VARIANT_ID=pro_variant_id
LEMON_SQUEEZY_ULTRA_VARIANT_ID=ultra_variant_id
LEMON_SQUEEZY_SIGNING_SECRET=whsec_xxxxx
SECRET_KEY_BASE=generated_key
```

**How to get these values**:

1. Log into Lemon Squeezy: https://app.lemonsqueezy.com
2. **API Key**: Settings → API
3. **Store ID**: Settings → Account
4. **Variant IDs**: Products → Click product → Copy variant IDs
5. **Signing Secret**: Settings → Webhooks

### Create Subscriptions Controller

```bash
bin/rails generate controller Subscriptions new create success cancel webhook
```

**Key methods to implement**:

```ruby
class SubscriptionsController < ApplicationController
  before_action :authenticate_user!, except: [:webhook]
  skip_before_action :verify_authenticity_token, only: [:webhook]

  def create
    # Create Lemon Squeezy checkout
  end

  def webhook
    # Handle subscription events
  end

  private

  def verify_webhook_signature(payload, signature)
    # HMAC-SHA256 verification
  end

  def handle_webhook_event(event)
    # Process subscription_created, updated, cancelled
  end
end
```

### Add Routes

Update `config/routes.rb`:

```ruby
resources :subscriptions, only: [:new, :create] do
  collection do
    get :success
    post :cancel
    post :webhook
  end
end
```

### Update User Model

```ruby
class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  has_many :posts, dependent: :destroy
  has_many :comments, dependent: :destroy

  ROLES = %w[free pro ultra].freeze

  def can_create_posts?
    pro? || ultra?
  end

  def can_manage_posts?
    ultra?
  end

  def can_comment?
    ultra?
  end
end
```

### Test Webhook Locally (with ngrok)

```bash
# Install ngrok: https://ngrok.com/download
# Or in terminal:
brew install ngrok  # macOS
choco install ngrok  # Windows
apt-get install ngrok  # Linux (if available)

# Start ngrok
ngrok http 3000

# Copy the public URL (e.g., https://1234-56-78-90-123.ngrok.io)

# In Lemon Squeezy dashboard:
# Settings → Webhooks → Add endpoint
# URL: https://1234-56-78-90-123.ngrok.io/subscriptions/webhook
# Select events: subscription_created, subscription_updated, subscription_cancelled

# Start Rails in another terminal
bin/rails server

# View webhook logs
tail -f log/development.log | grep -i webhook
```

### Verify Webhook Integration

```bash
# Rails console
bin/rails c

# Check user after webhook
user = User.find(123)
user.role          # Should be "pro" or "ultra"
user.subscription_id  # Should have subscription ID
user.subscription_status  # Should be "active"
```

### Deploy to Production

```bash
# 1. Set environment variables on your hosting platform
# Platform examples: Heroku, Railway, Render, Fly.io, Digital Ocean

# 2. For Heroku example:
heroku config:set LEMON_SQUEEZY_API_KEY=sk_live_xxxxx
heroku config:set LEMON_SQUEEZY_SIGNING_SECRET=whsec_xxxxx

# 3. Run migrations
heroku run bin/rails db:migrate

# 4. Update Lemon Squeezy webhook
# Settings → Webhooks → Update endpoint
# URL: https://yourdomain.com/subscriptions/webhook

# 5. Deploy
git push heroku main

# 6. Monitor
heroku logs --tail | grep -i webhook
```

### Monitoring & Debugging

```bash
# Check all environment variables
bin/rails c
ENV.select { |k, _| k.include?("LEMON") }

# View webhook logs
tail -f log/development.log

# Search for specific events
grep "subscription_created" log/development.log

# Check user roles
bin/rails c
User.all.map { |u| [u.email, u.role, u.subscription_status] }

# Manual webhook test (Rails console)
payload = {...}  # Your webhook payload
signature = "..."  # Header signature
# Call webhook handler directly for testing
```

### Troubleshooting Commands

```bash
# Reset webhook signature secret
# 1. Go to Lemon Squeezy: Settings → Webhooks
# 2. Copy the signing secret
# 3. Update .env: LEMON_SQUEEZY_SIGNING_SECRET=new_secret
# 4. Restart Rails

# Test Lemon Squeezy API connection
bin/rails c
require 'lemonsqueezy'
LemonSqueezy.configure { |config| config.api_key = ENV["LEMON_SQUEEZY_API_KEY"] }
LemonSqueezy::Store.retrieve  # Should work if API key is valid

# Check if variant IDs are correct
# In Lemon Squeezy, click on a product and view all variants
# The number after "Variant:" is the ID
```

### Example Webhook Payload

```json
{
  "meta": {
    "event_name": "subscription_created",
    "custom_data": null,
    "webhook_id": "webhook_id_here"
  },
  "data": {
    "id": "subscription_id",
    "type": "subscriptions",
    "attributes": {
      "store_id": 12345,
      "customer_id": 67890,
      "order_id": null,
      "product_id": 111,
      "variant_id": 67890,
      "user_id": "123",
      "status": "active",
      "trial_ends_at": null,
      "billing_anchor": 15,
      "urls": {
        "update_payment_method": "https://...",
        "customer_portal": "https://..."
      },
      "renews_at": "2026-03-15T12:14:34.000000Z",
      "ends_at": null,
      "created_at": "2026-02-15T12:14:34.000000Z",
      "updated_at": "2026-02-15T12:14:34.000000Z"
    }
  }
}
```

### Common Regex Patterns for Logs

```bash
# Find all webhook events
grep -E "subscription_(created|updated|cancelled)" log/development.log

# Find errors
grep ERROR log/development.log

# Find signature verification failures
grep "Invalid signature" log/development.log

# Find specific user
grep "User ID: 123" log/development.log

# Find timing info
grep -E "Webhook|took" log/development.log
```

### Security Checklist Before Production

- [ ] HTTPS enabled in production
- [ ] SECRET_KEY_BASE is unique and strong
- [ ] Signing secret matches Lemon Squeezy
- [ ] API key is in environment variables (not hardcoded)
- [ ] skip_before_action used only for webhook
- [ ] Webhook signature verified before processing
- [ ] User input validated in checkout
- [ ] Rate limiting on webhook endpoint (optional but recommended)
- [ ] Database backups automated
- [ ] Logs monitored for errors

### Rate Limiting Webhooks (Optional)

```ruby
# Add to SubscriptionsController
class SubscriptionsController < ApplicationController
  before_action :authenticate_user!, except: [:webhook]
  before_action :rate_limit_webhook, only: [:webhook]
  skip_before_action :verify_authenticity_token, only: [:webhook]

  private

  def rate_limit_webhook
    # Simple rate limiting by signature/webhook_id
    cache_key = "webhook:#{request.headers['X-Signature']}"
    if Rails.cache.read(cache_key)
      render json: { error: "Too many requests" }, status: 429
      return
    end
    Rails.cache.write(cache_key, true, expires_in: 1.minute)
  end
end
```

---

## Future Reference Template

When implementing Lemon Squeezy in a new project:

1. **Copy key files** from this project:
   - `app/controllers/subscriptions_controller.rb`
   - `config/initializers/lemonsqueezy.rb`
   - `app/models/user.rb` (role methods)

2. **Create these migrations**:
   - Add role to users
   - Add subscription fields to users

3. **Add Devise authentication**

4. **Add payment routes**

5. **Create pricing page with plan selection**

6. **Implement webhook handler** (most critical part)

7. **Test locally with ngrok first**

8. **Deploy with real credentials**

9. **Monitor webhook logs**

That's it! Follow this checklist to avoid common mistakes.
