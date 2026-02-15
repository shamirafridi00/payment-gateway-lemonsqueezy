class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  has_many :posts, dependent: :destroy
  has_many :comments, dependent: :destroy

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
