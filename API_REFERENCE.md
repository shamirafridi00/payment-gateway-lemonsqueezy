# Lemon Squeezy API Reference for Rails Integration

## Overview

This document provides a reference for Lemon Squeezy API interactions used in this Rails application. It covers the specific API calls made and how to use them.

---

## 1. Checkout Creation API

### Endpoint Used

```ruby
LemonSqueezy::Checkout.create(**checkout_params)
```

### Request Parameters

```ruby
{
  store_id: Integer,              # Your Lemon Squeezy store ID
  variant_id: Integer,            # Product variant ID (Pro or Ultra)
  product_options: {
    redirect_url: String          # Where to redirect after payment
  },
  checkout_data: {
    email: String,                # Pre-filled email in checkout
    custom: {
      user_id: String             # Used by webhook to identify user
    }
  }
}
```

### Example Request (from SubscriptionsController#create)

```ruby
checkout_params = {
  store_id: ENV["LEMON_SQUEEZY_STORE_ID"].to_i,          # 12345
  variant_id: params[:variant_id].to_i,                  # 67890 (Pro) or 67891 (Ultra)
  product_options: {
    redirect_url: subscriptions_success_url               # http://localhost:3000/subscriptions/success
  },
  checkout_data: {
    email: current_user.email,                           # user@example.com
    custom: {
      user_id: current_user.id.to_s                      # "123"
    }
  }
}

checkout = LemonSqueezy::Checkout.create(**checkout_params)
```

### Response Format

```ruby
checkout.url
# => "https://checkout.lemonsqueezy.com/checkout/..."

checkout.attributes
# => {
#   "id": "chk_xxxxx",
#   "store_id": 12345,
#   "variant_id": 67890,
#   "product_options": {...},
#   "checkout_data": {...},
#   "url": "https://checkout.lemonsqueezy.com/checkout/...",
#   "created_at": "2026-02-15T12:00:00Z"
# }
```

### Error Handling

```ruby
begin
  checkout = LemonSqueezy::Checkout.create(**checkout_params)
  redirect_to checkout.url, allow_other_host: true
rescue LemonSqueezy::InvalidRequestError => e
  # Handle API validation errors
  # Common: Invalid store_id, variant_id, or missing variant
  Rails.logger.error("API Error: #{e.message}")
  redirect_to pricing_path, alert: "Error: #{e.message}"
rescue => e
  # Handle unexpected errors
  Rails.logger.error("Unexpected error: #{e.class} - #{e.message}")
  redirect_to pricing_path, alert: "Error creating checkout"
end
```

### Common Errors & Solutions

| Error                    | Cause                             | Solution                                                  |
| ------------------------ | --------------------------------- | --------------------------------------------------------- |
| `Invalid store_id`       | Wrong store ID                    | Check `LEMON_SQUEEZY_STORE_ID` in Lemon Squeezy dashboard |
| `Invalid variant_id`     | Variant doesn't exist             | Verify variant exists and ID is correct                   |
| `Unauthorized`           | API key is invalid                | Check `LEMON_SQUEEZY_API_KEY` format                      |
| `Missing required field` | Email or custom data not provided | Ensure user is logged in before checkout                  |

---

## 2. Subscription Status API

### Endpoint Used

```ruby
LemonSqueezy::Subscription.retrieve(subscription_id)
LemonSqueezy::Subscription.cancel(subscription_id)
```

### Retrieve Subscription Details

```ruby
subscription = LemonSqueezy::Subscription.retrieve("sub_xxxxx")

subscription.attributes
# => {
#   "id": "sub_xxxxx",
#   "status": "active",               # active, on_trial, paused, cancelled, expired
#   "variant_id": 67890,
#   "customer_id": 12345,
#   "order_id": 999,
#   "product_id": 111,
#   "user_id": "123",
#   "renews_at": "2026-03-15T12:00:00Z",
#   "ends_at": null,                  # null if active
#   "trial_ends_at": null,            # null if no trial
#   "billing_anchor": 15,             # Renewal day of month
#   "urls": {
#     "update_payment_method": "https://...",
#     "customer_portal": "https://..."
#   },
#   "created_at": "2026-02-15T12:00:00Z",
#   "updated_at": "2026-02-15T12:00:00Z"
# }
```

