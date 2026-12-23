class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  has_one_attached :photo
  has_many :vehicles, dependent: :destroy
  has_many :negotiations_as_buyer, class_name: "Negotiation", foreign_key: "buyer_id", dependent: :destroy
  has_many :negotiations_as_seller, class_name: "Negotiation", foreign_key: "seller_id", dependent: :destroy
  has_many :negotiation_messages, dependent: :destroy
  has_one :subscription, dependent: :destroy

  validates :full_name,
            :document_id,
            :phone_number,
            :address_street,
            :address_number,
            :address_city,
            :address_state,
            :address_zip_code,
            :address_country,
            presence: true

  validates :kinko_account_uuid, format: { with: /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/, message: "must be a Kinko account number" },
                                 allow_blank: true

  normalizes :kinko_account_uuid, with: ->(uuid) { uuid.strip.downcase.presence }

  enum :role, { user: 0, admin: 1, agent: 2 }

  # Sellers are paid their share of a Kinko sale on this account.
  def kinko_payouts?
    kinko_account_uuid.present?
  end

  def active_subscription
    subscription if subscription&.active_access?
  end

  def can_access_analytics?
    active_subscription.present?
  end

  def analytics_plan
    active_subscription&.plan
  end
end
