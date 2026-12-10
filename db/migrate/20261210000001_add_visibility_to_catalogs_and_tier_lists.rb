class AddVisibilityToCatalogsAndTierLists < ActiveRecord::Migration[8.1]
  def change
    add_column :catalogs, :is_public, :boolean, null: false, default: false
    add_column :tier_lists, :is_public, :boolean, null: false, default: false
  end
end
