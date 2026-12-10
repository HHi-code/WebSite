class ChangeVisibilityDefaultsToPublic < ActiveRecord::Migration[8.1]
  def change
    change_column_default :catalogs, :is_public, from: false, to: true
    change_column_default :tier_lists, :is_public, from: false, to: true
  end
end
