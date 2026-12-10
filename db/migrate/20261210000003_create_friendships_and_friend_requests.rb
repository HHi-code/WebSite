class CreateFriendshipsAndFriendRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :friend_requests do |t|
      t.references :sender, null: false, foreign_key: { to_table: :users }
      t.references :receiver, null: false, foreign_key: { to_table: :users }
      t.string :status, null: false, default: "pending"
      t.timestamps
    end

    add_index :friend_requests, [ :sender_id, :receiver_id ], unique: true,
              name: "index_friend_requests_on_sender_and_receiver"
    add_index :friend_requests,
              "MIN(sender_id, receiver_id), MAX(sender_id, receiver_id)",
              unique: true, where: "status = 'pending'",
              name: "index_pending_friend_requests_on_user_pair"
    add_check_constraint :friend_requests, "sender_id != receiver_id",
                         name: "friend_requests_sender_cannot_equal_receiver"

    create_table :friendships do |t|
      t.references :user, null: false, foreign_key: true
      t.references :friend, null: false, foreign_key: { to_table: :users }
      t.timestamps
    end

    add_index :friendships, [ :user_id, :friend_id ], unique: true
    add_check_constraint :friendships, "user_id < friend_id",
                         name: "friendships_store_canonical_user_pair"
  end
end