### Cancel Subscription

```ruby
# Called when user clicks "Cancel Subscription"
LemonSqueezy::Subscription.cancel(subscription_id)

# Response: Returns updated subscription with status: "cancelled"

# Then update local record
user.update(
  role: "free",
  subscription_status: "cancelled"
)
```

### Subscription Status Values

| Status      | Meaning                           | Action                           |
| ----------- | --------------------------------- | -------------------------------- |
| `active`    | Subscription is current and valid | User has access to features      |
| `on_trial`  | Trial period active               | User has access during trial     |
| `paused`    | Payment issue, temporarily paused | User loses access until resolved |
| `cancelled` | User cancelled subscription       | User reverted to "free" role     |
| `expired`   | Subscription ended naturally      | User reverted to "free" role     |

---

## 3. Webhook Events API

Webhooks are received at `POST /subscriptions/webhook` with JSON payload.

### Webhook Headers

```
X-Signature: Base64(HMAC-SHA256(payload, signing_secret))
Content-Type: application/json
```

### Event: subscription_created

Triggered immediately after payment is completed.

```json
{
  "meta": {
    "event_name": "subscription_created",
    "webhook_id": "webhook_12345",
    "custom_data": null
  },
  "data": {
    "type": "subscriptions",
    "id": "sub_xxxxx",
    "attributes": {
      "store_id": 12345,
      "customer_id": 67890,
      "product_id": 111,
      "variant_id": 67890,
      "user_id": "123",
      "order_id": 999,
      "status": "active",
      "trial_ends_at": null,
      "billing_anchor": 15,
      "renews_at": "2026-03-15T12:14:34Z",
      "ends_at": null,
      "created_at": "2026-02-15T12:14:34Z",
      "updated_at": "2026-02-15T12:14:34Z",
      "urls": {
        "update_payment_method": "https://...",
        "customer_portal": "https://..."
      }
    }
  }
}
```

**App Handler**:

```ruby
def handle_subscription_created(user, event)
  variant_id = event["data"]["attributes"]["variant_id"]

  # Map to role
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
    subscription_status: event["data"]["attributes"]["status"]
  )
end
```

### Event: subscription_updated

Triggered when subscription status changes (e.g., payment failed, paused, resumed).

```json
{
  "meta": {
    "event_name": "subscription_updated"
  },
  "data": {
    "id": "sub_xxxxx",
    "attributes": {
      "status": "paused",  # or "active", "on_trial"
      "variant_id": 67890,
      "user_id": "123",
      "updated_at": "2026-02-15T12:30:00Z"
    }
  }
}
```

**App Handler**:

```ruby
def handle_subscription_updated(user, event)
  status = event["data"]["attributes"]["status"]

  user.update(subscription_status: status)

  # Optional: notify user of changes
  # NotificationMailer.subscription_updated(user, status).deliver_later
end
```

### Event: subscription_cancelled

Triggered when user cancels subscription (or admin cancels in Lemon Squeezy).

```json
{
  "meta": {
    "event_name": "subscription_cancelled"
  },
  "data": {
    "id": "sub_xxxxx",
    "attributes": {
      "status": "cancelled",
      "variant_id": 67890,
      "user_id": "123",
      "ends_at": "2026-02-15T12:45:00Z",
      "updated_at": "2026-02-15T12:45:00Z"
    }
  }
}
```

**App Handler**:

```ruby
def handle_subscription_cancelled(user, event)
  user.update(
    role: "free",
    subscription_status: "cancelled"
  )

  # Optional: send cancellation email
  # MailerClass.subscription_cancelled(user).deliver_later
end
```

