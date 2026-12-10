class FriendRequest < ApplicationRecord
  STATUSES = %w[pending accepted declined].freeze

  belongs_to :sender, class_name: "User"
  belongs_to :receiver, class_name: "User"

  scope :pending, -> { where(status: "pending") }

  validates :status, inclusion: { in: STATUSES }
  validate :sender_and_receiver_are_different

  def pending?
    status == "pending"
  end

  private

  def sender_and_receiver_are_different
    errors.add(:receiver, "не может совпадать с отправителем") if sender_id.present? && sender_id == receiver_id
  end
end
