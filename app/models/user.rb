class User < ApplicationRecord
  AVATAR_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  AVATAR_EXTENSIONS = %w[jpg jpeg png webp].freeze
  MAX_AVATAR_SIZE = 5.megabytes

  has_secure_password

  has_one_attached :avatar

  has_many :catalogs, dependent: :destroy
  has_many :elements, through: :catalogs
  has_many :tier_lists, dependent: :destroy
  has_many :sent_friend_requests, class_name: "FriendRequest", foreign_key: :sender_id, dependent: :destroy
  has_many :received_friend_requests, class_name: "FriendRequest", foreign_key: :receiver_id, dependent: :destroy
  has_many :friendships, dependent: :destroy
  has_many :reverse_friendships, class_name: "Friendship", foreign_key: :friend_id, dependent: :destroy

  def friends
    User.where(id: friendships.select(:friend_id))
      .or(User.where(id: reverse_friendships.select(:user_id)))
      .order(:username)
  end

  def pending_friend_request_count
    received_friend_requests.pending.count
  end

  def relationship_state_with(other_user)
    return :self if id == other_user.id
    return :friends if Friendship.exists_between?(self, other_user)
    return :outgoing_pending if sent_friend_requests.pending.exists?(receiver_id: other_user.id)
    return :incoming_pending if received_friend_requests.pending.exists?(sender_id: other_user.id)

    :none
  end

  # Все ID элементов пользователя: как из каталогов, так и созданные внутри тирлистов.
  def element_ids
    Element.where(catalog_id: catalog_ids)
      .or(Element.where(id: TierListElement.where(tier_list_id: tier_list_ids).pluck(:element_id)))
      .pluck(:id)
  end

  normalizes :email, with: ->(e) { e.strip.downcase }
  normalizes :username, with: ->(username) { username.strip }

  validates :email, presence: true,
                    uniqueness: { case_sensitive: false },
                    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, presence: true, length: { minimum: 6 }, allow_nil: true
  validates :username, presence: true,
                       length: { in: 3..20 },
                       format: { with: /\A[a-zA-Z0-9_]+\z/, message: "может содержать только латинские буквы, цифры и _" },
                       uniqueness: { case_sensitive: false }

  validate :avatar_is_supported_image
  validate :avatar_is_within_size_limit

  private

  def avatar_is_supported_image
    return unless avatar.attached?

    content_type = actual_avatar_content_type
    extension = avatar.blob.filename.extension.to_s.downcase
    return if AVATAR_CONTENT_TYPES.include?(content_type) && AVATAR_EXTENSIONS.include?(extension)

    errors.add(:base, "Фотография профиля должна быть изображением JPEG, PNG или WebP.")
  end

  def actual_avatar_content_type
    blob = avatar.blob
    return blob.content_type unless blob.persisted?

    blob.open { |file| Marcel::MimeType.for(file, declared_type: nil) }
  rescue ActiveStorage::FileNotFoundError, ActiveStorage::IntegrityError
    nil
  end

  def avatar_is_within_size_limit
    return unless avatar.attached?
    return if avatar.blob.byte_size <= MAX_AVATAR_SIZE

    errors.add(:base, "Размер фотографии профиля не должен превышать 5 МБ.")
  end
end
