# Blog Payment App - Lemon Squeezy Integration Implementation Guide

## Table of Contents

1. [Project Overview](#project-overview)
2. [Architecture](#architecture)
3. [Setup & Installation](#setup--installation)
4. [Environment Configuration](#environment-configuration)
5. [Lemon Squeezy Integration](#lemon-squeezy-integration)
6. [Database Schema](#database-schema)
7. [Payment Flow](#payment-flow)
8. [Role-Based Access Control](#role-based-access-control)
9. [Webhook Handling](#webhook-handling)
10. [Testing & Validation](#testing--validation)
11. [Deployment to Production](#deployment-to-production)
12. [Troubleshooting](#troubleshooting)
13. [Common Issues & Solutions](#common-issues--solutions)

---

## Project Overview

This is a Ruby on Rails 8.1.2 blog application with subscription-based access control integrated with **Lemon Squeezy** as the payment gateway. The application supports three user tiers:

- **Free**: Basic access to read blog posts
- **Pro**: Create blog posts ($9/month)
- **Ultra**: Full access including editing/deleting posts and commenting ($19/month)

### Key Technologies

- **Framework**: Rails 8.1.2
- **Database**: PostgreSQL
- **Payment Gateway**: Lemon Squeezy API
- **Authentication**: Devise gem
- **Payment Library**: lemonsqueezy gem (~1.1)
- **Asset Pipeline**: Propshaft (Modern Rails asset pipeline)
- **Job Queue**: Solid Queue
- **Cache**: Solid Cache
- **Web Server**: Puma

---

## Architecture

### System Components

```
┌─────────────────────────────────────────────────────────┐
│                   User Browser                           │
└──────────────────────┬──────────────────────────────────┘
                       │
        ┌──────────────┼──────────────┐
        │              │              │
    ┌───▼────┐  ┌──────▼─────┐  ┌───▼──────┐
    │  Auth  │  │   Pricing  │  │  Posts   │
    │ Routes │  │  & Upgrade │  │ Mgmt     │
    └────────┘  └────┬───────┘  └──────────┘
                     │
         ┌───────────┼───────────┐
         │           │           │
    ┌────▼────┐  ┌───▼──────┐  │
    │Subscr.  │  │Lemon     │  │
    │Controller│  │Squeezy   │  │
    └────┬────┘  │Checkout  │  │
         │       └────┬─────┘  │
         └────────────┼────────┘
                      │
         ┌────────────▼────────────┐
         │  Lemon Squeezy API      │
         │  - Create Checkout      │
         │  - Verify Webhooks      │
         └────────────┬────────────┘
                      │
         ┌────────────▼────────────┐
         │  Webhook Handler        │
         │  - subscription_created │
         │  - subscription_updated │
         │  - subscription_expired │
         └────────────┬────────────┘
                      │
         ┌────────────▼────────────┐
         │  User Model             │
         │  - Update role          │
         │  - Store subscription   │
         └─────────────────────────┘
```

---

## Setup & Installation

### Prerequisites

- Ruby 3.x (project uses Rails 8.1.2)
- PostgreSQL 12+
- Bundler
- Lemon Squeezy account with API access

### Initial Setup Steps

#### 1. Clone and Install Dependencies

```bash
cd /home/shamir/rails-p/blog_payment_app
bundle install
```

#### 2. Create and Migrate Database

```bash
bin/rails db:create
bin/rails db:migrate
```

#### 3. Generate Devise Keys (if needed)

```bash
bin/rails generate devise:install
```

#### 4. Setup Environment Variables

Create a `.env` file in the root directory:

```bash
# Database
DATABASE_URL=postgresql://user:password@localhost/blog_payment_app_development

# Lemon Squeezy API Configuration
LEMON_SQUEEZY_API_KEY=your_api_key_here
LEMON_SQUEEZY_STORE_ID=your_store_id
LEMON_SQUEEZY_PRO_VARIANT_ID=your_pro_variant_id
LEMON_SQUEEZY_ULTRA_VARIANT_ID=your_ultra_variant_id
LEMON_SQUEEZY_SIGNING_SECRET=your_signing_secret

# Rails
RAILS_ENV=development
SECRET_KEY_BASE=your_secret_key_base
```

#### 5. Start the Application

```bash
bin/rails server -b 0.0.0.0
```

The app will be available at `http://localhost:3000`

---

## Environment Configuration

### Development Environment

The development configuration uses:

- In-memory caching for Solid Cache
- Queue-based job processing with Solid Queue
- PostgreSQL database

Key files:

- `config/environments/development.rb` - Development-specific settings
- `.env` - Local environment variables (never commit to git)

### Important Environment Variables

| Variable                         | Description                                         | Example       |
| -------------------------------- | --------------------------------------------------- | ------------- |
| `LEMON_SQUEEZY_API_KEY`          | Your Lemon Squeezy API key for server-side requests | sk_live_xxxxx |
| `LEMON_SQUEEZY_STORE_ID`         | Store ID from Lemon Squeezy dashboard               | 12345         |
| `LEMON_SQUEEZY_PRO_VARIANT_ID`   | Variant ID for Pro plan                             | 67890         |
| `LEMON_SQUEEZY_ULTRA_VARIANT_ID` | Variant ID for Ultra plan                           | 67891         |
| `LEMON_SQUEEZY_SIGNING_SECRET`   | Secret for webhook signature verification           | whsec_xxxxx   |
| `SECRET_KEY_BASE`                | Rails secret key (generate with `rails secret`)     | 64char-hex    |

### Obtaining Lemon Squeezy Credentials

1. **Sign up** at https://lemonsqueezy.com
2. Go to **Settings** → **API** to get your **API Key**
3. Create your products/variants in the Lemon Squeezy dashboard
4. Get **Variant IDs** from your product settings
5. In **Settings** → **Webhooks**, find your **Signing Secret** or create a webhook endpoint

---

## Lemon Squeezy Integration

### Gem Configuration

The integration is set up using the `lemonsqueezy` gem:

**Gemfile**:

```ruby
gem "lemonsqueezy", "~> 1.1"
```

**Initialization** (`config/initializers/lemonsqueezy.rb`):

```ruby
require "lemonsqueezy"

LemonSqueezy.configure do |config|
  config.api_key = ENV["LEMON_SQUEEZY_API_KEY"]
end
```

### Creating Checkouts

The checkout creation happens in `SubscriptionsController#create`:

```ruby
checkout_params = {
  store_id: ENV["LEMON_SQUEEZY_STORE_ID"].to_i,
  variant_id: params[:variant_id].to_i,
  product_options: {
    redirect_url: subscriptions_success_url  # Redirect after payment
  },
  checkout_data: {
    email: current_user.email,
    custom: {
      user_id: current_user.id.to_s  # Pass user ID for webhook processing
    }
  }
}

checkout = LemonSqueezy::Checkout.create(**checkout_params)
redirect_to checkout.url, allow_other_host: true
```

**Key Points**:

- The `custom` field passes the `user_id` which is used by the webhook handler
- The `redirect_url` is where users are sent after successful payment
- The `email` is pre-filled in the Lemon Squeezy checkout form

---

## Database Schema

### Users Table

Stores user authentication and subscription information:

```
users
├── id (bigint, primary key)
├── email (string, unique, required)
├── encrypted_password (string, required)
├── role (string, default: "free") → one of: "free", "pro", "ultra"
├── subscription_id (string) → Lemon Squeezy subscription ID
├── subscription_status (string) → Current subscription status
├── lemon_squeezy_customer_id (string) → Lemon Squeezy customer ID (optional)
├── reset_password_token (string)
├── reset_password_sent_at (datetime)
├── remember_created_at (datetime)
├── created_at (datetime)
└── updated_at (datetime)
```

### Posts Table

Blog posts created by users with Pro or Ultra roles:

```
posts
├── id (bigint, primary key)
├── title (string, required)
├── content (text, required)
├── user_id (bigint, foreign key)
├── created_at (datetime)
└── updated_at (datetime)
```

### Comments Table

Comments on posts (only available to Ultra users):

```
comments
├── id (bigint, primary key)
├── content (text, required)
├── user_id (bigint, foreign key)
├── post_id (bigint, foreign key)
├── created_at (datetime)
└── updated_at (datetime)
```

---

## Payment Flow

### Complete Payment Journey

#### Step 1: User Views Pricing Page

```
GET /pricing
```

- User sees three plans: Free, Pro, Ultra
- Current plan is highlighted
- Authentication status determines button text

#### Step 2: User Initiates Upgrade

```
GET /subscriptions/new?variant_id=67890&plan_name=Pro
```

- Shows confirmation before proceeding to payment
- Displays plan details and pricing
- User clicks "Checkout" button

#### Step 3: Create Checkout Session

```
POST /subscriptions/create
Parameters:
  variant_id: 67890
```

**Backend Process**:

1. Validate user is authenticated
2. Build checkout parameters with:
   - Store ID
   - Variant ID
   - User's email
   - User's ID (in custom data)
   - Success redirect URL
3. Call Lemon Squeezy API: `LemonSqueezy::Checkout.create(**params)`
4. Redirect to Lemon Squeezy checkout page

#### Step 4: Payment on Lemon Squeezy

- User enters payment details on Lemon Squeezy-hosted checkout
- Payment is processed
- Lemon Squeezy sends webhook to your app
- User is redirected to success page

#### Step 5: Webhook Processing

```
POST /subscriptions/webhook
Headers:
  X-Signature: base64-encoded-hmac-sha256
Body:
  {
    "meta": {
      "event_name": "subscription_created",
      "webhook_id": "..."
    },
    "data": {
      "id": "subscription_id",
      "attributes": {
        "user_id": "123",
        "variant_id": "67890",
        "status": "active"
      }
    }
  }
```

**Webhook Handler Process**:

1. Read request body
2. Verify signature using HMAC-SHA256
3. Parse JSON payload
4. Determine event type (subscription_created, updated, cancelled)
5. Update user record based on variant ID → role mapping

#### Step 6: User Role Updated

- Webhook identifies user from custom data
- Maps variant_id to role: 67890 → "pro", 67891 → "ultra"
- Updates user record:
  - `role`: Changed from "free" to "pro"/"ultra"
  - `subscription_id`: Stored for future updates
  - `subscription_status`: "active"
- User can now create posts

### Success and Cancel Flow

**After Payment Success**:

```
GET /subscriptions/success
```

- Flash message: "Subscription successful!"
- Redirects to posts index
- User can immediately start using new features

**User Cancels Payment**:

- Lemon Squeezy redirects to your return URL (if configured)
- User returns to pricing page
- They can try again or choose a different plan

---

## Role-Based Access Control

### User Roles and Permissions

The `User` model defines three roles with corresponding permissions:

```ruby
class User < ApplicationRecord
  ROLES = %w[free pro ultra].freeze

  def free?
    role == "free"
  end

  def pro?
    role == "pro"
  end

  def ultra?
    role == "ultra"
  end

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

### Permission Matrix

| Action              | Free | Pro | Ultra |
| ------------------- | ---- | --- | ----- |
| Read posts          | ✓    | ✓   | ✓     |
| Create posts        | ✗    | ✓   | ✓     |
| Edit own posts      | ✗    | ✗   | ✓     |
| Delete own posts    | ✗    | ✗   | ✓     |
| Comment on posts    | ✗    | ✗   | ✓     |
| View pricing        | ✓    | ✓   | ✓     |
| Manage subscription | ✓    | ✓   | ✓     |

### Implementation in Views

The pricing page (`app/views/pages/pricing.html.erb`) uses role-based logic:

```erb
<% if current_user.role == plan[:role] %>
  <button class="btn btn-secondary" disabled>Current Plan</button>
<% elsif plan[:variant_id].present? %>
  <%= link_to 'Upgrade Now', new_subscription_path(...), ... %>
<% else %>
  <button class="btn btn-secondary" disabled>Free Plan</button>
<% end %>
```

---

## Webhook Handling

### Webhook Security

Webhooks are verified using HMAC-SHA256 signatures:

```ruby
def verify_webhook_signature(payload, signature)
  secret = ENV["LEMON_SQUEEZY_SIGNING_SECRET"]
  computed_signature = Base64.strict_encode64(
    OpenSSL::HMAC.digest("SHA256", secret, payload)
  )
  ActiveSupport::SecurityUtils.secure_compare(computed_signature, signature)
end
```

**How It Works**:

1. Lemon Squeezy creates HMAC-SHA256 hash using:
   - `secret`: Your signing secret
   - `data`: Raw request body
2. Hash is Base64-encoded and sent in `X-Signature` header
3. Our app computes the same hash and compares using constant-time comparison
4. This prevents man-in-the-middle attacks

### Webhook Events Handled

#### subscription_created

Triggered when user completes payment:

```ruby
def handle_subscription_created(user, event)
  variant_id = subscription_data["variant_id"]

  # Map variant ID to user role
  role = case variant_id.to_s
  when ENV["LEMON_SQUEEZY_PRO_VARIANT_ID"]
    "pro"
  when ENV["LEMON_SQUEEZY_ULTRA_VARIANT_ID"]
    "ultra"
  else
    "free"
  end

  # Update user
  user.update(
    role: role,
    subscription_id: event["data"]["id"],
    subscription_status: subscription_data["status"]
  )
end
```

#### subscription_updated

Triggered when subscription status changes:

```ruby
def handle_subscription_updated(user, event)
  subscription_data = event["data"]["attributes"]
  user.update(subscription_status: subscription_data["status"])
end
```

#### subscription_cancelled / subscription_expired

Triggered when subscription ends:

```ruby
def handle_subscription_cancelled(user, event)
  user.update(
    role: "free",
    subscription_status: "cancelled"
  )
end
```

### Setting Up Webhooks in Lemon Squeezy

1. Log into Lemon Squeezy dashboard
2. Go to **Settings** → **Webhooks**
3. Click **Create endpoint**
4. Set endpoint URL: `https://yourdomain.com/subscriptions/webhook`
5. Select events to receive:
   - `subscription_created`
   - `subscription_updated`
   - `subscription_cancelled`
   - `subscription_expired`
6. Copy the signing secret to your `.env` file as `LEMON_SQUEEZY_SIGNING_SECRET`
7. Test the webhook with Lemon Squeezy's test button

### Webhook Testing in Development

**Using ngrok (mentioned in notes)**:

```bash
ngrok http 3000
# Get public URL, e.g., https://1234-56-78-90-123.ngrok.io
# Configure webhook in Lemon Squeezy: https://1234-56-78-90-123.ngrok.io/subscriptions/webhook
```

**Important Note**: ngrok URLs work in development, but with actual domains in production, there are no DNS/SSL issues. Simply use your actual domain:

```
https://yourdomain.com/subscriptions/webhook
```

### Webhook Debug Logging

The webhook handler includes extensive logging for debugging:

```ruby
Rails.logger.warn("=" * 80)
Rails.logger.warn("WEBHOOK ENDPOINT CALLED AT #{Time.now.inspect}")
Rails.logger.warn("Request method: #{request.method}")
Rails.logger.warn("Request path: #{request.path}")
Rails.logger.warn("Request headers: #{request.headers.to_h.inspect}")
Rails.logger.warn("=" * 80)

Rails.logger.info("Webhook received - Signature: #{signature}")
Rails.logger.info("Webhook payload: #{payload}")
Rails.logger.info("Parsed event: #{event.inspect}")
```

Check logs with:

```bash
tail -f log/development.log
```

---

## Testing & Validation

### Manual Testing Checklist

#### 1. User Registration & Authentication

- [ ] User can sign up with email and password
- [ ] User can log in with credentials
- [ ] User can log out
- [ ] Unauthenticated users redirected to login

#### 2. Free Tier Access

- [ ] Free user can view posts
- [ ] Free user cannot create posts
- [ ] Free user cannot comment
- [ ] Free user can see pricing page

#### 3. Upgrade Flow

- [ ] User can click "Upgrade to Pro"
- [ ] Checkout page loads with pre-filled email
- [ ] User can cancel and return to app
- [ ] Mock payment can be completed (use Lemon Squeezy test mode)

#### 4. Subscription Creation

- [ ] Webhook triggers after payment
- [ ] User role updates to "pro"
- [ ] User subscription_id is stored
- [ ] User subscription_status is set to "active"

#### 5. Post Management (Pro users)

- [ ] Pro user can create new post
- [ ] Pro user can view their posts
- [ ] Pro user cannot edit/delete posts (only Ultra can)
- [ ] Free user cannot create posts

#### 6. Advanced Features (Ultra users)

- [ ] Ultra user can create, edit, and delete posts
- [ ] Ultra user can comment on posts
- [ ] Pro user cannot perform these actions

#### 7. Subscription Management

- [ ] User can see current subscription in pricing page
- [ ] User can cancel subscription (if implemented)
- [ ] Cancellation webhook processed correctly
- [ ] User role reverted to "free"

### Test Database Reset

```bash
bin/rails db:reset  # Clears and recreates database
bin/rails db:seed   # Runs seed data if configured
```

### Lemon Squeezy Test Mode

To test payments without real transactions:

1. In Lemon Squeezy dashboard, enable **Test Mode**
2. Use test card: **4242 4242 4242 4242**
3. Any future date for expiry
4. Any CVC

---

## Deployment to Production

### Pre-Deployment Checklist

#### Environment Setup

- [ ] Create `.env.production` or use environment variables
- [ ] Set all required Lemon Squeezy credentials
- [ ] Generate strong SECRET_KEY_BASE: `rails secret`
- [ ] Enable HTTPS/SSL in `config/environments/production.rb`
- [ ] Configure email delivery settings

#### Database

- [ ] Migrate production database: `bin/rails db:migrate RAILS_ENV=production`
- [ ] Create any necessary indices for performance

#### Assets

- [ ] Precompile assets: `bin/rails assets:precompile`
- [ ] Configure CDN if using asset host

#### Security

- [ ] Enable force_ssl in production.rb
- [ ] Review Content Security Policy headers
- [ ] Configure CORS if needed

### Lemon Squeezy Production Setup

1. **Switch from Test to Live Mode**:
   - Remove test products/variants
   - Create live variants for Pro ($9) and Ultra ($19)
   - Get new variant IDs

2. **Update Environment Variables**:

   ```
   LEMON_SQUEEZY_API_KEY=sk_live_xxxxx (live key)
   LEMON_SQUEEZY_STORE_ID=your_store_id
   LEMON_SQUEEZY_PRO_VARIANT_ID=live_pro_variant
   LEMON_SQUEEZY_ULTRA_VARIANT_ID=live_ultra_variant
   LEMON_SQUEEZY_SIGNING_SECRET=whsec_live_xxxxx
   ```

3. **Configure Webhook in Lemon Squeezy**:
   - URL: `https://yourdomain.com/subscriptions/webhook`
   - Enable all subscription events
   - Use live signing secret

4. **Test with Real Payment**:
   - Make a test purchase with real card
   - Verify webhook is received
   - Check user role is updated
   - Verify email notifications (if configured)

### Deployment Platforms

#### Docker

This project includes a Dockerfile for containerized deployment:

```bash
docker build -t blog_payment_app .
docker run -e RAILS_ENV=production \
  -e DATABASE_URL=postgresql://... \
  -e LEMON_SQUEEZY_API_KEY=... \
  blog_payment_app
```

#### Using Kamal (Rails 8 default)

```bash
kamal setup      # Initial setup
kamal deploy     # Deploy new version
kamal rollback   # Rollback to previous version
```

Configuration in `config/deploy.yml`

---

## Troubleshooting

### Common Webhook Issues

#### 1. Webhook Signature Verification Fails

**Symptoms**: Webhook returns 401 Unauthorized

**Solutions**:

- Verify `LEMON_SQUEEZY_SIGNING_SECRET` matches Lemon Squeezy dashboard
- Ensure environment variable is correctly set
- Check that raw request body is being read (not parsed before verification)

**Debug**:

```ruby
# In SubscriptionsController#webhook
Rails.logger.info("Expected signature: #{computed_signature}")
Rails.logger.info("Received signature: #{signature}")
```

#### 2. Webhook Event Not Processing

**Symptoms**: Webhook returns 200 but user role isn't updated

**Solutions**:

- Check that user_id from custom data matches database
- Verify variant IDs match environment variables
- Check Rails logs for errors in handle_webhook_event

**Debug Logs**:

```bash
grep -i "webhook" log/development.log
grep -i "variant" log/development.log
```

#### 3. Checkout Creation Fails

**Symptoms**: "Error creating checkout" message

**Solutions**:

- Verify LEMON_SQUEEZY_STORE_ID and LEMON_SQUEEZY_API_KEY are correct
- Confirm variant_id exists in your Lemon Squeezy account
- Check that user is authenticated
- Verify credentials in API key format (starts with sk\_)

**Debug**:

```ruby
# Check API key is loaded
LemonSqueezy.config.api_key
# => "sk_live_..." or "sk_test_..."
```

### Database Issues

#### User Role Not Persisting

**Check**:

```bash
bin/rails c
user = User.find(123)
user.role  # => "free" when should be "pro"?
```

**Possible Causes**:

- Webhook not triggering (check Lemon Squeezy dashboard for failed webhooks)
- User ID mismatch in custom data vs webhook event
- Database migration not run

**Solution**:

```bash
# Check subscriptions table exists
bin/rails db:migrate

# Manually verify webhook payload
# View in Lemon Squeezy dashboard → Webhooks → Logs
```

#### Database Connection Issues

```bash
# Test connection
bin/rails db:migrate:status

# If fails, check DATABASE_URL
echo $DATABASE_URL
```

### Performance Issues

#### Slow Webhook Processing

- Webhook should process in <1 second
- If taking longer, user might not see immediate role change
- Consider moving to background job:

```ruby
# In webhook handler
WebhookJob.perform_later(event)
```

#### Asset Loading Issues

```bash
# In production, precompile assets
bin/rails assets:precompile RAILS_ENV=production

# Clear cache if needed
bin/rails assets:clobber
```

---

## Common Issues & Solutions

### Issue: "ngrok URL keeps changing"

**Solution**: Use actual domain in production (no ngrok needed)

- Set static domain in DNS
- Configure in Lemon Squeezy webhooks once
- No more URL changes

### Issue: Variant IDs don't work

**Solution**:

1. Go to Lemon Squeezy dashboard
2. Products → Select product
3. Click each variant to see ID
4. Copy correct IDs to environment variables
5. Restart Rails server

**Verify**:

```bash
bin/rails c
ENV["LEMON_SQUEEZY_PRO_VARIANT_ID"]
# Should show numeric ID like "67890"
```

### Issue: User can't see upgrade button

**Possible causes**:

1. User not logged in → Sign up first
2. Wrong variant_id in database
3. JavaScript disabled (try in different browser)

**Debug**:

```erb
<!-- In pricing.html.erb -->
<%= plan[:variant_id].inspect %>  <!-- Shows ID -->
<% if plan[:variant_id].blank? %>
  <p style="color: red;">Variant ID missing!</p>
<% end %>
```

### Issue: "Invalid signature" error

**Solution**: Double-check:

1. Signing secret in `.env` matches Lemon Squeezy
2. No extra spaces or characters in secret
3. Secret is base64-encoded if needed

```bash
# Test locally
rails c
secret = ENV["LEMON_SQUEEZY_SIGNING_SECRET"]
secret.class  # => String
secret.length # => Should be ~40+ chars
```

### Issue: Post creation shows "unauthorized"

**Solution**: Verify user role:

```bash
rails c
user = User.last
user.role  # Should be "pro" or "ultra"
user.can_create_posts?  # Should return true
```

If user can't create posts despite being pro:

1. Check posts controller authorization
2. Verify `can_create_posts?` is called
3. Check database migration added `role` column

---

## Development Reference

### Key File Structure

```
app/
├── controllers/
│   ├── subscriptions_controller.rb      # Checkout & webhook handling
│   ├── posts_controller.rb               # Post CRUD operations
│   ├── comments_controller.rb            # Comment management
│   └── pages_controller.rb               # Static pages
├── models/
│   ├── user.rb                           # User model with roles
│   ├── post.rb                           # Post model
│   └── comment.rb                        # Comment model
└── views/
    ├── subscriptions/                    # Subscription pages
    └── pages/pricing.html.erb            # Pricing & plan selection

config/
├── initializers/
│   └── lemonsqueezy.rb                  # Lemon Squeezy configuration
├── environments/
│   ├── development.rb                   # Dev settings
│   └── production.rb                    # Prod settings
└── routes.rb                            # Route definitions

db/
├── schema.rb                            # Database schema
└── migrate/                             # Migration files
```

### Useful Commands

```bash
# Development
bin/rails server                      # Start server
bin/rails console                     # Interactive console
bin/rails db:migrate                  # Run migrations
bin/rails db:reset                    # Reset database

# Testing
bin/rails test                        # Run all tests
bin/rails test:models                 # Test models only
bin/rails test:controllers            # Test controllers only

# Logs
tail -f log/development.log           # Watch logs in real-time
grep "Webhook" log/development.log    # Filter webhook logs

# Production
RAILS_ENV=production bin/rails assets:precompile
RAILS_ENV=production bin/rails db:migrate
```

### Environment Variable Management

**For local development**: Use `.env` file

```bash
# Never commit .env to git
echo ".env" >> .gitignore
```

**For production**:

- Use platform-provided environment management (Heroku, Railway, etc.)
- Or set in server environment before running
- Never hardcode secrets

```bash
# Example: Setting in production
export LEMON_SQUEEZY_API_KEY="sk_live_xxxxx"
export LEMON_SQUEEZY_SIGNING_SECRET="whsec_xxxxx"
bin/rails server -e production
```

---

## Summary

This guide provides everything needed to:

1. **Set up** the application locally
2. **Integrate** Lemon Squeezy payment processing
3. **Implement** webhook handling for subscription events
4. **Manage** role-based access control
5. **Debug** common issues
6. **Deploy** to production with real payments

The key difference from development (ngrok) to production is:

- **No more changing URLs**: Use your actual domain
- **Real payments**: No test transactions
- **Secure webhooks**: HTTPS by default, domain-based verification
- **Scalable infrastructure**: Use Docker or platform-specific deployment

For future reference, follow this flow:

1. Get API credentials from Lemon Squeezy
2. Set environment variables
3. Create/update products and variants
4. Configure webhook endpoint
5. Test with test mode first
6. Deploy with live credentials
7. Monitor logs for any issues

Good luck with future integrations!
