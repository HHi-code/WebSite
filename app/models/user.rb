class User < ApplicationRecord
  AVATAR_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  AVATAR_EXTENSIONS = %w[jpg jpeg png webp].freeze
  MAX_AVATAR_SIZE = 5.megabytes

  has_secure_password

  has_one_attached :avatar

  has_many :catalogs, dependent: :destroy
  has_many :elements, through: :catalogs
  has_many :tier_lists, dependent: :destroy

  # Все ID элементов пользователя: как из каталогов, так и созданные внутри тирлистов.
  def element_ids
    Element.where(catalog_id: catalog_ids)
      .or(Element.where(id: TierListElement.where(tier_list_id: tier_list_ids).pluck(:element_id)))
      .pluck(:id)
  end

  normalizes :email, with: ->(e) { e.strip.downcase }

  validates :email, presence: true,
                    uniqueness: { case_sensitive: false },
                    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, presence: true, length: { minimum: 6 }, allow_nil: true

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
