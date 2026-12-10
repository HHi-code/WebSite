require "set"

class AddUsernameToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :username, :string

    used_usernames = select_values("SELECT username FROM users WHERE username IS NOT NULL").map(&:downcase).to_set
    select_values("SELECT id FROM users WHERE username IS NULL ORDER BY id").each do |id|
      candidate = "user_#{id}"
      suffix = 2
      while used_usernames.include?(candidate.downcase)
        candidate = "user_#{id}_#{suffix}"
        suffix += 1
      end

      execute <<~SQL
        UPDATE users SET username = #{quote(candidate)} WHERE id = #{quote(id)}
      SQL
      used_usernames << candidate.downcase
    end

    change_column_null :users, :username, false
    add_index :users, "LOWER(username)", unique: true, name: "index_users_on_lower_username"
  end

  def down
    remove_index :users, name: "index_users_on_lower_username"
    remove_column :users, :username
  end
end
