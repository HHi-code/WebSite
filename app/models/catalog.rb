class Catalog < ApplicationRecord
  belongs_to :user
  has_many :elements

  before_destroy :cleanup_elements, prepend: true

  validates :name, presence: true, length: { maximum: 60 }
  validates :border_color, presence: true, format: { with: /\A#[0-9A-Fa-f]{6}\z/, message: "должен быть в формате #RRGGBB" }

  private

  def cleanup_elements
    elements.to_a.each(&:remove_from_catalog!)
  end
end