### Event: subscription_expired

Triggered when subscription end date is reached and not renewed.

```json
{
  "meta": {
    "event_name": "subscription_expired"
  },
  "data": {
    "id": "sub_xxxxx",
    "attributes": {
      "status": "expired",
      "variant_id": 67890,
      "user_id": "123",
      "ends_at": "2026-02-15T12:50:00Z",
      "updated_at": "2026-02-15T12:50:00Z"
    }
  }
}
```

**App Handler**: Same as cancellation

```ruby
# Both cancellation and expiration result in role: "free"
user.update(
  role: "free",
  subscription_status: "expired"
)
```

---

## 4. Configuration in initializer

```ruby
# config/initializers/lemonsqueezy.rb

require "lemonsqueezy"

LemonSqueezy.configure do |config|
  config.api_key = ENV["LEMON_SQUEEZY_API_KEY"]

  # Optional: Configure timeout
  # config.timeout = 30  # seconds

  # Optional: Configure logger
  # config.logger = Rails.logger
end

# Verify configuration on app startup
if Rails.env.development? && ENV["LEMON_SQUEEZY_API_KEY"].blank?
  Rails.logger.warn "⚠️  LEMON_SQUEEZY_API_KEY not configured"
end
```

---

## 5. Webhook Signature Verification

### How Signature Verification Works

1. **Lemon Squeezy calculates**:

   ```
   signature = Base64(HMAC-SHA256(raw_request_body, signing_secret))
   ```

2. **Lemon Squeezy sends** in header:

   ```
   X-Signature: [calculated signature]
   ```

3. **Our app verifies**:

   ```ruby
   def verify_webhook_signature(payload, signature)
     secret = ENV["LEMON_SQUEEZY_SIGNING_SECRET"]

     # Calculate what signature should be
     computed_signature = Base64.strict_encode64(
       OpenSSL::HMAC.digest("SHA256", secret, payload)
     )

     # Compare using constant-time comparison
     # (prevents timing attacks)
     ActiveSupport::SecurityUtils.secure_compare(
       computed_signature,
       signature
     )
   end
   ```

````

### Why This Matters
- Proves webhook came from Lemon Squeezy (not an attacker)
- Ensures payload wasn't modified in transit
- Uses constant-time comparison to prevent timing attacks

### Getting the Signing Secret

1. Log into Lemon Squeezy dashboard
2. Go to **Settings** → **API** or **Webhooks**
3. Find webhook endpoint
4. Copy **Signing Secret** (starts with `whsec_`)
5. Add to `.env`: `LEMON_SQUEEZY_SIGNING_SECRET=whsec_xxxxx`

---

## 6. API Rate Limits

| Resource | Limit | Window |
|----------|-------|--------|
| Checkout creation | 100 requests | 1 minute |
| Subscription retrieval | 1000 requests | 1 hour |
| Webhook delivery | 3 retries | 24 hours |

Implement retry logic for failed API calls:
```ruby
max_retries = 3
retry_count = 0

begin
checkout = LemonSqueezy::Checkout.create(**params)
rescue => e
if retry_count < max_retries
  retry_count += 1
  sleep(2 ** retry_count)  # Exponential backoff
  retry
else
  raise
end
end
````

---

## 7. Testing API Locally

### Using Rails Console

```bash
bin/rails c
```

```ruby
# Verify API key is loaded
LemonSqueezy.config.api_key
# => "sk_test_xxxxx" or "sk_live_xxxxx"

# Test API connection
require 'lemonsqueezy'
store = LemonSqueezy::Store.retrieve(ENV["LEMON_SQUEEZY_STORE_ID"])
store.attributes
# => {...}  # If successful

# List your products
products = LemonSqueezy::Product.all
products.each { |p| puts "#{p.attributes['id']}: #{p.attributes['name']}" }

