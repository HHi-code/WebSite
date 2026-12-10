# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_10_000003) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum", null: false
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.integer "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "catalogs", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.string "border_color", default: "#8B5CF6", null: false
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "is_public", default: true, null: false
    t.index ["user_id"], name: "index_catalogs_on_user_id"
  end

  create_table "elements", force: :cascade do |t|
    t.string "title", null: false
    t.text "description"
    t.integer "rating", default: 0, null: false
    t.integer "catalog_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "tier_list_id"
    t.index ["catalog_id"], name: "index_elements_on_catalog_id"
    t.index ["tier_list_id"], name: "index_elements_on_tier_list_id"
  end

  create_table "friend_requests", force: :cascade do |t|
    t.integer "sender_id", null: false
    t.integer "receiver_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "MIN(sender_id, receiver_id), MAX(sender_id, receiver_id)", name: "index_pending_friend_requests_on_user_pair", unique: true, where: "status = 'pending'"
    t.index ["receiver_id"], name: "index_friend_requests_on_receiver_id"
    t.index ["sender_id", "receiver_id"], name: "index_friend_requests_on_sender_and_receiver", unique: true
    t.index ["sender_id"], name: "index_friend_requests_on_sender_id"
    t.check_constraint "sender_id != receiver_id", name: "friend_requests_sender_cannot_equal_receiver"
  end

  create_table "friendships", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "friend_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["friend_id"], name: "index_friendships_on_friend_id"
    t.index ["user_id", "friend_id"], name: "index_friendships_on_user_id_and_friend_id", unique: true
    t.index ["user_id"], name: "index_friendships_on_user_id"
    t.check_constraint "user_id < friend_id", name: "friendships_store_canonical_user_pair"
  end

  create_table "tier_list_elements", force: :cascade do |t|
    t.integer "tier_list_id", null: false
    t.integer "element_id", null: false
    t.string "rank", default: "unranked", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["element_id"], name: "index_tier_list_elements_on_element_id"
    t.index ["tier_list_id", "element_id"], name: "index_tier_list_elements_on_tier_list_id_and_element_id", unique: true
    t.index ["tier_list_id", "rank", "position"], name: "index_tier_list_elements_on_tier_list_id_and_rank_and_position"
    t.index ["tier_list_id"], name: "index_tier_list_elements_on_tier_list_id"
  end

  create_table "tier_lists", force: :cascade do |t|
    t.string "title", null: false
    t.text "description"
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "is_public", default: true, null: false
    t.index ["user_id"], name: "index_tier_lists_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "username", null: false
    t.index "LOWER(username)", name: "index_users_on_lower_username", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id", on_delete: :cascade
  add_foreign_key "catalogs", "users"
  add_foreign_key "elements", "catalogs"
  add_foreign_key "elements", "tier_lists"
  add_foreign_key "friend_requests", "users", column: "receiver_id"
  add_foreign_key "friend_requests", "users", column: "sender_id"
  add_foreign_key "friendships", "users"
  add_foreign_key "friendships", "users", column: "friend_id"
  add_foreign_key "tier_list_elements", "elements"
  add_foreign_key "tier_list_elements", "tier_lists"
  add_foreign_key "tier_lists", "users"
end
