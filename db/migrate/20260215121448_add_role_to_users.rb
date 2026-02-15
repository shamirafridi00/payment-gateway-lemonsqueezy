class AddRoleToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :role, :string, default: 'free'
    add_column :users, :lemon_squeezy_customer_id, :string
    add_column :users, :subscription_status, :string
    add_column :users, :subscription_id, :string
  end
end
