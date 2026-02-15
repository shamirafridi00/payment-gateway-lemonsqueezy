class PagesController < ApplicationController
  def home
  end

  def pricing
    @plans = [
      {
        name: "Free",
        price: "$0",
        features: [ "Read blog posts", "Basic access" ],
        role: "free"
      },
      {
        name: "Pro",
        price: "$9/month",
        features: [ "Read posts", "Create posts", "Pro badge" ],
        role: "pro",
        variant_id: ENV["LEMON_SQUEEZY_PRO_VARIANT_ID"]
      },
      {
        name: "Ultra",
        price: "$19/month",
        features: [ "All Pro features", "Edit/Delete posts", "Add comments", "Priority support" ],
        role: "ultra",
        variant_id: ENV["LEMON_SQUEEZY_ULTRA_VARIANT_ID"]
      }
    ]
  end
end