# Get a specific subscription (after you have one)
sub = LemonSqueezy::Subscription.retrieve("sub_xxxxx")
sub.attributes
```

### Using cURL

```bash
# Get API key from Lemon Squeezy dashboard
API_KEY="sk_test_xxxxx"

# Create checkout
curl -X POST https://api.lemonsqueezy.com/v1/checkouts \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "data": {
      "type": "checkouts",
      "attributes": {
        "store_id": 12345,
        "variant_id": 67890,
        "product_options": {
          "redirect_url": "https://example.com/success"
        },
        "checkout_data": {
          "email": "customer@example.com",
          "custom": {
            "user_id": "123"
          }
        }
      }
    }
  }'

# Response: Returns checkout URL
```

---

## 8. API Error Codes

| Code | Error                  | Cause                   | Solution                                       |
| ---- | ---------------------- | ----------------------- | ---------------------------------------------- |
| 400  | `Bad Request`          | Invalid parameters      | Check parameter values match schema            |
| 401  | `Unauthorized`         | Invalid API key         | Verify `LEMON_SQUEEZY_API_KEY`                 |
| 404  | `Not Found`            | Resource doesn't exist  | Check variant_id, subscription_id exists       |
| 422  | `Unprocessable Entity` | Validation failed       | Check email format, required fields            |
| 429  | `Too Many Requests`    | Rate limit exceeded     | Implement exponential backoff                  |
| 500  | `Server Error`         | Lemon Squeezy API error | Retry with backoff, check Lemon Squeezy status |

---

## 9. Production API Considerations

### Switch from Test to Live API

```bash
# Get live API key from Lemon Squeezy dashboard
# Settings → API → Live API key (starts with sk_live_)

# Update environment variable
export LEMON_SQUEEZY_API_KEY="sk_live_xxxxx"

# Verify live variant IDs
# Product → Variants → Copy variant IDs from live products

# Update environment variables
export LEMON_SQUEEZY_PRO_VARIANT_ID="live_pro_id"
export LEMON_SQUEEZY_ULTRA_VARIANT_ID="live_ultra_id"
```

### Monitoring API Calls

```ruby
# In config/environments/production.rb
LemonSqueezy.configure do |config|
  config.api_key = ENV["LEMON_SQUEEZY_API_KEY"]

  # Log all API calls
  config.logger = Rails.logger
end

# Then grep logs
grep -i "lemonsqueezy" log/production.log
```

### Handling API Downtime

```ruby
# Add circuit breaker pattern
class SubscriptionsController < ApplicationController
  LEMON_SQUEEZY_TIMEOUT = 5  # seconds

  def create
    Timeout.timeout(LEMON_SQUEEZY_TIMEOUT) do
      checkout = LemonSqueezy::Checkout.create(**params)
      redirect_to checkout.url
    end
  rescue Timeout::Error
    # Lemon Squeezy API is slow/down
    redirect_to pricing_path,
      alert: "Payment service temporarily unavailable. Please try again."
  end
end
```

---

## 10. Useful API Reference Links

- **Lemon Squeezy Docs**: https://docs.lemonsqueezy.com
- **Lemon Squeezy Ruby Gem**: https://github.com/lemonsqueezy/lemonsqueezy-ruby
- **API Authentication**: https://docs.lemonsqueezy.com/api/authentication
- **Checkout API**: https://docs.lemonsqueezy.com/api/checkouts
- **Webhooks**: https://docs.lemonsqueezy.com/api/webhooks
- **Subscription Status**: https://docs.lemonsqueezy.com/api/subscriptions

---

## Summary

This Rails application uses Lemon Squeezy primarily through:

1. **Checkout API** - Create payment sessions
2. **Webhook API** - Receive subscription events
3. **Subscription API** - Cancel and retrieve subscriptions

The key integration points are:

- `SubscriptionsController#create` - Calls Checkout API
- `SubscriptionsController#webhook` - Receives webhook events
- `SubscriptionsController#cancel` - Calls Subscription cancel API

All API interactions are wrapped with error handling and logging for production reliability.
