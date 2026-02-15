class SubscriptionsController < ApplicationController
  before_action :authenticate_user!, except: [ :webhook ]
  skip_before_action :verify_authenticity_token, only: [ :webhook ]

  def new
    @variant_id = params[:variant_id]
    @plan_name = params[:plan_name]
  end

  def create
    checkout_params = {
      store_id: ENV["LEMON_SQUEEZY_STORE_ID"].to_i,
      variant_id: params[:variant_id].to_i,
      product_options: {
        redirect_url: subscriptions_success_url
      },
      checkout_data: {
        email: current_user.email,
        custom: {
          user_id: current_user.id.to_s
        }
      }
    }

    Rails.logger.info("Creating checkout with params: #{checkout_params.inspect}")

    checkout = LemonSqueezy::Checkout.create(**checkout_params)

    Rails.logger.info("Checkout created: #{checkout.inspect}")

    redirect_to checkout.url, allow_other_host: true
  rescue => e
    Rails.logger.error("Checkout error: #{e.class} - #{e.message}")
    Rails.logger.error(e.backtrace.join("\n"))
    redirect_to pricing_path, alert: "Error creating checkout: #{e.message}"
  end

  def success
    flash[:notice] = "Subscription successful! Your account will be upgraded shortly."
    redirect_to posts_path
  end

  def cancel
    # Cancel subscription logic
    if current_user.subscription_id.present?
      LemonSqueezy::Subscription.cancel(current_user.subscription_id)
      current_user.update(role: "free", subscription_status: "cancelled")
      redirect_to root_path, notice: "Subscription cancelled successfully"
    else
      redirect_to root_path, alert: "No active subscription found"
    end
  rescue => e
    redirect_to root_path, alert: "Error: #{e.message}"
  end

  def webhook
    Rails.logger.warn("=" * 80)
    Rails.logger.warn("WEBHOOK ENDPOINT CALLED AT #{Time.now.inspect}")
    Rails.logger.warn("Request method: #{request.method}")
    Rails.logger.warn("Request path: #{request.path}")
    Rails.logger.warn("Request headers: #{request.headers.to_h.inspect}")
    Rails.logger.warn("=" * 80)

    payload = request.body.read
    signature = request.headers["X-Signature"]

    Rails.logger.info("Webhook received - Signature: #{signature}")
    Rails.logger.info("Webhook payload: #{payload}")

    # Verify webhook signature
    unless verify_webhook_signature(payload, signature)
      Rails.logger.warn("Webhook signature verification failed")
      render json: { error: "Invalid signature" }, status: 401
      return
    end

    event = JSON.parse(payload)
    Rails.logger.info("Parsed event: #{event.inspect}")

    handle_webhook_event(event)

    render json: { status: "success" }, status: 200
  rescue => e
    Rails.logger.error "Webhook error: #{e.message}"
    Rails.logger.error(e.backtrace.join("\n"))
    render json: { error: e.message }, status: 400
  end

  private

  def verify_webhook_signature(payload, signature)
    secret = ENV["LEMON_SQUEEZY_SIGNING_SECRET"]
    computed_signature = Base64.strict_encode64(
      OpenSSL::HMAC.digest("SHA256", secret, payload)
    )
    ActiveSupport::SecurityUtils.secure_compare(computed_signature, signature)
  end

  def handle_webhook_event(event)
    event_name = event["meta"]["event_name"]
    user_id = event.dig("data", "attributes", "user_id")

    Rails.logger.info("Webhook event: #{event_name}, User ID: #{user_id}")

    return unless user_id

    user = User.find_by(id: user_id)

    unless user
      Rails.logger.warn("User not found with ID: #{user_id}")
      return
    end

    case event_name
    when "subscription_created"
      Rails.logger.info("Processing subscription_created for user #{user.id}")
      handle_subscription_created(user, event)
    when "subscription_updated"
      Rails.logger.info("Processing subscription_updated for user #{user.id}")
      handle_subscription_updated(user, event)
    when "subscription_cancelled", "subscription_expired"
      Rails.logger.info("Processing subscription_cancelled/expired for user #{user.id}")
      handle_subscription_cancelled(user, event)
    end
  end

  def handle_subscription_created(user, event)
    subscription_data = event["data"]["attributes"]
    variant_id = subscription_data["variant_id"]

    Rails.logger.info("Subscription data: #{subscription_data.inspect}")
    Rails.logger.info("Variant ID: #{variant_id}")
    Rails.logger.info("PRO_VARIANT_ID: #{ENV['LEMON_SQUEEZY_PRO_VARIANT_ID']}")
    Rails.logger.info("ULTRA_VARIANT_ID: #{ENV['LEMON_SQUEEZY_ULTRA_VARIANT_ID']}")

    # Determine role based on variant_id
    role = case variant_id.to_s
    when ENV["LEMON_SQUEEZY_PRO_VARIANT_ID"]
             "pro"
    when ENV["LEMON_SQUEEZY_ULTRA_VARIANT_ID"]
             "ultra"
    else
             "free"
    end

    Rails.logger.info("Assigning role: #{role} to user #{user.id}")

    user.update(
      role: role,
      subscription_id: event["data"]["id"],
      subscription_status: subscription_data["status"]
    )

    Rails.logger.info("User updated: role=#{user.reload.role}, subscription_id=#{user.subscription_id}")
  end

  def handle_subscription_updated(user, event)
    subscription_data = event["data"]["attributes"]
    user.update(subscription_status: subscription_data["status"])
  end

  def handle_subscription_cancelled(user, event)
    user.update(
      role: "free",
      subscription_status: "cancelled"
    )
  end
end
