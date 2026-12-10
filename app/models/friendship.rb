class Friendship < ApplicationRecord
  belongs_to :user
  belongs_to :friend, class_name: "User"

  validates :user_id, uniqueness: { scope: :friend_id }
  validate :users_are_different

  def self.create_between!(first_user, second_user)
    first_id, second_id = [ first_user.id, second_user.id ].sort
    create_or_find_by!(user_id: first_id, friend_id: second_id)
  end

  def self.exists_between?(first_user, second_user)
    first_id, second_id = [ first_user.id, second_user.id ].sort
    exists?(user_id: first_id, friend_id: second_id)
  end

  private

  def users_are_different
    errors.add(:friend, "не может совпадать с пользователем") if user_id.present? && user_id == friend_id
  end
end
